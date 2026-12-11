# Star 1: Atendimentos

## 1. Processo
Dádiva de sangue. Origem: Sistema de Gestão de Dadores e Dádivas.

## 2. Granularidade
Uma linha = um atendimento de um dador num ponto de recolha, num dia, com ou sem dádiva.

Alternativas consideradas:
- Uma linha por dádiva: rejeitada, porque perdia os dadores não aptos e impedia a questão 9.
- Uma linha por ponto de recolha e dia (totais): rejeitada, porque perdia o dador e impedia a questão 10.
- Escolhida, uma linha por atendimento: é o nível mais detalhado e responde às questões 8, 9 e 10. Consequência: cerca de 33 000 linhas por ano, um volume pequeno.

## 3. Dimensões
- dim_data: data, dia, dia da semana, mês, ano, fim de semana. Chave AAAAMMDD.
- dim_dador (SCD2): código, data de nascimento, localidade, data de início, data de fim.
- dim_grupo_sanguineo: grupo (O+, O−, A+...).
- dim_ponto_recolha: nome, tipo (posto fixo ou sessão móvel), localidade.
- dim_triagem (junk): resultado da triagem, motivo de não apto, tipo de atendimento.
- num_atendimento (degenerada): fica na tabela de factos.

Hierarquias:
- dim_data: dia → mês → ano.
- dim_ponto_recolha: ponto → localidade.

Conformidade:
- dim_data e dim_grupo_sanguineo são partilhadas com os outros stars.
- dim_dador, dim_ponto_recolha e dim_triagem são só deste star.

## 4. Factos (fact_atendimento)
Tipo: transacional, uma linha por evento, que não muda depois de registada.

| Facto | Unidade | Origem | Regra de cálculo |
|---|---|---|---|
| qtd_atendimentos | atendimentos | registo do atendimento | sempre 1 |
| dadiva_efetuada | dádivas | resultado da colheita | 1 se houve colheita, 0 se não |

## 5. Classificação SCD
| Dimensão | Coluna | Tipo |
|---|---|---|
| dim_dador | sk_dador | surrogate key |
| | cod_dador | business key |
| | data_nascimento | tipo 1 |
| | localidade | tipo 2 |
| | data_inicio, data_fim | controlo do tipo 2 (atual: data_fim vazia) |
| dim_data | todas | tipo 0 |
| dim_grupo_sanguineo | grupo | tipo 0 |
| dim_ponto_recolha | nome, tipo, localidade | tipo 1 |
| dim_triagem | todas | tipo 0 |

## 6. Regras SCD2 da dim_dador
Membros desconhecidos:
- Linha especial sk_dador = 0, "Desconhecido".
- Um atendimento sem dador identificado liga a essa linha, em vez de ficar com a FK vazia.

Membros tardios:
- A versão mais recente identifica-se pela data_fim vazia, nunca pela chave mais alta.

Associação dos factos à versão certa:
- Cada atendimento liga à versão do dador em que
  data_inicio <= data do atendimento < data_fim (ou data_fim vazia).
- Exemplo: um atendimento de 2024 liga à versão de Lisboa; um de 2025, à do Porto.

## 7. Aditividade

| Medida | Unidade e significado | Tipo | Aditiva em | Regra de cálculo |
|---|---|---|---|---|
| qtd_atendimentos | atendimentos: pessoas atendidas | aditiva | todas as dimensões | SUM |
| dadiva_efetuada | dádivas: atendimentos com colheita | aditiva | todas as dimensões | SUM |
| taxa_dadiva (derivada) | %: dádivas por atendimento | não aditiva | nenhuma | SUM(dadiva_efetuada) ÷ SUM(qtd_atendimentos) |

Componentes aditivas da taxa_dadiva: dadiva_efetuada (numerador) e qtd_atendimentos (denominador).
Regra: soma-se primeiro cada componente ao nível pedido (ex.: mês) e só depois se divide. Nunca se somam nem se fazem médias de percentagens.

Medidas semi-aditivas: nenhuma neste star.

## 8. Dicionário de dados

### fact_atendimento
Uma linha por atendimento de um dador num ponto de recolha, num dia, com ou sem dádiva.

| Coluna | Tipo | Chave | Relação | Descrição |
|---|---|---|---|---|
| sk_data | int | FK | dim_data.sk_data | Dia em que o atendimento aconteceu, no formato AAAAMMDD (ex.: 20250314). Permite analisar por dia, mês, ano, dia da semana ou fim de semana. |
| sk_dador | int | FK | dim_dador.sk_dador | Dador atendido, na versão dos seus dados que era válida no dia do atendimento. |
| sk_grupo_sanguineo | int | FK | dim_grupo_sanguineo.sk_grupo_sanguineo | Grupo sanguíneo do dador. Dimensão partilhada com os outros stars, o que permite cruzar atendimentos com stock e pedidos por grupo. |
| sk_ponto_recolha | int | FK | dim_ponto_recolha.sk_ponto_recolha | Posto fixo ou sessão móvel onde o atendimento foi feito. Permite comparar pontos e localidades. |
| sk_triagem | int | FK | dim_triagem.sk_triagem | Combinação de resultado da triagem, motivo de não apto e tipo de atendimento. Permite separar aptos de não aptos, e agendados de espontâneos. |
| num_atendimento | varchar | degenerada | — | Código do atendimento no sistema de origem (ex.: AT-00123). Serve para encontrar um atendimento concreto e para evitar duplicados na carga. |
| qtd_atendimentos | int | medida | — | Vale sempre 1. Somada, dá o número de atendimentos em qualquer dimensão. Aditiva. |
| dadiva_efetuada | int | medida | — | 1 se houve colheita de sangue, 0 se não (ex.: dador não apto). Somada, dá o número de dádivas. Aditiva. |

### dim_data
Uma linha por dia do calendário, mais a linha especial −1, "Ainda não entregue", usada pelo star pedidos. Partilhada com todos os stars.

| Coluna | Tipo | Chave | Descrição |
|---|---|---|---|
| sk_data | int | PK | Data no formato AAAAMMDD (ex.: 20250314). Legível e ordenável. |
| data | date | | Data completa (ex.: 2025-03-14). |
| dia | int | | Dia do mês, de 1 a 31 (ex.: 14). |
| dia_semana | varchar | | Nome do dia (segunda a domingo). Permite ver em que dias há mais atendimentos. |
| mes | varchar | | Nome do mês (janeiro a dezembro). Nível intermédio da hierarquia dia → mês → ano. |
| ano | int | | Ano (ex.: 2025). Nível mais alto da hierarquia. |
| fim_semana | boolean | | Verdadeiro ao sábado e domingo. Permite comparar dias úteis com fins de semana. |

### dim_dador (SCD2)
Uma linha por versão de cada dador. Um dador tem uma versão nova sempre que muda de localidade.

| Coluna | Tipo | Chave | Descrição |
|---|---|---|---|
| sk_dador | int | PK (surrogate) | Identifica cada versão do dador. Gerada no data warehouse. 0 = linha "Desconhecido". |
| cod_dador | varchar | business key | Código do dador no sistema de origem (ex.: D001). É igual em todas as versões do mesmo dador, e permite contar dadores distintos e ver se voltam. |
| data_nascimento | date | | Data de nascimento do dador. SCD tipo 1: se for corrigida, substitui o valor antigo, sem histórico. |
| localidade | varchar | | Localidade de residência do dador. SCD tipo 2: quando muda, cria uma nova versão e a antiga é guardada. |
| data_inicio | date | | Dia a partir do qual esta versão é válida. |
| data_fim | date | | Último dia de validade desta versão. Vazia na versão atual. |

### dim_grupo_sanguineo
Uma linha por grupo sanguíneo. Partilhada com todos os stars.

| Coluna | Tipo | Chave | Descrição |
|---|---|---|---|
| sk_grupo_sanguineo | int | PK | Identifica cada grupo. |
| grupo | varchar | | Grupo e fator Rh: O+, O−, A+, A−, B+, B−, AB+, AB−. Nunca muda (tipo 0). |

### dim_ponto_recolha
Uma linha por posto fixo ou sessão móvel.

| Coluna | Tipo | Chave | Descrição |
|---|---|---|---|
| sk_ponto_recolha | int | PK | Identifica cada ponto de recolha. |
| nome | varchar | | Nome do posto ou da sessão (ex.: Posto Porto Centro). |
| tipo | varchar | | "fixo" para postos permanentes, "móvel" para sessões temporárias (ex.: numa feira). |
| localidade | varchar | | Localidade onde o ponto fica. Nível acima na hierarquia ponto → localidade. |

### dim_triagem (junk)
Uma linha por cada combinação possível de características do atendimento.

| Coluna | Tipo | Chave | Descrição |
|---|---|---|---|
| sk_triagem | int | PK | Identifica cada combinação. |
| resultado | varchar | | Resultado da triagem: "apto" ou "não apto". |
| motivo_nao_apto | varchar | | Razão pela qual o dador não pôde dar sangue. Vazio quando o resultado é "apto". |
| tipo | varchar | | Como o dador chegou: "agendado" (com marcação) ou "espontâneo" (sem marcação). |
