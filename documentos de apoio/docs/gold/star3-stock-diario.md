# Star 3: Stock diário

## 1. Processo
Gestão de inventário. Origem: Sistema de Gestão de Inventário (stock central do Hemora) e ficheiros diários enviados pelos hospitais (stock dos hospitais).

## 2. Granularidade
Uma linha = o stock de um tipo de produto e grupo sanguíneo, com a mesma data de validade, num local (o stock central do Hemora, no laboratório, ou um dos 25 hospitais), num dia.

Tipo: snapshot periódico. Todos os dias tira-se uma "fotografia" ao stock, haja ou não movimentos.

Alternativas consideradas:
- Uma linha por movimento de stock (entrada ou saída): rejeitada, porque para saber o stock de um dia era preciso somar todos os movimentos desde o início.
- Uma linha por produto, grupo e dia, sem local: rejeitada, porque perdia o stock de cada hospital (questão 4).
- Escolhida, uma linha por produto, grupo, validade, local e dia: responde às questões 2, 4 e 6.

Pressuposto: os ficheiros dos hospitais trazem a data de validade de cada linha.

Momento da fotografia: o stock no momento em que os dados são recolhidos. No stock central, na hora da carga noturna; nos hospitais, às 6:00, hora de envio do ficheiro.

## 3. Dimensões
- dim_data: dia da fotografia ao stock. A mesma dos outros stars.
- dim_data (data de validade): último dia em que os sacos podem ser usados. A mesma dim_data, usada uma segunda vez com outro papel.
- dim_tipo_produto: a mesma do star produtos.
- dim_grupo_sanguineo: a mesma dos outros stars.
- dim_local: stock central do Hemora ou um dos 25 hospitais. Atributos: nome, tipo de local (stock central ou hospital), localidade.

Hierarquias:
- dim_data: dia → mês → ano.
- dim_tipo_produto: tipo de produto → categoria.
- dim_local: local → localidade.

Conformidade:
- dim_data, dim_tipo_produto e dim_grupo_sanguineo são partilhadas com os outros stars.
- dim_local é partilhada com o star pedidos.

## 4. Factos (fact_stock_diario)
Tipo: snapshot periódico.

| Facto | Unidade | Origem | Regra de cálculo |
|---|---|---|---|
| qtd_sacos_stock | sacos | contagem do stock | sacos na prateleira no momento da fotografia |
| sacos_expedidos | sacos | saídas para hospitais | sacos enviados desde a fotografia anterior; só no stock central, 0 nos hospitais |
| sacos_expirados | sacos | abates por validade | sacos que expiraram desde a fotografia anterior; só no stock central, 0 nos hospitais |

## 5. Classificação SCD
| Dimensão | Coluna | Tipo |
|---|---|---|
| dim_data (dia e validade) | todas | tipo 0 |
| dim_grupo_sanguineo | grupo | tipo 0 |
| dim_tipo_produto | tipo_produto, categoria | tipo 1 |
| dim_local | nome, tipo_local, localidade | tipo 1 |

## 6. Aditividade
| Medida | Unidade e significado | Tipo | Aditiva em | Regra de cálculo |
|---|---|---|---|---|
| qtd_sacos_stock | sacos: sacos na prateleira | semi-aditiva | produto, grupo, validade, local; nunca na data | SUM num só dia; ao longo do tempo, usar o valor de um dia (ex.: o último do mês) ou a média |
| sacos_expedidos | sacos: enviados para hospitais | aditiva | todas as dimensões | SUM |
| sacos_expirados | sacos: perdidos por validade | aditiva | todas as dimensões | SUM |

Exemplo da regra semi-aditiva: o stock de plaquetas O− no stock central e em 2 hospitais no mesmo dia soma-se (3 + 2 + 1 = 6 sacos na rede). O stock de segunda (6) e de terça (5) não se soma: não há 11 sacos.

Medidas não aditivas: nenhuma guardada neste star. Os dias de cobertura (questão 6) calculam-se com o stock deste star e os pedidos do star pedidos.

## 7. Dicionário de dados

### fact_stock_diario
Uma linha por tipo de produto, grupo sanguíneo, data de validade, local e dia.

| Coluna | Tipo | Chave | Relação | Descrição |
|---|---|---|---|---|
| sk_data | int | FK | dim_data.sk_data | Dia da fotografia ao stock, no formato AAAAMMDD (ex.: 20250316). Permite ver a evolução do stock dia a dia. |
| sk_data_validade | int | FK | dim_data.sk_data | Último dia em que os sacos desta linha podem ser usados (ex.: 20250318). Permite saber quantos sacos expiram nos próximos dias. |
| sk_tipo_produto | int | FK | dim_tipo_produto.sk_tipo_produto | Tipo de produto em stock. Dimensão partilhada com os stars produtos e pedidos. |
| sk_grupo_sanguineo | int | FK | dim_grupo_sanguineo.sk_grupo_sanguineo | Grupo sanguíneo do stock. Dimensão partilhada com os outros stars. |
| sk_local | int | FK | dim_local.sk_local | Stock central do Hemora ou hospital onde está o stock. Dimensão partilhada com o star pedidos. |
| qtd_sacos_stock | int | medida | — | Sacos na prateleira no momento da fotografia. Semi-aditiva: soma-se no mesmo dia, nunca ao longo dos dias. |
| sacos_expedidos | int | medida | — | Sacos enviados para hospitais desde a fotografia anterior. Só no stock central; 0 nos hospitais. Aditiva. |
| sacos_expirados | int | medida | — | Sacos abatidos por expirarem desde a fotografia anterior. Só no stock central; 0 nos hospitais. Aditiva. |

### dim_data
Uma linha por dia do calendário, mais a linha especial −1, "Ainda não entregue", usada pelo star pedidos. Partilhada com todos os stars. Usada duas vezes neste star: dia da fotografia e data de validade.

| Coluna | Tipo | Chave | Descrição |
|---|---|---|---|
| sk_data | int | PK | Data no formato AAAAMMDD (ex.: 20250314). Legível e ordenável. |
| data | date | | Data completa (ex.: 2025-03-14). |
| dia | int | | Dia do mês, de 1 a 31 (ex.: 14). |
| dia_semana | varchar | | Nome do dia (segunda a domingo). Permite ver em que dias o stock é mais baixo. |
| mes | varchar | | Nome do mês (janeiro a dezembro). Nível intermédio da hierarquia dia → mês → ano. |
| ano | int | | Ano (ex.: 2025). Nível mais alto da hierarquia. |
| fim_semana | boolean | | Verdadeiro ao sábado e domingo. Permite comparar dias úteis com fins de semana. |

### dim_tipo_produto
Uma linha por tipo de produto. Partilhada com os stars produtos e pedidos.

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

### dim_local
Uma linha por local com stock: o stock central do Hemora e os 25 hospitais. Partilhada com o star pedidos.

| Coluna | Tipo | Chave | Descrição |
|---|---|---|---|
| sk_local | int | PK | Identifica cada local. |
| nome | varchar | | Nome do local (ex.: Stock central Hemora, Hospital de Braga). SCD tipo 1. |
| tipo_local | varchar | | "stock central" ou "hospital". Permite separar o stock do Hemora do stock dos hospitais. SCD tipo 1. |
| localidade | varchar | | Localidade onde fica o local. Nível mais alto da hierarquia local → localidade. SCD tipo 1. |
