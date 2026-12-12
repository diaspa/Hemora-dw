# Exemplos de dados

Exemplos para guiar a criação dos dados. A história é sempre a mesma, **março de 2025, grupo O−**, para os números baterem certo do star 1 ao star 5. Os nomes de locais são inventados.

## Dimensões partilhadas

### dim_data
Só os dias usados nos exemplos, mais a linha especial. A dim_data tem todos os dias do calendário.

| sk_data | data | dia | dia_semana | mes | ano | fim_semana |
|---|---|---|---|---|---|---|
| 20250301 | 2025-03-01 | 1 | sábado | março | 2025 | 1 |
| 20250314 | 2025-03-14 | 14 | sexta | março | 2025 | 0 |
| 20250316 | 2025-03-16 | 16 | domingo | março | 2025 | 1 |
| 20250319 | 2025-03-19 | 19 | quarta | março | 2025 | 0 |
| −1 | 9999-12-31 | 0 | Ainda não entregue | Ainda não entregue | 9999 | 0 |

### dim_grupo_sanguineo

| sk_grupo_sanguineo | grupo |
|---|---|
| 1 | O+ |
| 2 | O− |
| 3 | A+ |
| 4 | A− |
| 5 | B+ |
| 6 | B− |
| 7 | AB+ |
| 8 | AB− |

### dim_tipo_produto

| sk_tipo_produto | tipo_produto | categoria |
|---|---|---|
| 1 | sangue total | sangue total |
| 2 | glóbulos vermelhos | componente |
| 3 | plasma | componente |
| 4 | plaquetas | componente |

### dim_local
3 das 26 linhas.

| sk_local | nome | tipo_local | localidade |
|---|---|---|---|
| 1 | Stock central Hemora | stock central | Braga |
| 2 | Hospital de Braga | hospital | Braga |
| 3 | Hospital de Guimarães | hospital | Guimarães |

## Star 1: Atendimentos
A 14 de março de 2025 vêm 3 dadores O−; 2 dão sangue e 1 não está apto. O dador D001 mudou-se de Lisboa para o Porto em janeiro (SCD2).

### dim_dador

| sk_dador | cod_dador | data_nascimento | localidade | data_inicio | data_fim |
|---|---|---|---|---|---|
| 0 | DESCONHECIDO | | Desconhecido | 1900-01-01 | |
| 1 | D001 | 1990-05-20 | Lisboa | 2020-01-01 | 2025-01-09 |
| 2 | D001 | 1990-05-20 | Porto | 2025-01-10 | |
| 3 | D002 | 1985-11-02 | Braga | 2019-03-01 | |
| 4 | D003 | 2000-02-15 | Guimarães | 2023-06-01 | |

### dim_ponto_recolha

| sk_ponto_recolha | nome | tipo | localidade |
|---|---|---|---|
| 1 | Posto Porto Centro | fixo | Porto |
| 2 | Sessão Feira de Guimarães | móvel | Guimarães |

### dim_triagem

| sk_triagem | resultado | motivo_nao_apto | tipo |
|---|---|---|---|
| 1 | apto | | agendado |
| 2 | apto | | espontâneo |
| 3 | não apto | hemoglobina baixa | agendado |
| 4 | não apto | hemoglobina baixa | espontâneo |

### fact_atendimento

| sk_data | sk_dador | sk_grupo_sanguineo | sk_ponto_recolha | sk_triagem | num_atendimento | qtd_atendimentos | dadiva_efetuada |
|---|---|---|---|---|---|---|---|
| 20250314 | 2 | 2 (O−) | 1 | 1 | AT-00121 | 1 | 1 |
| 20250314 | 3 | 2 (O−) | 1 | 2 | AT-00122 | 1 | 1 |
| 20250314 | 4 | 2 (O−) | 2 | 3 | AT-00123 | 1 | 0 |

Como se lê: o D001 liga à versão 2 (Porto), porque em março essa é a válida. Total: 3 atendimentos, 2 dádivas. Estas 2 dádivas (DD-001 e DD-002) dão os sacos do star 2.

## Star 2: Produtos
As 2 dádivas O− de 14 de março são separadas no laboratório no mesmo dia, cada uma em glóbulos vermelhos, plasma e plaquetas. As plaquetas da DD-002 são rejeitadas.

### dim_analise_resultado

| sk_analise_resultado | resultado | motivo_rejeicao |
|---|---|---|
| 1 | aprovado | |
| 2 | rejeitado | contaminação bacteriana |
| 3 | rejeitado | volume insuficiente |

### fact_produto

| sk_data | sk_data_validade | sk_tipo_produto | sk_grupo_sanguineo | sk_analise_resultado | cod_saco | cod_dadiva | qtd_sacos | saco_rejeitado |
|---|---|---|---|---|---|---|---|---|
| 20250314 | 20250425 | 2 (glóbulos vermelhos) | 2 (O−) | 1 | S-001-GV | DD-001 | 1 | 0 |
| 20250314 | 20260314 | 3 (plasma) | 2 (O−) | 1 | S-001-PL | DD-001 | 1 | 0 |
| 20250314 | 20250319 | 4 (plaquetas) | 2 (O−) | 1 | S-001-PQ | DD-001 | 1 | 0 |
| 20250314 | 20250425 | 2 (glóbulos vermelhos) | 2 (O−) | 1 | S-002-GV | DD-002 | 1 | 0 |
| 20250314 | 20260314 | 3 (plasma) | 2 (O−) | 1 | S-002-PL | DD-002 | 1 | 0 |
| 20250314 | 20250319 | 4 (plaquetas) | 2 (O−) | 2 | S-002-PQ | DD-002 | 1 | 1 |

Como se lê: 2 dádivas deram 6 sacos; 1 foi rejeitado. Plaquetas O− em março: 2 produzidos, 1 aprovado, 1 rejeitado.

Nota: as validades (5 dias para plaquetas, cerca de 6 semanas para glóbulos vermelhos, 1 ano para plasma congelado) são aproximações, só para o exemplo.

## Star 3: Stock diário
O saco aprovado S-001-PQ entra no stock central a 14 de março. A 16 de março é enviado para o Hospital de Braga. Nesse dia, o Hospital de Guimarães tem 2 plaquetas O− de outro lote.

### fact_stock_diario

| sk_data | sk_data_validade | sk_tipo_produto | sk_grupo_sanguineo | sk_local | qtd_sacos_stock | sacos_expedidos | sacos_expirados |
|---|---|---|---|---|---|---|---|
| 20250314 | 20250319 | 4 (plaquetas) | 2 (O−) | 1 (Stock central) | 1 | 0 | 0 |
| 20250316 | 20250319 | 4 (plaquetas) | 2 (O−) | 1 (Stock central) | 0 | 1 | 0 |
| 20250316 | 20250318 | 4 (plaquetas) | 2 (O−) | 3 (H. Guimarães) | 2 | 0 | 0 |

Como se lê:
- 14 de março: há 1 saco na prateleira do stock central.
- 16 de março: a prateleira ficou vazia (0) e foi expedido 1 saco. A linha existe na mesma, porque a fotografia tira-se todos os dias.
- Stock da rede a 16 de março: 0 + 2 = 2 sacos (soma-se entre locais no mesmo dia). O stock de 14 (1) e de 16 (2) não se soma: é a regra semi-aditiva.

## Star 4: Pedidos
- A 14 de março, o Hospital de Braga pede 3 plaquetas O− (pedido 100). A 16 de março recebe 1 (o S-001-PQ do star 3). Os outros 2 ficam por entregar.
- A 19 de março, o Hospital de Guimarães pede 1 plaqueta O− (pedido 101), mas o pedido é cancelado.

### dim_estado_entrega

| sk_estado_entrega | estado |
|---|---|
| 1 | por entregar |
| 2 | entregue |
| 3 | cancelada |

### fact_pedido

| sk_data_pedido | sk_data_entrega | sk_tipo_produto | sk_grupo_sanguineo | sk_local | sk_estado_entrega | num_pedido | num_entrega | qtd_pedida | qtd_a_entregar | qtd_entregue |
|---|---|---|---|---|---|---|---|---|---|---|
| 20250314 | 20250316 | 4 (plaquetas) | 2 (O−) | 2 (H. Braga) | 2 (entregue) | 100 | 1 | 3 | 3 | 1 |
| 20250314 | −1 | 4 (plaquetas) | 2 (O−) | 2 (H. Braga) | 1 (por entregar) | 100 | 2 | 0 | 2 | 0 |
| 20250319 | −1 | 4 (plaquetas) | 2 (O−) | 3 (H. Guimarães) | 3 (cancelada) | 101 | 1 | 1 | 1 | 0 |

Como se lê:
- Pedido 100: a 1.ª linha guarda os 3 pedidos e a entrega de 1. Como a entrega foi parcial, nasce a 2.ª linha com os 2 que faltam, qtd_pedida = 0 (para não contar os 3 duas vezes) e data de entrega −1, "Ainda não entregue".
- Pedido 101: cancelado, nunca entregue, por isso a data de entrega fica −1.
- Plaquetas O− em março: 4 pedidos (3 + 0 + 1), 1 entregue. Taxa de satisfação (questão 5): 1 ÷ 4 = 0,25.

## Star 5: Cobertura mensal
Junta os totais de março dos stars 2 e 4, para o grupo O−.

### fact_cobertura_mensal

| sk_data | sk_tipo_produto | sk_grupo_sanguineo | sacos_aprovados | sacos_rejeitados | qtd_pedida |
|---|---|---|---|---|---|
| 20250301 | 2 (glóbulos vermelhos) | 2 (O−) | 2 | 0 | 0 |
| 20250301 | 3 (plasma) | 2 (O−) | 2 | 0 | 0 |
| 20250301 | 4 (plaquetas) | 2 (O−) | 1 | 1 | 4 |

De onde vem cada número:
- Plaquetas: star 2 tem 2 sacos (S-001-PQ aprovado, S-002-PQ rejeitado) → 1 aprovado, 1 rejeitado. Star 4 tem 3 + 0 + 1 = 4 pedidos.
- Glóbulos vermelhos e plasma: 2 aprovados cada no star 2, mas nenhum pedido no star 4. A linha existe na mesma, com qtd_pedida = 0 (pressuposto da secção 2, feito pelo FULL OUTER JOIN da carga).
- Todos os dias de março (14, 16, 19) ficam no 20250301.

### Resultado da questão 7

| mês | produto | grupo | aprovados | rejeitados | pedidos | rácio |
|---|---|---|---|---|---|---|
| março 2025 | plaquetas | O− | 1 | 1 | 4 | 0,25 |
| março 2025 | glóbulos vermelhos | O− | 2 | 0 | 0 | (vazio) |
| março 2025 | plasma | O− | 2 | 0 | 0 | (vazio) |

Lê-se: em março, as plaquetas O− só cobriram 25% dos pedidos, e metade da produção foi rejeitada.
