# Guia de starSchema

| Ficheiro | O que faz | Enunciado |
|---|---|---|
| docs/star-schemas.pdf | Tabela resumo dos 5 star schemas: processo, tipo, granularidade, KPIs e explicação simples | 3, 9.2 (slides e anexos) |
| docs/star1-atendimentos.md | Documentação do star 1: 4 passos de Kimball, classificação SCD, regras SCD2, aditividade e dicionário de dados | 3.1, 3.2, 3.4, 8.1 |
| docs/star1-diagrama.png | Diagrama dimensional do star 1 | 8.1, 9.2 (slides e anexos) |
| sql/star1-gold-ddl.sql | Cria as tabelas Gold do star 1 e a linha "Desconhecido" da dim_dador | 3 (base da Gold), 4, 9.1 |
| sql/star1-demo-scd2.sql | Cenário e consultas que provam que os atendimentos ligam à versão certa do dador | 3.4, 4.1 (efeito na SCD2), 9.2 (anexo CDC/SCD2) |
| sql/star1-consultas.sql | Consultas às questões analíticas 8, 9 e 10 | 7 (Analytics), 9.1 |
| docs/star2-produtos.md | Documentação do star 2: 4 passos de Kimball, classificação SCD, aditividade e dicionário de dados | 3.1, 3.2, 8.1 |
| docs/star2-diagrama.png | Diagrama dimensional do star 2 | 8.1, 9.2 (slides e anexos) |
| sql/star2-gold-ddl.sql | Cria as tabelas Gold do star 2 | 3 (base da Gold), 4, 9.1 |
| docs/star3-stock-diario.md | Documentação do star 3: 4 passos de Kimball, classificação SCD, aditividade (com medida semi-aditiva) e dicionário de dados | 3.1, 3.2, 8.1 |
| docs/star3-diagrama.png | Diagrama dimensional do star 3 | 8.1, 9.2 (slides e anexos) |
| sql/star3-gold-ddl.sql | Cria as tabelas Gold do star 3 | 3 (base da Gold), 4, 9.1 |
| sql/star2-3-consultas.sql | Consultas às questões analíticas 1, 2, 3 e 4, incluindo drill-across entre os stars 2 e 3 | 7 (Analytics), 9.1 |
| docs/star4-pedidos.md | Documentação do star 4: 4 passos de Kimball, classificação SCD, aditividade (com medida semi-aditiva e KPIs derivados) e dicionário de dados | 3.1, 3.2, 8.1 |
| docs/star4-diagrama.png | Diagrama dimensional do star 4 | 8.1, 9.2 (slides e anexos) |
| sql/star4-gold-ddl.sql | Cria as tabelas Gold do star 4 e a linha "Ainda não entregue" da dim_data | 3 (base da Gold), 4, 9.1 |
| sql/star4-consultas.sql | Consultas às questões analíticas 5, 6 e 7, incluindo drill-across com os stars produtos e stock diário | 3.3, 7 (Analytics), 9.1 |
| docs/notas-conceitos.md | As tuas notas de estudo; não é para entregar | — |
| docs/pendentes.md | Lista de pontos a rever mais tarde; não é para entregar | — |
