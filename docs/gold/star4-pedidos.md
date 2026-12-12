# Star 4: Pedidos

## 1. Processo
Pedidos hospitalares. Origem: Sistema de Gestão de Pedidos Hospitalares.

## 2. Granularidade
Uma linha = uma entrega de uma linha de pedido: os sacos de um tipo de produto e grupo sanguíneo pedidos por um hospital que são entregues de uma vez. Quando a entrega é parcial, cria-se uma nova linha, com o mesmo número de pedido, para os sacos que faltam.

Tipo: snapshot acumulado. Cada linha é criada com os sacos a entregar e atualizada quando estes são entregues ou cancelados, porque o pedido é recebido num momento e a encomenda é preparada e enviada noutro.

Alternativas consideradas:
- Uma linha por pedido: rejeitada, porque um pedido tem vários produtos e grupos, e uma só linha não permite medir a satisfação por tipo de produto e grupo (questão 5).
- Uma linha por expedição: rejeitada, porque uma linha de pedido sem nada enviado não teria linha, e perdiam-se precisamente os pedidos não satisfeitos (questão 5).
- Uma linha por linha de pedido, sempre atualizada: rejeitada, porque com entregas parciais só ficava a última entrega e perdia-se o histórico das anteriores.
- Escolhida, uma linha por entrega de uma linha de pedido: guarda o histórico de cada entrega e responde às questões 5, 6 e 7.

Pressuposto: cada pedido tem no máximo uma linha por tipo de produto e grupo sanguíneo.

## 3. Dimensões
- dim_data (data do pedido): dia em que o hospital fez o pedido. A mesma dos outros stars.
- dim_data (data de entrega): dia em que os sacos desta linha foram entregues. A mesma dim_data, usada uma segunda vez com outro papel. Enquanto não há entrega, usa a linha especial "Ainda não entregue" (chave −1).
- dim_local: hospital que fez o pedido. A mesma do star stock diário.
- dim_tipo_produto: a mesma dos stars produtos e stock diário.
- dim_grupo_sanguineo: a mesma dos outros stars.
- dim_estado_entrega: "por entregar", "entregue" ou "cancelada".
- num_pedido e num_entrega (códigos de origem, guardados na tabela de factos).

Hierarquias:
- dim_data: dia → mês → ano.
- dim_tipo_produto: tipo de produto → categoria.
- dim_local: local → localidade.

Conformidade:
- dim_data e dim_grupo_sanguineo são partilhadas com os outros stars.
- dim_tipo_produto é partilhada com os stars produtos e stock diário.
- dim_local é partilhada com o star stock diário.
- dim_estado_entrega é só deste star.

## 4. Factos (fact_pedido)
Tipo: snapshot acumulado.

| Facto | Unidade | Origem | Regra de cálculo |
|---|---|---|---|
| qtd_pedida | sacos | linha de pedido | sacos pedidos pelo hospital; só na 1.ª entrega, 0 nas seguintes |
| qtd_a_entregar | sacos | linha de pedido e entregas anteriores | sacos que faltam entregar quando a linha é criada |
| qtd_entregue | sacos | registo da entrega | sacos entregues nesta linha; 0 enquanto "por entregar" ou se "cancelada" |

## 5. Classificação SCD
| Dimensão | Coluna | Tipo |
|---|---|---|
| dim_data (pedido e entrega) | todas | tipo 0 |
| dim_grupo_sanguineo | grupo | tipo 0 |
| dim_tipo_produto | tipo_produto, categoria | tipo 1 |
| dim_local | nome, tipo_local, localidade | tipo 1 |
| dim_estado_entrega | estado | tipo 1 |

## 6. Aditividade
| Medida | Unidade e significado | Tipo | Aditiva em | Regra de cálculo |
|---|---|---|---|---|
| qtd_pedida | sacos: sacos pedidos pelo hospital | aditiva | todas as dimensões | SUM |
| qtd_a_entregar | sacos: sacos que faltam entregar quando a linha é criada | semi-aditiva | produto, grupo, local, data do pedido; nunca entre entregas da mesma linha de pedido | SUM só das linhas "por entregar" (dá os sacos em falta) |
| qtd_entregue | sacos: sacos entregues | aditiva | todas as dimensões | SUM |
| taxa_satisfacao (derivada) | %: sacos entregues por saco pedido | não aditiva | nenhuma | SUM(qtd_entregue) ÷ SUM(qtd_pedida) |
| dias_cobertura (derivada) | dias: para quantos dias chega o stock atual | não aditiva | nenhuma | stock de um dia (star stock diário) ÷ média diária de qtd_pedida |

Componentes aditivas da taxa_satisfacao: qtd_entregue (numerador) e qtd_pedida (denominador).
Componentes dos dias_cobertura: qtd_sacos_stock do star stock diário (numerador, semi-aditiva: só de um dia) e qtd_pedida deste star (denominador).
Regra: soma-se primeiro cada componente ao nível pedido (ex.: mês) e só depois se divide. Nunca se somam nem se fazem médias de percentagens.

## 7. Dicionário de dados

### fact_pedido
Uma linha por entrega de uma linha de pedido.

| Coluna | Tipo | Chave | Relação | Descrição |
|---|---|---|---|---|
| sk_data_pedido | int | FK | dim_data.sk_data | Dia em que o hospital fez o pedido, no formato AAAAMMDD (ex.: 20250314). Permite analisar a satisfação e os pedidos por mês (questões 5 e 7). |
| sk_data_entrega | int | FK | dim_data.sk_data | Dia em que os sacos desta linha foram entregues (ex.: 20250316). Vale −1 ("Ainda não entregue") enquanto não há entrega. |
| sk_tipo_produto | int | FK | dim_tipo_produto.sk_tipo_produto | Tipo de produto pedido. Dimensão partilhada com os stars produtos e stock diário. |
| sk_grupo_sanguineo | int | FK | dim_grupo_sanguineo.sk_grupo_sanguineo | Grupo sanguíneo pedido. Dimensão partilhada com os outros stars. |
| sk_local | int | FK | dim_local.sk_local | Hospital que fez o pedido. Dimensão partilhada com o star stock diário. |
| sk_estado_entrega | int | FK | dim_estado_entrega.sk_estado_entrega | Estado da linha: por entregar, entregue ou cancelada. |
| num_pedido | varchar | código de origem | — | Número do pedido no sistema de origem (ex.: 100). Permite juntar as linhas do mesmo pedido. |
| num_entrega | int | código de origem | — | Número da entrega dentro da linha de pedido: 1 para a primeira, 2 para a que nasce com o que falta. Junto com num_pedido, sk_tipo_produto e sk_grupo_sanguineo, identifica cada linha e evita duplicados na carga. |
| qtd_pedida | int | medida | — | Sacos pedidos pelo hospital. Só na 1.ª entrega; 0 nas seguintes. Aditiva. |
| qtd_a_entregar | int | medida | — | Sacos que faltam entregar quando a linha é criada. Semi-aditiva: nunca se soma entre entregas da mesma linha de pedido. |
| qtd_entregue | int | medida | — | Sacos entregues nesta linha. 0 enquanto "por entregar" ou se "cancelada". Aditiva. |

### dim_data
Uma linha por dia do calendário, mais a linha especial −1, "Ainda não entregue". Partilhada com todos os stars. Usada duas vezes neste star: data do pedido e data de entrega.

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
Uma linha por tipo de produto. Partilhada com os stars produtos e stock diário.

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
Uma linha por local com stock: o stock central do Hemora e os 25 hospitais. Partilhada com o star stock diário.

| Coluna | Tipo | Chave | Descrição |
|---|---|---|---|
| sk_local | int | PK | Identifica cada local. |
| nome | varchar | | Nome do local (ex.: Stock central Hemora, Hospital de Braga). SCD tipo 1. |
| tipo_local | varchar | | "stock central" ou "hospital". Permite separar o stock do Hemora do stock dos hospitais. SCD tipo 1. |
| localidade | varchar | | Localidade onde fica o local. Nível mais alto da hierarquia local → localidade. SCD tipo 1. |

### dim_estado_entrega
Uma linha por estado possível de uma entrega.

| Coluna | Tipo | Chave | Descrição |
|---|---|---|---|
| sk_estado_entrega | int | PK | Identifica cada estado. |
| estado | varchar | | "por entregar", "entregue" ou "cancelada". Permite separar os sacos já entregues dos que faltam ou foram cancelados. SCD tipo 1. |
