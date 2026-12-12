# Star 2: Produtos

## 1. Processo
Processamento laboratorial. Origem: Sistema de Informação Laboratorial.

## 2. Granularidade
Uma linha = um saco (de sangue total, glóbulos vermelhos, plasma ou plaquetas) produzido no laboratório, com o resultado da análise: aprovado ou rejeitado.

Alternativas consideradas:
- Uma linha por dádiva: rejeitada, porque uma dádiva dá vários sacos, e uma só linha não permite contar a produção nem o desperdício por tipo de produto (questão 1).
- Uma linha por tipo de produto, grupo e dia (totais): rejeitada, porque juntava os sacos num só número e não permitia saber o motivo de cada rejeição nem de que dádiva veio cada saco.
- Escolhida, uma linha por saco: é o nível mais detalhado. Consequência: cerca de 65 000 linhas por ano.

## 3. Dimensões
- dim_data: dia em que o saco foi produzido. A mesma do star atendimento.
- dim_data (data de validade): último dia em que o saco pode ser usado. A mesma dim_data, usada uma segunda vez com outro papel.
- dim_tipo_produto: sangue total, glóbulos vermelhos, plasma ou plaquetas.
- dim_grupo_sanguineo: grupo do saco, herdado do dador.
- dim_analise_resultado (dimensão que agrupa atributos da análise): resultado da análise (aprovado ou rejeitado) e motivo de rejeição.
- cod_saco e cod_dadiva (códigos de origem, guardados na tabela de factos).

Hierarquias:
- dim_data: dia → mês → ano.
- dim_tipo_produto: tipo de produto → categoria (sangue total ou componente).

Conformidade:
- dim_data e dim_grupo_sanguineo são partilhadas com os outros stars.
- dim_tipo_produto é partilhada com os stars stock diário e pedidos.
- dim_analise_resultado é só deste star.

## 4. Factos (fact_produto)
Tipo: transacional, uma linha por saco, que não muda depois de registada.

| Facto | Unidade | Origem | Regra de cálculo |
|---|---|---|---|
| qtd_sacos | sacos | registo do saco no laboratório | sempre 1 |
| saco_rejeitado | sacos | resultado da análise | 1 se rejeitado, 0 se aprovado |

## 5. Classificação SCD
| Dimensão | Coluna | Tipo |
|---|---|---|
| dim_data | todas | tipo 0 |
| dim_grupo_sanguineo | grupo | tipo 0 |
| dim_tipo_produto | tipo_produto, categoria | tipo 1 |
| dim_analise_resultado | resultado, motivo_rejeicao | tipo 1 |

## 6. Aditividade
| Medida | Unidade e significado | Tipo | Aditiva em | Regra de cálculo |
|---|---|---|---|---|
| qtd_sacos | sacos: sacos produzidos | aditiva | todas as dimensões | SUM |
| saco_rejeitado | sacos: sacos rejeitados na análise | aditiva | todas as dimensões | SUM |
| taxa_rejeicao (derivada) | %: sacos rejeitados por saco produzido | não aditiva | nenhuma | SUM(saco_rejeitado) ÷ SUM(qtd_sacos) |

Componentes aditivas da taxa_rejeicao: saco_rejeitado (numerador) e qtd_sacos (denominador).
Regra: soma-se primeiro cada componente ao nível pedido (ex.: mês) e só depois se divide. Nunca se somam nem se fazem médias de percentagens.

Medidas semi-aditivas: nenhuma neste star.

## 7. Dicionário de dados

### fact_produto
Uma linha por saco produzido no laboratório, com o resultado da análise.

| Coluna | Tipo | Chave | Relação | Descrição |
|---|---|---|---|---|
| sk_data | int | FK | dim_data.sk_data | Dia em que o saco foi produzido, no formato AAAAMMDD (ex.: 20250314). Permite analisar por dia, mês ou ano. |
| sk_data_validade | int | FK | dim_data.sk_data | Último dia em que o saco pode ser usado, no formato AAAAMMDD (ex.: 20250319). Permite saber quantos sacos de cada produto expiram em cada dia. |
| sk_tipo_produto | int | FK | dim_tipo_produto.sk_tipo_produto | Tipo de produto do saco. Dimensão partilhada com os stars stock diário e pedidos, o que permite cruzar produção com stock e pedidos por produto. |
| sk_grupo_sanguineo | int | FK | dim_grupo_sanguineo.sk_grupo_sanguineo | Grupo sanguíneo do saco, herdado do dador. Dimensão partilhada com os outros stars. |
| sk_analise_resultado | int | FK | dim_analise_resultado.sk_analise_resultado | Combinação de resultado da análise e motivo de rejeição. Permite separar aprovados de rejeitados e ver porquê. |
| cod_saco | varchar | código de origem | — | Código do saco no sistema de origem (ex.: S-001-PQ). Serve para encontrar um saco concreto e evitar duplicados na carga. |
| cod_dadiva | varchar | código de origem | — | Código da dádiva de onde veio o saco (ex.: DD-001). Permite juntar os vários sacos da mesma dádiva. |
| qtd_sacos | int | medida | — | Vale sempre 1. Somada, dá o número de sacos produzidos. Aditiva. |
| saco_rejeitado | int | medida | — | 1 se o saco foi rejeitado na análise, 0 se foi aprovado. Somada, dá o número de sacos rejeitados. Aditiva. |

### dim_data
Uma linha por dia do calendário, mais a linha especial −1, "Ainda não entregue", usada pelo star pedidos. Partilhada com todos os stars.

| Coluna | Tipo | Chave | Descrição |
|---|---|---|---|
| sk_data | int | PK | Data no formato AAAAMMDD (ex.: 20250314). Legível e ordenável. |
| data | date | | Data completa (ex.: 2025-03-14). |
| dia | int | | Dia do mês, de 1 a 31 (ex.: 14). |
| dia_semana | varchar | | Nome do dia (segunda a domingo). Permite ver em que dias se produzem mais sacos. |
| mes | varchar | | Nome do mês (janeiro a dezembro). Nível intermédio da hierarquia dia → mês → ano. |
| ano | int | | Ano (ex.: 2025). Nível mais alto da hierarquia. |
| fim_semana | boolean | | Verdadeiro ao sábado e domingo. Permite comparar dias úteis com fins de semana. |

### dim_grupo_sanguineo
Uma linha por grupo sanguíneo. Partilhada com todos os stars.

| Coluna | Tipo | Chave | Descrição |
|---|---|---|---|
| sk_grupo_sanguineo | int | PK | Identifica cada grupo. |
| grupo | varchar | | Grupo e fator Rh: O+, O−, A+, A−, B+, B−, AB+, AB−. Nunca muda (tipo 0). |

### dim_tipo_produto
Uma linha por tipo de produto. Partilhada com os stars stock diário e pedidos.

| Coluna | Tipo | Chave | Descrição |
|---|---|---|---|
| sk_tipo_produto | int | PK | Identifica cada tipo de produto. |
| tipo_produto | varchar | | Sangue total, glóbulos vermelhos, plasma ou plaquetas. Nível mais baixo da hierarquia. SCD tipo 1. |
| categoria | varchar | | "sangue total" ou "componente". Nível mais alto da hierarquia; permite comparar sacos inteiros com sacos separados. SCD tipo 1. |

### dim_analise_resultado
Uma linha por cada combinação possível de resultado da análise e motivo de rejeição.

| Coluna | Tipo | Chave | Descrição |
|---|---|---|---|
| sk_analise_resultado | int | PK | Identifica cada combinação. |
| resultado | varchar | | Resultado da análise: "aprovado" ou "rejeitado". SCD tipo 1. |
| motivo_rejeicao | varchar | | Razão pela qual o saco foi rejeitado. Vazio quando o resultado é "aprovado". SCD tipo 1. |
