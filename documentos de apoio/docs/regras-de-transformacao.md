# Regras de transformação

Este documento descreve o que acontece aos dados em cada passo do pipeline:
fontes → Bronze → Silver → Gold. O código está em `scripts/extracao/extrair.py`,
`dw/03_silver.sql` e `dw/04_gold.sql`.

## 1. Das fontes para a Bronze

Programa: `scripts/extracao/extrair.py`.

- Copia as 22 tabelas das 4 fontes (sgdd, sil, sgi, sgph) para o schema `bronze`, numa só transação.
- Cada tabela da Bronze tem o nome `<sistema>_<tabela>`, as mesmas colunas e tipos da fonte, mais `_extraido_em`.
- `_extraido_em` é a hora em que a extração começou. É igual em todas as linhas da mesma fotografia.
- A Bronze **só acrescenta**: cada extração junta uma fotografia completa. Nada se apaga nem se altera.
- Não valida nada: não tem chaves, restrições nem índices. Guarda o que vier, mesmo que esteja errado.
- Única tradução de tipos: no MySQL (sgph), `TINYINT` passa a `SMALLINT` e `DATETIME` a `TIMESTAMP`, sem mudar os valores.

## 2. Da Bronze para a Silver

Ficheiro: `dw/03_silver.sql`. Cada tabela é apagada e recriada em cada execução (`DROP TABLE` + `CREATE TABLE AS`).

### 2.1 Que fotografias usa

| Tabelas | Fotografias usadas |
| --- | --- |
| 17 tabelas sem histórico | Só a **última** (`_extraido_em` máximo) |
| 5 tabelas que mudam ao longo do tempo: `sgdd_dadores`, `sil_unidades`, `sgi_unidades`, `sgph_pedidos`, `sgph_linhas_pedido` | **Todas**, para calcular as versões |

### 2.2 Como se calculam as versões (as 5 tabelas)

1. Limpam-se as colunas (regras em 2.3).
2. Calcula-se uma impressão digital (`_hash`, um `md5`) das colunas de negócio já limpas.
3. Compara-se a impressão de cada fotografia com a da fotografia anterior da mesma chave (`lag`). Só fica uma linha quando a impressão muda.
4. Cada versão recebe `_valido_de` (fotografia em que apareceu) e `_valido_ate` (fotografia em que a versão seguinte apareceu). A versão corrente tem `_valido_ate` nulo.
5. `_operacao` é `I` na primeira versão da chave e `U` nas seguintes.
6. Se a chave deixou de aparecer na última fotografia, a última versão fica fechada e com `_removido = true`.

### 2.3 Regras de limpeza

| Regra | Onde se aplica |
| --- | --- |
| Tirar espaços no início e no fim (`trim`) | Quase todos os textos |
| Juntar espaços duplos num só | Nomes de postos, centros, hospitais e dadores |
| Texto vazio passa a nulo (`nullif`) | Morada, NIF, email, observações, motivos |
| Maiúsculas nos códigos de ligação (`upper`) | `num_dadiva`, `cod_unidade`, `cod_hospital` |
| Nomes próprios com iniciais maiúsculas (`initcap`) | Nome do dador |
| Email em minúsculas | `sgdd_dadores.email` |
| Tirar o prefixo `+351` e os espaços do telefone | `sgdd_dadores.telefone` |
| Juntar grupo e fator num só valor (`A` + `+` = `A+`) | `sgdd_dadores.grupo_sanguineo` |
| Chave de ligação entre fontes: nome do concelho em maiúsculas e sem acentos (`unaccent`) | `sgdd_concelhos`, `sgi_centros` |
| `' POS'` e `' NEG'` passam a `+` e `-` | `sil_analises` (só o teste `ABO_RH`) e `sil_unidades` |
| Vocabulário do pedido passa ao vocabulário do laboratório: `CE`→`GV`, `PFC`→`PLAS`, `CP`→`PLQ` | `sgph_linhas_pedido` |
| Urgência numérica passa a texto: `1`→`ROTINA`, `2`→`URGENTE`, `3`→`EMERGENTE` | `sgph_pedidos` |
| `ativo` de 0/1 passa a verdadeiro/falso | `sgph_hospitais` |

As outras tabelas (atendimentos, sessões, receções, expedições, etc.) só levam a seleção da última fotografia.

## 3. Da Silver para o Gold

Ficheiro: `dw/04_gold.sql`. Pode correr-se quantas vezes for preciso.

### 3.1 O padrão de cada tabela

1. `CREATE TABLE IF NOT EXISTS`: cria a tabela só se ainda não existir.
2. `CREATE OR REPLACE VIEW stg.<tabela>`: uma vista que calcula como a tabela devia estar, a partir da Silver. O schema `stg` é apagado e recriado em cada execução (só tem vistas).
3. `MERGE INTO gold.<tabela>`: compara a tabela com a vista e escreve só a diferença.

Em geral:
- Se a linha não existe, insere.
- Se existe e alguma coluna mudou (`IS DISTINCT FROM`), atualiza.
- Se existe e é igual, não toca.
- Se a linha deixou de existir na vista, apaga (ver 3.4).

Por isso **duas execuções seguidas, sem mexer na origem, não escrevem nada**.

### 3.2 Dimensões

- **Chaves substitutas** (`sk_...`) para todas as dimensões. A `dim_dador` usa uma sequência (`gold.seq_dim_dador`), para que as chaves não mudem entre execuções.
- **Membros especiais** com chave 0 ou negativa, que não vêm da origem: `0` = "Desconhecido" ou "Não aplicável" e, na `dim_data`, `-1` = "Ainda não entregue". Os factos apontam para eles quando um marco ainda não aconteceu, em vez de ficarem com chave nula.
- **`dim_data`** não vem da Silver: é um calendário gerado (2024 a 2027).
- **`dim_dador` (SCD tipo 2)**: só dois atributos geram versão nova, o **concelho** (com distrito e região) e o **estado de elegibilidade**. A Silver guarda todas as mudanças do dador, mas só as que mexem nestes atributos criam versão no Gold. Mudanças de morada ou de telefone não criam versão.
  - A primeira versão começa na `data_registo` do dador, para que os factos antigos encontrem uma versão.
  - As versões seguintes começam no dia da mudança na fonte (`updated_at`), não no dia em que a extração a descobriu.
  - A versão anterior fecha no dia anterior (`data_fim`), e a corrente fica com `is_current = 1`.
  - Os atributos tipo 1 (data de nascimento, sexo, grupo sanguíneo) são corrigidos em todas as versões, sem criar versão nova.
- **`dim_ponto_recolha` (SCD tipo 1)**: guarda só o valor atual, sem versões.

### 3.3 Factos

- Cada cadeia tem **factos de detalhe**, um por acontecimento, e uma **tabela principal** construída a partir deles:

| Cadeia | Factos de detalhe | Tabela principal | Grão |
| --- | --- | --- | --- |
| Dádiva | `fact_check_in`, `fact_triagem`, `fact_colheita`, `fact_check_out`, `fact_suspensao` | `fact_dadiva` | A visita completa de um dador |
| Produto | `fact_envio`, `fact_chegada`, `fact_analise`, `fact_reparticao`, `fact_embalagem`, `fact_registo_stock` | `fact_processamento_produto` | Uma unidade de componente |
| Pedido | `fact_pedido_hospital`, `fact_snapshot_pedidos`, `fact_distribuicao_envio`, `fact_atualizacao_stock`, `fact_chegada_hospital` | `fact_gestao_pedidos` | Uma linha de pedido |

- As tabelas principais são **snapshots acumulados**: uma linha por visita, unidade ou linha de pedido, com uma coluna de data para cada marco. Um marco que ainda não aconteceu aponta para a linha 0 ou `-1` da `dim_data`.
- `fact_dadiva` junta o check-in aos restantes factos (triagem, colheita, check-out) pelo `num_atendimento`. As medidas de duração (`min_chegada_triagem`, `min_triagem_colheita`, `min_colheita_saida`, `min_visita_total`) são calculadas a partir das datas e horas. O `min_colheita_saida` é a duração da colheita mais uma constante de 15 minutos (pressuposto do modelo, confirmado com quem escreveu o Gold).
- Há ainda `fact_stock_diario` (snapshot periódico, uma linha por dia, tipo, grupo e local) e `fact_cobertura_mensal` (agregado por mês).
- As versões atuais da Silver são as que têm `_valido_ate IS NULL`. É delas que o Gold lê os dadores, as unidades e os pedidos.

### 3.4 Remoções na origem

| O que se remove na fonte | O que acontece no Gold |
| --- | --- |
| Um facto (por exemplo uma linha de pedido) | A linha desaparece do Gold (`WHEN NOT MATCHED BY SOURCE THEN DELETE`). Se a origem diz que o acontecimento não existiu, não fica |
| Um dador | A `dim_dador` não apaga versões. O histórico fica |
| Um membro das outras dimensões derivadas da origem | O `MERGE` apaga o membro, exceto os membros especiais (chave 0 ou negativa) |

**Demonstração:** a linha de pedido 45536 é apagada na fonte pela `simular_dia.py`. Depois de extrair e correr Silver e Gold, deixa de existir na `fact_gestao_pedidos`.

## 4. Pontos a confirmar

- O cabeçalho do `04_gold.sql` diz que as dimensões nunca perdem membros, mas 11 dimensões (por exemplo `dim_local`, `dim_ponto_recolha`, `dim_profissional`) têm `WHEN NOT MATCHED BY SOURCE ... THEN DELETE` para chaves maiores que 0. Convém confirmar se é intencional, porque há factos antigos que apontam para esses membros.
