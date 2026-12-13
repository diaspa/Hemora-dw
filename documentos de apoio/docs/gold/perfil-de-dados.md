# Perfil de dados do star principal

## gold.fact_dadiva

Linhas: 66780

Chave primária: `num_atendimento` (única: sim)

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `sk_data_chegada` | integer | 0 | 0.0 | 758 | 20241101 | 20261201 |
| `sk_hora_chegada` | integer | 0 | 0.0 | 10 | 8 | 17 |
| `sk_data_triagem` | integer | 0 | 0.0 | 758 | 20241101 | 20261201 |
| `sk_data_colheita` | integer | 0 | 0.0 | 759 | 0 | 20261201 |
| `sk_data_saida` | integer | 0 | 0.0 | 758 | 20241101 | 20261201 |
| `sk_data_rececao` | integer | 0 | 0.0 | 760 | 0 | 20261201 |
| `sk_dador` | integer | 0 | 0.0 | 24675 | 1 | 30417 |
| `sk_ponto_recolha` | integer | 0 | 0.0 | 24 | 1 | 24 |
| `sk_grupo_sanguineo` | integer | 0 | 0.0 | 8 | 1 | 8 |
| `sk_resultado_triagem` | integer | 0 | 0.0 | 8 | 1 | 8 |
| `sk_estado_dadiva` | integer | 0 | 0.0 | 3 | 0 | 2 |
| `sk_conformidade` | integer | 0 | 0.0 | 3 | 0 | 2 |
| `sk_resultado_atendimento` | integer | 0 | 0.0 | 3 | 1 | 3 |
| `num_atendimento` | bigint | 0 | 0.0 | 66780 | 1 | 66780 |
| `num_sessao` | integer | 0 | 0.0 | 3355 | 1 | 3401 |
| `num_dadiva` | character varying | 8560 | 12.8 | 58220 |  |  |
| `qtd_atendimentos` | integer | 0 | 0.0 | 1 | 1 | 1 |
| `passou_triagem` | integer | 0 | 0.0 | 2 | 0 | 1 |
| `deu_sangue` | integer | 0 | 0.0 | 2 | 0 | 1 |
| `dadiva_completa` | integer | 0 | 0.0 | 2 | 0 | 1 |
| `saco_conforme` | integer | 0 | 0.0 | 2 | 0 | 1 |
| `volume_ml` | smallint | 0 | 0.0 | 287 | 0 | 495 |
| `min_chegada_triagem` | numeric | 0 | 0.0 | 181 | 6.0 | 24.0 |
| `min_triagem_colheita` | numeric | 8560 | 12.8 | 181 | 12.0 | 30.0 |
| `min_colheita_saida` | numeric | 8560 | 12.8 | 151 | 20.0 | 35.0 |
| `min_visita_total` | numeric | 0 | 0.0 | 632 | 11.0 | 86.8 |
| `horas_colheita_rececao` | numeric | 8560 | 12.8 | 147 | 1.3 | 24.6 |

## gold.dim_data

Linhas: 1463

Chave primária: `sk_data` (única: sim)

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `sk_data` | integer | 0 | 0.0 | 1463 | -1 | 20271231 |
| `data` | date | 0 | 0.0 | 1463 | 2024-01-01 | 9999-12-31 |
| `dia` | integer | 0 | 0.0 | 32 | 0 | 31 |
| `dia_semana` | character varying | 0 | 0.0 | 9 |  |  |
| `mes_num` | integer | 0 | 0.0 | 13 | 0 | 12 |
| `mes` | character varying | 0 | 0.0 | 14 |  |  |
| `ano` | integer | 0 | 0.0 | 5 | 2024 | 9999 |
| `fim_semana` | boolean | 0 | 0.0 | 2 |  |  |

## gold.dim_hora

Linhas: 24

Chave primária: `sk_hora` (única: sim)

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `sk_hora` | integer | 0 | 0.0 | 24 | 0 | 23 |
| `hora_label` | character varying | 0 | 0.0 | 24 |  |  |
| `periodo_dia` | character varying | 0 | 0.0 | 4 |  |  |

## gold.dim_dador

Linhas: 30418

Chave primária: `sk_dador` (única: sim)

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `sk_dador` | integer | 0 | 0.0 | 30418 | 0 | 30417 |
| `cod_dador` | character varying | 0 | 0.0 | 30416 |  |  |
| `data_nascimento` | date | 1 | 0.0 | 14142 | 1945-02-02 | 2008-07-15 |
| `sexo` | character | 1 | 0.0 | 2 |  |  |
| `grupo_sanguineo` | character varying | 1 | 0.0 | 8 |  |  |
| `grupo_abo` | character varying | 1 | 0.0 | 4 |  |  |
| `fator_rh` | character | 1 | 0.0 | 2 |  |  |
| `concelho` | character varying | 0 | 0.0 | 16 |  |  |
| `distrito` | character varying | 0 | 0.0 | 4 |  |  |
| `regiao` | character varying | 0 | 0.0 | 4 |  |  |
| `estado_elegibilidade` | character varying | 0 | 0.0 | 4 |  |  |
| `data_inicio` | date | 0 | 0.0 | 6720 | 1900-01-01 | 2026-12-01 |
| `data_fim` | date | 30416 | 100.0 | 1 | 2026-11-30 | 2026-11-30 |
| `is_current` | integer | 0 | 0.0 | 2 | 0 | 1 |

## gold.dim_ponto_recolha

Linhas: 25

Chave primária: `sk_ponto_recolha` (única: sim)

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `sk_ponto_recolha` | integer | 0 | 0.0 | 25 | 0 | 24 |
| `nome` | character varying | 0 | 0.0 | 25 |  |  |
| `tipo` | character varying | 0 | 0.0 | 3 |  |  |
| `concelho` | character varying | 0 | 0.0 | 16 |  |  |
| `distrito` | character varying | 0 | 0.0 | 4 |  |  |
| `regiao` | character varying | 0 | 0.0 | 4 |  |  |
| `data_inicio` | date | 0 | 0.0 | 22 | 1900-01-01 | 2023-12-04 |
| `data_fim` | date | 25 | 100.0 | 0 |  |  |
| `is_current` | integer | 0 | 0.0 | 1 | 1 | 1 |

## gold.dim_grupo_sanguineo

Linhas: 8

Chave primária: `sk_grupo_sanguineo` (única: sim)

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `sk_grupo_sanguineo` | integer | 0 | 0.0 | 8 | 1 | 8 |
| `grupo` | character varying | 0 | 0.0 | 8 |  |  |
| `grupo_abo` | character varying | 0 | 0.0 | 4 |  |  |
| `fator_rh` | character | 0 | 0.0 | 2 |  |  |

## gold.dim_resultado_triagem

Linhas: 9

Chave primária: `sk_resultado_triagem` (única: sim)

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `sk_resultado_triagem` | integer | 0 | 0.0 | 9 | 0 | 8 |
| `apto` | boolean | 0 | 0.0 | 2 |  |  |
| `motivo_inaptidao` | character varying | 0 | 0.0 | 9 |  |  |

## gold.dim_estado_dadiva

Linhas: 3

Chave primária: `sk_estado_dadiva` (única: sim)

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `sk_estado_dadiva` | integer | 0 | 0.0 | 3 | 0 | 2 |
| `completa` | boolean | 0 | 0.0 | 2 |  |  |
| `classificacao` | character varying | 0 | 0.0 | 3 |  |  |

## gold.dim_conformidade

Linhas: 3

Chave primária: `sk_conformidade` (única: sim)

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `sk_conformidade` | integer | 0 | 0.0 | 3 | 0 | 2 |
| `conforme` | boolean | 0 | 0.0 | 2 |  |  |
| `motivo_nao_conformidade` | character varying | 0 | 0.0 | 3 |  |  |

## gold.dim_resultado_atendimento

Linhas: 3

Chave primária: `sk_resultado_atendimento` (única: sim)

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `sk_resultado_atendimento` | integer | 0 | 0.0 | 3 | 1 | 3 |
| `resultado` | character varying | 0 | 0.0 | 3 |  |  |
| `deu_sangue` | boolean | 0 | 0.0 | 2 |  |  |
| `descricao` | character varying | 0 | 0.0 | 3 |  |  |

