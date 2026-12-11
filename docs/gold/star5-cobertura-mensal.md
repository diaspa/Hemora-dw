# Star 5: Cobertura mensal

## 1. Processo
Comparação mensal entre a produção e os pedidos. Origem: as tabelas de factos dos stars produtos (fact_produto) e pedidos (fact_pedido), e não um sistema de origem.

## 2. Granularidade
Uma linha = os totais de um mês, para um tipo de produto e um grupo sanguíneo: sacos aprovados e sacos rejeitados no laboratório, e sacos pedidos pelos hospitais.

Tipo: agregado. Não guarda acontecimentos novos, só resume dados que já estão noutros stars.

Alternativas consideradas:
- Sem star, só a consulta que junta os dois stars (drill-across), corrida sempre que alguém faz a pergunta: rejeitada como solução final. O drill-across mantém-se, mas é usado para preencher o star 5, e os totais ficam guardados já feitos. Isso traz duas vantagens:
  1. A consulta fica muito mais simples e mais rápida: lê umas centenas de linhas (12 meses × 4 produtos × 8 grupos = 384 por ano) em vez de 65 000 sacos e milhares de pedidos.
  2. Toda a gente usa o mesmo número para o KPI "rácio de cobertura mensal" (questão 7), em vez de cada um fazer a sua conta.
- Uma linha por dia: rejeitada, porque a questão 7 pergunta por meses.
- Uma linha por mês, produto, grupo e hospital: rejeitada, porque a produção não tem hospital: o saco é feito antes de se saber para onde vai.
- Escolhida, uma linha por mês, tipo de produto e grupo sanguíneo: responde à questão 7.

Pressuposto: há uma linha sempre que houve produção ou pedidos nesse mês; o que não aconteceu fica a 0.

## 3. Dimensões
- dim_data: mês dos totais. A mesma dim_data dos outros stars; cada mês liga ao seu dia 1 (ex.: março de 2025 → 20250301). Para os sacos, é o mês em que foram produzidos; para os pedidos, é o mês em que o hospital fez o pedido.
- dim_tipo_produto: a mesma dos stars produtos, stock diário e pedidos.
- dim_grupo_sanguineo: a mesma dos outros stars.

Hierarquias:
- dim_data: mês → ano (o dia não se usa neste star).
- dim_tipo_produto: tipo de produto → categoria.

Conformidade:
- dim_data, dim_tipo_produto e dim_grupo_sanguineo são partilhadas com os outros stars.

## 4. Factos (fact_cobertura_mensal)
Tipo: agregado, construído a partir das tabelas fact_produto e fact_pedido.

| Facto | Unidade | Origem | Regra de cálculo |
|---|---|---|---|
| sacos_aprovados | sacos | fact_produto | sacos produzidos no mês e aprovados na análise: SUM(qtd_sacos) − SUM(saco_rejeitado) |
| sacos_rejeitados | sacos | fact_produto | sacos produzidos no mês e rejeitados na análise: SUM(saco_rejeitado) |
| qtd_pedida | sacos | fact_pedido | sacos pedidos pelos hospitais no mês do pedido: SUM(qtd_pedida) |

## 5. Classificação SCD
| Dimensão | Coluna | Tipo |
|---|---|---|
| dim_data | todas | tipo 0 |
| dim_grupo_sanguineo | grupo | tipo 0 |
| dim_tipo_produto | tipo_produto, categoria | tipo 1 |

## 6. Aditividade
| Medida | Unidade e significado | Tipo | Aditiva em | Regra de cálculo |
|---|---|---|---|---|
| sacos_aprovados | sacos: sacos produzidos e aprovados na análise | aditiva | todas as dimensões | SUM |
| sacos_rejeitados | sacos: sacos produzidos e rejeitados na análise | aditiva | todas as dimensões | SUM |
| qtd_pedida | sacos: sacos pedidos pelos hospitais | aditiva | todas as dimensões | SUM |
| racio_cobertura (derivada) | sacos aprovados por saco pedido | não aditiva | nenhuma | SUM(sacos_aprovados) ÷ SUM(qtd_pedida) |

Componentes aditivas do racio_cobertura: sacos_aprovados (numerador) e qtd_pedida (denominador).
Regra: soma-se primeiro cada componente ao nível pedido (ex.: ano) e só depois se divide. Nunca se somam nem se fazem médias de rácios.

Medidas semi-aditivas: nenhuma neste star.

## 7. Dicionário de dados

### fact_cobertura_mensal
Uma linha por mês, tipo de produto e grupo sanguíneo.

| Coluna | Tipo | Chave | Relação | Descrição |
|---|---|---|---|---|
| sk_data | int | FK | dim_data.sk_data | Mês dos totais, guardado como o dia 1 desse mês no formato AAAAMMDD (ex.: 20250301 = março de 2025). Permite analisar por mês ou ano (questão 7). |
| sk_tipo_produto | int | FK | dim_tipo_produto.sk_tipo_produto | Tipo de produto. Dimensão partilhada com os stars produtos, stock diário e pedidos. |
| sk_grupo_sanguineo | int | FK | dim_grupo_sanguineo.sk_grupo_sanguineo | Grupo sanguíneo. Dimensão partilhada com os outros stars. |
| sacos_aprovados | int | medida | — | Sacos produzidos no mês e aprovados na análise. Vem do star produtos. 0 se não houve produção. Aditiva. |
| sacos_rejeitados | int | medida | — | Sacos produzidos no mês e rejeitados na análise. Vem do star produtos. 0 se não houve produção. Aditiva. |
| qtd_pedida | int | medida | — | Sacos pedidos pelos hospitais no mês do pedido. Vem do star pedidos. 0 se não houve pedidos. Aditiva. |

### dim_data
Uma linha por dia do calendário, mais a linha especial −1, "Ainda não entregue", usada pelo star pedidos. Partilhada com todos os stars. Neste star só se usa o dia 1 de cada mês.

| Coluna | Tipo | Chave | Descrição |
|---|---|---|---|
| sk_data | int | PK | Data no formato AAAAMMDD (ex.: 20250314). Legível e ordenável. |
| data | date | | Data completa (ex.: 2025-03-14). |
| dia | int | | Dia do mês, de 1 a 31 (ex.: 14). |
| dia_semana | varchar | | Nome do dia (segunda a domingo). |
| mes | varchar | | Nome do mês (janeiro a dezembro). Nível intermédio da hierarquia dia → mês → ano. |
| ano | int | | Ano (ex.: 2025). Nível mais alto da hierarquia. |
| fim_semana | boolean | | Verdadeiro ao sábado e domingo. Permite comparar dias úteis com fins de semana. |

### dim_tipo_produto
Uma linha por tipo de produto. Partilhada com os stars produtos, stock diário e pedidos.

| Coluna | Tipo | Chave | Descrição |
|---|---|---|---|
| sk_tipo_produto | int | PK | Identifica cada tipo de produto. |
| tipo_produto | varchar | | Sangue total, glóbulos vermelhos, plasma ou plaquetas. Nível mais baixo da hierarquia. SCD tipo 1. |
| categoria | varchar | | "sangue total" ou "componente". Nível mais alto da hierarquia; permite comparar sacos inteiros com sacos separados. SCD tipo 1. |

### dim_grupo_sanguineo
Uma linha por grupo sanguíneo. Partilhada com todos os stars.

| Coluna | Tipo | Chave | Descrição |
|---|---|---|---|
| sk_grupo_sanguineo | int | PK | Identifica cada grupo. |
| grupo | varchar | | Grupo e fator Rh: O+, O−, A+, A−, B+, B−, AB+, AB−. Nunca muda (tipo 0). |
