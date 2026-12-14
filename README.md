# Hemora DW: data warehouse de uma rede regional de sangue

A **Hemora** é uma rede regional fictícia que recolhe sangue de dadores, separa-o em
componentes (GV, PLAS, PLQ) e abastece 25 hospitais. O problema de negócio: há grupos
sanguíneos em falta enquanto outros componentes expiram em stock.

Este projeto constrói um data warehouse em **Kimball** (esquemas em estrela) que permite
responder a essas perguntas, e guarda o **histórico** dos dadores (SCD tipo 2).

## Como os dados fluem

```
 4 sistemas de origem        Bronze              Silver                  Gold
 (bases separadas)           (cópia bruta)       (limpo, normalizado)    (estrelas)

 sgdd  dadores       ─┐
 sil   laboratório   ─┼──▶  22 tabelas   ──▶   22 tabelas        ──▶   dimensões + factos
 sgi   inventário    ─┤     cada extração       limpas; 5 delas        3 cadeias + 2 factos
 sgph  pedidos       ─┘     acrescenta uma      com versões             de stock e cobertura
                            fotografia
```

| Camada | O que guarda | Como é criada |
| --- | --- | --- |
| Bronze | Uma fotografia completa das 22 tabelas das fontes, com a hora da extração (`_extraido_em`). Nunca se apaga nem se altera | `scripts/extracao/extrair.py` |
| Silver | Os dados limpos e normalizados. É apagado e reconstruído em cada execução. Para 17 tabelas usa só a **última** fotografia da Bronze. Para as 5 que mudam ao longo do tempo (dadores, unidades do laboratório, unidades do inventário, pedidos e linhas de pedido) compara **todas** as fotografias e guarda uma linha por versão, com `_valido_de`, `_valido_ate`, `_operacao` e `_removido` | `dw/03_silver.sql` |
| Gold | Dimensões e factos, prontos para consultas. É atualizado por **merge**: só escreve o que mudou. O histórico das dimensões (SCD tipo 2) fica guardado aqui | `dw/04_gold.sql` |

O Gold tem três cadeias, cada uma com uma tabela principal:

| Cadeia | Tabela principal | Grão (uma linha por...) |
| --- | --- | --- |
| Dádiva | `gold.fact_dadiva` | visita completa de um dador |
| Produto | `gold.fact_processamento_produto` | unidade de componente sanguíneo |
| Pedido | `gold.fact_gestao_pedidos` | linha de pedido de um hospital |

Há ainda `gold.fact_stock_diario` (stock por dia) e `gold.fact_cobertura_mensal`
(agregado por mês). A dimensão `gold.dim_dador` é **SCD tipo 2**: cada mudança de concelho
ou de elegibilidade cria uma versão nova do dador, com `data_inicio`, `data_fim` e `is_current`.

## O que precisa

- **Docker** com Docker Compose. Não é preciso mais nada.
- As portas 3000, 3307, 5433, 5434, 5435 e 5436 livres.

## Instalar e correr (de raiz)

Corra os comandos na pasta do projeto, um de cada vez.

1. Arrancar tudo. Na primeira vez, as 4 fontes carregam os CSV de `dados/` sozinhas
   (cerca de 83 MB) e o DW cria os schemas:

   ```bash
   docker compose up -d
   ```

2. Esperar que as 4 fontes acabem de carregar. O Docker não avisa, por isso confirme que
   cada uma já tem dados. Corra os quatro comandos; todos devem dar um número maior que zero
   (os dadores devem dar 30415). Se algum der erro ou `0`, espere meio minuto e repita:

   ```bash
   docker compose exec sgdd psql -U shut -d sgdd -c "SELECT count(*) FROM dadores;"
   docker compose exec sil psql -U shut -d sil -c "SELECT count(*) FROM unidades;"
   docker compose exec sgi psql -U shut -d sgi -c "SELECT count(*) FROM unidades;"
   docker compose exec sgph sh -c 'mysql -ushut -p"$MYSQL_PASSWORD" sgph -e "SELECT count(*) FROM pedidos;"'
   ```

3. Tirar a primeira fotografia das fontes para o Bronze:

   ```bash
   docker compose run --rm --build extracao
   ```

   No fim aparece `Fotografia gravada na Bronze.`

4. Construir o Silver e depois o Gold a partir do Bronze:

   ```bash
   docker compose exec dw psql -U shut -d dw -v ON_ERROR_STOP=1 -f /docker-entrypoint-initdb.d/03_silver.sql
   docker compose exec dw psql -U shut -d dw -v ON_ERROR_STOP=1 -f /docker-entrypoint-initdb.d/04_gold.sql
   ```

   O Gold demora alguns minutos.

5. Confirmar que está preenchido:

   ```bash
   docker compose exec dw psql -U shut -d dw -c "SELECT (SELECT count(*) FROM silver.sgdd_dadores) AS silver_dadores, (SELECT count(*) FROM gold.dim_dador) AS dim_dador, (SELECT count(*) FROM gold.fact_dadiva) AS fact_dadiva, (SELECT count(*) FROM gold.fact_gestao_pedidos) AS fact_pedidos;"
   ```

   Numa instalação limpa devem aparecer 30415, 30416, 66775 e 45549.

## Ligar-se à base de dados

| Serviço | Endereço | Base | Utilizador |
| --- | --- | --- | --- |
| Data warehouse (Bronze, Silver, Gold) | `localhost:5436` | `dw` | `shut` |
| Fonte dos dadores | `localhost:5433` | `sgdd` | `shut` |
| Fonte do laboratório | `localhost:5434` | `sil` | `shut` |
| Fonte do inventário | `localhost:5435` | `sgi` | `shut` |
| Fonte dos pedidos (MySQL) | `localhost:3307` | `sgph` | `shut` |
| Metabase (gráficos) | `http://localhost:3000` | | |

A palavra-passe está no `docker-compose.yml`. São credenciais de demonstração, só para uso local.

As consultas aos indicadores estão em `indicadores/` e as questões analíticas em `analytics/`.

## A demonstração: dados que mudam

O programa `scripts/extracao/simular_dia.py` escreve nas fontes o que aconteceu no dia
1 de dezembro de 2026, com casos fixos, para a demonstração ser sempre a mesma.
Corre-se entre duas extrações:

```bash
docker compose run --rm --build extracao python simular_dia.py
docker compose run --rm --build extracao
docker compose exec dw psql -U shut -d dw -v ON_ERROR_STOP=1 -f /docker-entrypoint-initdb.d/03_silver.sql
docker compose exec dw psql -U shut -d dw -v ON_ERROR_STOP=1 -f /docker-entrypoint-initdb.d/04_gold.sql
```

O que muda nas fontes, e o que se vê no Gold:

| Mudança na fonte | Efeito esperado no Gold |
| --- | --- |
| Dador A (110247) muda de Coimbra para Leiria | SCD2: a versão de Coimbra fecha a 2026-11-30 e abre uma de Leiria a 2026-12-01 |
| Dador B (107013) é suspenso na triagem | SCD2: a versão ATIVO fecha e abre uma SUSPENSO_TEMP |
| Dador C (111303) muda de telefone | SCD1: não cria versão nova, o telefone nem entra no Gold |
| Dois pedidos novos e uma linha de pedido apagada (a 45536) | Há duas linhas novas na `fact_gestao_pedidos`, e a linha apagada deixa de existir no Gold |

Para ver as versões dos dadores A, B e C:

```sql
SELECT sk_dador, cod_dador, regiao, estado_elegibilidade, data_inicio, data_fim, is_current
FROM gold.dim_dador
WHERE cod_dador IN ('110247', '107013', '111303')
ORDER BY cod_dador, data_inicio;
```

Resultado esperado: duas linhas para cada um dos dadores A e B (a primeira com
`is_current = 0`) e uma só para o C.

Testado a partir de um clone limpo do GitHub: depois da demonstração, a `fact_dadiva` passa
de 66775 para 66780 linhas e a `fact_gestao_pedidos` de 45549 para 45552 (4 linhas dos
pedidos novos, menos a linha 45536 apagada).

A simulação só corre uma vez por base de dados. Para repetir, comece do zero (ver abaixo).

### Segunda execução sem mudanças

O Gold usa `MERGE`: só escreve o que mudou. Se correr o Gold outra vez sem mexer nas
fontes, não deve escrever nada. Para testar, corra o passo do Gold de novo:

```bash
docker compose exec dw psql -U shut -d dw -v ON_ERROR_STOP=1 -f /docker-entrypoint-initdb.d/04_gold.sql
```

Resultado esperado: nenhum `MERGE`, `INSERT`, `UPDATE` ou `DELETE` com mais de zero linhas,
e a consulta dos dadores A, B e C acima devolve exatamente as mesmas linhas, com os
mesmos `sk_dador`. Se uma segunda execução criasse versões novas, as chaves mudavam.

## Estrutura do projeto

| Pasta ou ficheiro | O que é |
| --- | --- |
| `docker-compose.yml` | As 4 fontes, o DW, o Metabase e o serviço de extração |
| `fontes/` | Scripts que criam e carregam cada fonte |
| `dados/fontes/` | Os CSV com os dados gerados |
| `scripts/gerador/` | O gerador de dados sintéticos e os seus pressupostos |
| `scripts/extracao/` | `extrair.py` (fonte para Bronze), `simular_dia.py` (demonstração) |
| `dw/01_schemas.sql`, `02_bronze_schema.sql` | Schemas e tabelas do Bronze |
| `dw/03_silver.sql` | Construção do Silver |
| `dw/04_gold.sql` | Construção do Gold |
| `indicadores/` | Indicadores (KPI) em SQL, um ficheiro por indicador |
| `analytics/` | Questões analíticas |

## Limitações conhecidas

- **Remoções na origem.** Um facto apagado na origem é apagado do Gold (um facto é um
  acontecimento: se a origem diz que não aconteceu, não fica). Uma dimensão nunca perde
  membros, porque há factos antigos a apontar para eles. Os membros especiais (chave 0 ou
  negativa) nunca saem.
- **`Connection refused` na extração.** Quer dizer que uma das fontes ainda está a carregar os
  CSV. Não é um erro do código: confirme as 4 fontes (passo 2) e repita
  `docker compose run --rm extracao`. A extração é feita numa só transação, por isso uma
  tentativa falhada não deixa nada gravado na Bronze.
- **Avisos `already exists, skipping` no Gold.** São normais: o Postgres corre o `04_gold.sql`
  no primeiro arranque, ainda com a Bronze vazia, e cria as tabelas. A execução do passo 4 enche-as.
- **Passos manuais.** O Silver e o Gold têm de ser corridos à mão depois de cada extração
  (passo 4), e é preciso esperar que as fontes carreguem (passo 2).
- **Sem stock hospitalar.** Os dados gerados não incluem o stock de cada hospital, por isso
  essa pergunta do caso de negócio não é respondida.
- **Credenciais em claro** no `docker-compose.yml`, só aceitáveis num ambiente local de demonstração.

## Começar do zero

Apaga todos os dados das bases (fontes e DW). O código e os CSV ficam, e tudo volta a ser
gerado pelos passos acima:

```bash
docker compose down -v
```

## Uso de inteligência artificial

Este trabalho recorreu a ferramentas de inteligência artificial de forma assistida e crítica,
sobretudo na escrita de código: o gerador de dados sintéticos, os programas de extração e de
simulação, os scripts de perfil e de diagramas, e parte do SQL repetitivo do Silver e do Gold.
As decisões de modelação dimensional foram do grupo: a escolha do processo de negócio, a
definição da granularidade de cada tabela principal, as dimensões e as hierarquias, a
distinção entre atributos de tipo 1 e de tipo 2, as medidas e a sua aditividade, e as
alternativas de grão que foram ponderadas e recusadas. Todo o código sugerido foi lido,
alterado quando era preciso, executado e confirmado contra os dados, e nenhum resultado
apresentado neste repositório foi aceite sem ser verificado na base.

| Nome | Nº de aluno
| Carla Andrade | 2100071 
| Cláudio Silva | 2260375 
| Paula Dias | 2260389 
| Filipe Batista | 2190197 
