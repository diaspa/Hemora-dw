# Gerador de dados: pressupostos, distribuições e efeitos deliberados

Os dados do Hemora são simulados. Este documento responde à secção 2.2 do enunciado: que pressupostos o gerador usa, que distribuições segue e que padrões foram metidos de propósito nos dados.

## Como correr

Na pasta do repositório:

```
pip install -r gerador/requirements.txt
python gerador/gerar_historico.py
python gerador/verificar.py
```

O `gerar_historico.py` escreve um CSV por tabela em `dados/fontes/<sistema>/` (cerca de 83 MB, 13 segundos). O `verificar.py` confere a integridade entre sistemas e imprime os padrões de negócio. A semente é fixa (`SEMENTE = 2026` em `gerador/parametros.py`): duas execuções produzem ficheiros iguais byte a byte.

Todos os números abaixo estão em `gerador/parametros.py`. Mudar um valor lá muda os dados.

## Os quatro sistemas de origem

Cada sistema é uma base de dados operacional normalizada. Não há chaves estrangeiras entre sistemas, porque na realidade são programas diferentes: ligam-se só por códigos de negócio (`num_dadiva`, `cod_unidade`, `cod_hospital`, `num_pedido`, `id_linha`). As tabelas estão em `fontes/<sistema>/01_schema.sql`.

| Sistema | Motor | Base | Tabelas |
|---|---|---|---|
| Gestão de Dadores e Dádivas | PostgreSQL | sgdd | concelhos, postos_colheita, dadores, sessoes_colheita, atendimentos, triagens, suspensoes, dadivas |
| Informação Laboratorial | PostgreSQL | sil | componentes, rececoes, analises, unidades, pool_plaquetas |
| Gestão de Inventário | PostgreSQL | sgi | centros, unidades, movimentos, expedicoes, expedicao_unidades |
| Gestão de Pedidos Hospitalares | MySQL | sgph | localidades, hospitais, pedidos, linhas_pedido |

O fluxo entre sistemas segue a realidade:

1. O dador chega a uma sessão, faz triagem e doa (ou é suspenso). Fica registado no SGDD.
2. O saco segue para o laboratório (SIL), que o recebe, analisa e separa em componentes: glóbulos vermelhos, plasma e, juntando 4 dádivas, plaquetas.
3. As unidades liberadas entram no inventário (SGI).
4. Os hospitais fazem pedidos no SGPH. O inventário expede unidades e regista que unidade satisfaz que linha de pedido.

O stock de um dia não está guardado em nenhuma tabela. Calcula-se a partir dos movimentos, porque o enunciado não aceita fontes com indicadores já calculados.

## Convenções diferentes entre sistemas (trabalho para a silver)

| O quê | SGDD | SIL | SGI | SGPH |
|---|---|---|---|---|
| Grupo sanguíneo | `grupo_abo` + `fator_rh` ('A', '+') | 'A POS', 'O NEG' | 'A+', 'O-' | 'A+', 'O-' |
| Componente | não tem | 'GV', 'PLAS', 'PLQ' | 'GV', 'PLAS', 'PLQ' | 'CE', 'PFC', 'CP' |
| Local | `cod_concelho` com tabela de concelhos | não tem | nome do concelho no centro | concelho em maiúsculas sem acentos ('ILHAVO') |
| Verdadeiro/falso | true/false | true/false | não tem | 0/1 |
| Nulos no CSV | vazio | vazio | vazio | `\N` |
| Urgência | não tem | não tem | não tem | 1, 2, 3 |

## Período e momento da fotografia

- O histórico vai de 2024-11-01 a 2026-11-30. Novembro e dezembro de 2024 são o arranque: o inventário começa vazio e a procura sobe de 50% para 100% em 30 dias, para o stock estabilizar. As análises devem usar 2025-01-01 em diante. Os primeiros pedidos de novembro de 2024 aparecem como não satisfeitos por causa deste arranque.
- Os dados são uma fotografia tirada a 2026-12-01 às 00:00, e nada tem data posterior. Por isso há casos "a meio caminho", como num sistema real: dádivas cujos resultados ainda não saíram (unidades em QUARENTENA) e pedidos de rotina feitos a 30 de novembro que só serão expedidos a 1 de dezembro (estado PENDENTE).
- O dia 2026-12-01 fica livre para a demonstração de CDC.

## Pressupostos e distribuições

Os números de partida vêm do estudo de negócio (população servida de 1,2 milhões, 30 000 dadores registados, 33 000 atendimentos por ano).

Dadores

- 21 000 dadores já existiam antes do período (registados entre 2008 e 2024). Os novos registam-se no próprio dia do primeiro atendimento: 14% dos atendimentos são de pessoas novas.
- Sexo 50/50. Idade no registo entre 18 e 65, com mais jovens (distribuição beta).
- Grupos: A+ 40%, O+ 36%, B+ 6,9%, A- 6,5%, O- 6%, AB+ 2,9%, B- 1,2%, AB- 0,5%.
- A propensão para doar segue uma distribuição gama. 25% dos dadores antigos estão "adormecidos" e quase nunca aparecem, o que explica que só cerca de 60% dos registados estejam ativos.
- Intervalo mínimo entre dádivas: 90 dias para homens e 120 para mulheres. 85% das pessoas doam na sua região.

Colheita

- 4 postos fixos (dias úteis, sem feriados, média de 14 atendimentos por dia) e 12 sessões móveis por semana (média de 32, mais ao fim de semana). 1% das sessões é cancelado.
- Sazonalidade das dádivas: julho -15%, agosto -25%, 1 a 15 de setembro -10%, quinzena do Natal (15 de dezembro a 6 de janeiro) -25%. A procura não baixa nestas alturas.
- Triagem: 9% de suspensões nos homens e 15% nas mulheres, 1,4 vezes mais em quem vem pela primeira vez. Os motivos dependem do sexo (a hemoglobina baixa pesa mais nas mulheres) e cada motivo tem a sua duração (de 30 dias a 1 ano; a doença crónica é definitiva). Os valores da triagem batem certo com o motivo: uma suspensão por hemoglobina tem hemoglobina abaixo do limite.
- 3% das dádivas ficam incompletas (volume abaixo de 405 ml) e não são processadas.

Laboratório

- 5 testes por dádiva: tipagem ABO/Rh, VIH, VHB, VHC e sífilis. A taxa de positivos vai de 0,01% (VIH) a 0,15% (sífilis), 5 vezes mais em quem doa pela primeira vez.
- Uma dádiva positiva faz rejeitar todas as suas unidades e o pool de plaquetas em que entrou. Três dias depois, o SGDD regista uma suspensão definitiva desse dador (sem atendimento associado).
- Em 0,05% das dádivas o laboratório tipa um grupo diferente do declarado no SGDD. As unidades seguem o grupo do laboratório.
- Validades: glóbulos vermelhos 42 dias, plasma 365 dias, plaquetas 5 dias, sempre contadas a partir da colheita. Falhas de produção: 0,6% nos glóbulos vermelhos, 0,4% no plasma e 1% nas plaquetas.
- As dádivas das sessões móveis só chegam ao laboratório na manhã seguinte.

Inventário e pedidos

- 2 centros de armazenamento: Coimbra (abastece as regiões de Coimbra e Aveiro) e Leiria.
- 25 hospitais: 3 centrais (6 pedidos por semana), 8 distritais (3,5) e 14 privados (2). Pedem mais nos dias úteis. Os privados não pedem plaquetas.
- A procura de cada grupo é calibrada pela oferta: procura = unidades liberadas desse grupo × um fator (ver a secção seguinte).
- Urgência: 80% rotina, 15% urgente e 5% emergente (8% emergente de julho a setembro). Um pedido emergente é sempre de 1 a 3 unidades de glóbulos vermelhos O-.
- Expedição: o que expira primeiro sai primeiro. Se faltar o grupo pedido, usa-se um grupo compatível. O O- só substitui outros grupos em pedidos urgentes ou emergentes. 2% dos pedidos de rotina são cancelados.
- 0,2% das unidades são descartadas por dano ou falha de temperatura. O plasma com mais de 60 dias vai para a indústria no primeiro dia útil de cada mês.

## Efeitos deliberados (o problema de negócio está dentro dos dados)

| Efeito | Como foi provocado | Resultado nos dados (2025-01 a 2026-11) |
|---|---|---|
| Rutura de O- no verão | Procura de O- = 1,03 × oferta, mais pedidos emergentes no verão e menos dádivas de julho a setembro | Satisfação de O- de 93% no total, a cair para 67 a 73% em agosto e setembro |
| Desperdício de AB+ | Procura de AB+ = 0,82 × oferta e o AB+ só serve doentes AB+ | 17% dos glóbulos vermelhos AB+ expiram (1,4% no total) |
| Desperdício de plaquetas | Produção constante, procura só nos dias úteis e validade de 5 dias | 19% das plaquetas expiram, sobretudo de segunda a quarta |
| Excedente de plasma | Procura de plasma = 0,45 × oferta | O excedente vai para a indústria e quase nada expira |

## Defeitos de qualidade metidos de propósito

- Nomes de dadores em maiúsculas (2%) ou com espaços duplos (2%).
- Telefones em três formatos: '912345678', '+351 912 345 678' e '912 345 678'.
- Emails em falta (25%) ou em maiúsculas (3%). NIF em falta (8%).
- Peso em falta em 1% das triagens.
- Grupos e componentes escritos de forma diferente em cada sistema (tabela acima).

## Limitações conhecidas

- O SGDD só guarda o concelho atual de cada dador. As mudanças de concelho só ficam visíveis a partir do CDC, e é a demonstração que as provoca.
- Os NIF e os telefones têm o formato certo mas não são válidos (os NIF não têm dígito de controlo).
- Não há transferências entre centros nem devoluções dos hospitais.
- As plaquetas vêm todas de pools de 4 dádivas. Não há aférese.
- Os concelhos são reais (dados públicos). Postos, hospitais, pessoas e moradas são inventados.
