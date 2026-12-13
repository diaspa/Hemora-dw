# Perfil de dados das fontes

Calculado sobre a última fotografia de cada tabela na Bronze.

## sgdd_concelhos

Linhas: 15

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `cod_concelho` | character | 0 | 0.0 | 15 |  |  |
| `nome` | character varying | 0 | 0.0 | 15 |  |  |
| `distrito` | character varying | 0 | 0.0 | 3 |  |  |
| `regiao` | character varying | 0 | 0.0 | 3 |  |  |

## sgdd_postos_colheita

Linhas: 24

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `id_posto` | integer | 0 | 0.0 | 24 | 1 | 24 |
| `nome` | character varying | 0 | 0.0 | 24 |  |  |
| `tipo` | character varying | 0 | 0.0 | 2 |  |  |
| `morada` | character varying | 0 | 0.0 | 24 |  |  |
| `cod_concelho` | character | 0 | 0.0 | 15 |  |  |
| `ativo` | boolean | 0 | 0.0 | 1 |  |  |
| `created_at` | timestamp without time zone | 0 | 0.0 | 21 | 2014-03-03 09:00:00 | 2023-12-04 10:00:00 |

## sgdd_dadores

Linhas: 30415

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `id_dador` | integer | 0 | 0.0 | 30415 | 100001 | 130415 |
| `nome` | character varying | 0 | 0.0 | 29471 |  |  |
| `data_nascimento` | date | 0 | 0.0 | 14142 | 1945-02-02 | 2008-07-15 |
| `sexo` | character | 0 | 0.0 | 2 |  |  |
| `grupo_abo` | character varying | 0 | 0.0 | 4 |  |  |
| `fator_rh` | character | 0 | 0.0 | 2 |  |  |
| `nif` | character | 2488 | 8.2 | 27926 |  |  |
| `telefone` | character varying | 0 | 0.0 | 30410 |  |  |
| `email` | character varying | 7631 | 25.1 | 22655 |  |  |
| `morada` | character varying | 0 | 0.0 | 26638 |  |  |
| `cod_concelho` | character | 0 | 0.0 | 15 |  |  |
| `estado_elegibilidade` | character varying | 0 | 0.0 | 3 |  |  |
| `data_registo` | date | 0 | 0.0 | 6718 | 2008-01-01 | 2026-11-30 |
| `created_at` | timestamp without time zone | 0 | 0.0 | 22425 | 2008-01-01 09:08:38 | 2026-11-30 08:00:00 |
| `updated_at` | timestamp without time zone | 0 | 0.0 | 19921 | 2008-01-01 09:08:38 | 2026-12-01 12:12:00 |

## sgdd_sessoes_colheita

Linhas: 3401

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `id_sessao` | integer | 0 | 0.0 | 3401 | 1 | 3401 |
| `id_posto` | integer | 0 | 0.0 | 24 | 1 | 24 |
| `data_sessao` | date | 0 | 0.0 | 758 | 2024-11-01 | 2026-12-01 |
| `hora_inicio` | time without time zone | 0 | 0.0 | 3 |  |  |
| `hora_fim` | time without time zone | 0 | 0.0 | 3 |  |  |
| `estado` | character varying | 0 | 0.0 | 2 |  |  |

## sgdd_atendimentos

Linhas: 66780

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `id_atendimento` | bigint | 0 | 0.0 | 66780 | 1 | 66780 |
| `id_sessao` | integer | 0 | 0.0 | 3355 | 1 | 3401 |
| `id_dador` | integer | 0 | 0.0 | 24673 | 100001 | 130415 |
| `data_hora_chegada` | timestamp without time zone | 0 | 0.0 | 66651 | 2024-11-01 09:03:26 | 2026-12-01 13:40:00 |
| `resultado` | character varying | 0 | 0.0 | 3 |  |  |
| `created_at` | timestamp without time zone | 0 | 0.0 | 66651 | 2024-11-01 09:03:26 | 2026-12-01 13:40:00 |
| `updated_at` | timestamp without time zone | 0 | 0.0 | 66649 | 2024-11-01 09:37:35 | 2026-12-01 14:10:42 |

## sgdd_triagens

Linhas: 66780

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `id_triagem` | bigint | 0 | 0.0 | 66780 | 1 | 66780 |
| `id_atendimento` | bigint | 0 | 0.0 | 66780 | 1 | 66780 |
| `data_hora_triagem` | timestamp without time zone | 0 | 0.0 | 66661 | 2024-11-01 09:21:08 | 2026-12-01 13:49:00 |
| `cod_medico` | character varying | 0 | 0.0 | 12 |  |  |
| `peso_kg` | numeric | 664 | 1.0 | 637 | 51.0 | 126.9 |
| `hemoglobina_g_dl` | numeric | 0 | 0.0 | 81 | 10.5 | 18.5 |
| `tensao_sistolica` | smallint | 0 | 0.0 | 97 | 85 | 199 |
| `tensao_diastolica` | smallint | 0 | 0.0 | 40 | 60 | 99 |
| `apto` | boolean | 0 | 0.0 | 2 |  |  |
| `motivo_inaptidao` | character varying | 58220 | 87.2 | 7 |  |  |

## sgdd_suspensoes

Linhas: 8842

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `id_suspensao` | integer | 0 | 0.0 | 8842 | 1 | 8842 |
| `id_dador` | integer | 0 | 0.0 | 7559 | 100005 | 130408 |
| `id_atendimento` | bigint | 282 | 3.2 | 8560 | 1 | 66780 |
| `tipo` | character varying | 0 | 0.0 | 2 |  |  |
| `motivo` | character varying | 0 | 0.0 | 8 |  |  |
| `data_inicio` | date | 0 | 0.0 | 758 | 2024-11-01 | 2026-12-01 |
| `data_fim` | date | 610 | 6.9 | 979 | 2024-12-01 | 2027-11-21 |
| `created_at` | timestamp without time zone | 0 | 0.0 | 8841 | 2024-11-01 09:22:35 | 2026-12-01 12:12:00 |

## sgdd_dadivas

Linhas: 58220

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `id_dadiva` | bigint | 0 | 0.0 | 58220 | 1 | 58220 |
| `num_dadiva` | character varying | 0 | 0.0 | 58220 |  |  |
| `id_atendimento` | bigint | 0 | 0.0 | 58220 | 2 | 66779 |
| `data_hora_inicio` | timestamp without time zone | 0 | 0.0 | 58125 | 2024-11-01 09:37:07 | 2026-12-01 14:01:00 |
| `duracao_min` | numeric | 0 | 0.0 | 151 | 5.0 | 20.0 |
| `volume_ml` | smallint | 0 | 0.0 | 286 | 180 | 495 |
| `completa` | boolean | 0 | 0.0 | 2 |  |  |
| `created_at` | timestamp without time zone | 0 | 0.0 | 58118 | 2024-11-01 09:57:43 | 2026-12-01 14:10:42 |

## sil_componentes

Linhas: 3

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `cod_componente` | character varying | 0 | 0.0 | 3 |  |  |
| `descricao` | character varying | 0 | 0.0 | 3 |  |  |
| `validade_dias` | smallint | 0 | 0.0 | 3 | 5 | 365 |
| `temperatura_conservacao` | character varying | 0 | 0.0 | 3 |  |  |

## sil_rececoes

Linhas: 58220

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `id_rececao` | bigint | 0 | 0.0 | 58220 | 1 | 58220 |
| `num_dadiva` | character varying | 0 | 0.0 | 58220 |  |  |
| `data_hora_rececao` | timestamp without time zone | 0 | 0.0 | 58050 | 2024-11-02 08:00:25 | 2026-12-01 16:10:42 |
| `volume_ml` | smallint | 0 | 0.0 | 286 | 180 | 495 |
| `conforme` | boolean | 0 | 0.0 | 2 |  |  |
| `observacoes` | character varying | 56425 | 96.9 | 1 |  |  |

## sil_analises

Linhas: 281850

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `id_analise` | bigint | 0 | 0.0 | 281850 | 1 | 281850 |
| `num_dadiva` | character varying | 0 | 0.0 | 56370 |  |  |
| `tipo_teste` | character varying | 0 | 0.0 | 5 |  |  |
| `resultado` | character varying | 0 | 0.0 | 10 |  |  |
| `data_hora_resultado` | timestamp without time zone | 0 | 0.0 | 280639 | 2024-11-03 03:27:42 | 2026-12-01 11:56:00 |
| `cod_tecnico` | character varying | 0 | 0.0 | 8 |  |  |

## sil_unidades

Linhas: 125019

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `id_unidade` | bigint | 0 | 0.0 | 125019 | 1 | 125019 |
| `cod_unidade` | character varying | 0 | 0.0 | 125019 |  |  |
| `cod_componente` | character varying | 0 | 0.0 | 3 |  |  |
| `num_dadiva` | character varying | 12169 | 9.7 | 56425 |  |  |
| `grupo_sanguineo` | character varying | 0 | 0.0 | 8 |  |  |
| `volume_ml` | smallint | 0 | 0.0 | 196 | 169 | 375 |
| `data_colheita` | date | 0 | 0.0 | 758 | 2024-11-01 | 2026-12-01 |
| `data_producao` | timestamp without time zone | 0 | 0.0 | 68475 | 2024-11-02 10:20:35 | 2026-12-01 19:10:42 |
| `data_validade` | date | 0 | 0.0 | 1120 | 2024-11-06 | 2027-12-01 |
| `estado` | character varying | 0 | 0.0 | 3 |  |  |
| `motivo_rejeicao` | character varying | 123525 | 98.8 | 9 |  |  |
| `data_liberacao` | timestamp without time zone | 1614 | 1.3 | 67808 | 2024-11-03 05:45:41 | 2026-12-01 13:56:00 |
| `updated_at` | timestamp without time zone | 0 | 0.0 | 69029 | 2024-11-02 15:10:59 | 2026-12-01 19:10:42 |

## sil_pool_plaquetas

Linhas: 48676

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `cod_unidade` | character varying | 0 | 0.0 | 12169 |  |  |
| `num_dadiva` | character varying | 0 | 0.0 | 48676 |  |  |

## sgi_centros

Linhas: 2

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `id_centro` | integer | 0 | 0.0 | 2 | 1 | 2 |
| `nome` | character varying | 0 | 0.0 | 2 |  |  |
| `concelho` | character varying | 0 | 0.0 | 2 |  |  |
| `capacidade` | integer | 0 | 0.0 | 2 | 2500 | 6000 |

## sgi_unidades

Linhas: 123405

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `cod_unidade` | character varying | 0 | 0.0 | 123405 |  |  |
| `cod_componente` | character varying | 0 | 0.0 | 3 |  |  |
| `grupo_sanguineo` | character varying | 0 | 0.0 | 8 |  |  |
| `data_validade` | date | 0 | 0.0 | 1118 | 2024-11-06 | 2027-11-29 |
| `id_centro` | integer | 0 | 0.0 | 2 | 1 | 2 |
| `data_entrada` | timestamp without time zone | 0 | 0.0 | 67808 | 2024-11-03 05:45:41 | 2026-12-01 13:56:00 |
| `estado_atual` | character varying | 0 | 0.0 | 5 |  |  |
| `updated_at` | timestamp without time zone | 0 | 0.0 | 37990 | 2024-11-04 08:55:20 | 2026-12-01 23:54:00 |

## sgi_expedicoes

Linhas: 7903

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `id_expedicao` | integer | 0 | 0.0 | 7903 | 1 | 7903 |
| `cod_hospital` | character varying | 0 | 0.0 | 25 |  |  |
| `num_pedido` | integer | 0 | 0.0 | 7903 | 12 | 8056 |
| `id_centro` | integer | 0 | 0.0 | 2 | 1 | 2 |
| `data_hora_expedicao` | timestamp without time zone | 0 | 0.0 | 7903 | 2024-11-04 08:55:20 | 2026-12-01 15:30:00 |

## sgi_expedicao_unidades

Linhas: 86368

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `id_expedicao` | integer | 0 | 0.0 | 7903 | 1 | 7903 |
| `cod_unidade` | character varying | 0 | 0.0 | 86368 |  |  |
| `id_linha_pedido` | integer | 0 | 0.0 | 44284 | 74 | 45549 |

## sgi_movimentos

Linhas: 238560

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `id_movimento` | bigint | 0 | 0.0 | 238560 | 1 | 238560 |
| `cod_unidade` | character varying | 0 | 0.0 | 123405 |  |  |
| `tipo_movimento` | character varying | 0 | 0.0 | 5 |  |  |
| `data_hora` | timestamp without time zone | 0 | 0.0 | 99936 | 2024-11-03 05:45:41 | 2026-12-01 23:54:00 |
| `id_centro` | integer | 0 | 0.0 | 2 | 1 | 2 |
| `id_expedicao` | integer | 152192 | 63.8 | 7903 | 1 | 7903 |
| `motivo` | character varying | 209773 | 87.9 | 4 |  |  |

## sgph_localidades

Linhas: 15

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `id_localidade` | integer | 0 | 0.0 | 15 | 1 | 15 |
| `concelho` | character varying | 0 | 0.0 | 15 |  |  |
| `distrito` | character varying | 0 | 0.0 | 3 |  |  |

## sgph_hospitais

Linhas: 25

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `cod_hospital` | character varying | 0 | 0.0 | 25 |  |  |
| `nome` | character varying | 0 | 0.0 | 25 |  |  |
| `tipo` | character varying | 0 | 0.0 | 3 |  |  |
| `id_localidade` | integer | 0 | 0.0 | 14 | 1 | 14 |
| `ativo` | smallint | 0 | 0.0 | 1 | 1 | 1 |
| `created_at` | timestamp without time zone | 0 | 0.0 | 25 | 2015-02-12 10:00:00 | 2021-09-20 10:00:00 |
| `updated_at` | timestamp without time zone | 0 | 0.0 | 24 | 2015-07-08 10:00:00 | 2025-10-07 11:00:00 |

## sgph_pedidos

Linhas: 8058

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `num_pedido` | integer | 0 | 0.0 | 8058 | 1 | 8058 |
| `cod_hospital` | character varying | 0 | 0.0 | 25 |  |  |
| `data_hora_pedido` | timestamp without time zone | 0 | 0.0 | 8057 | 2024-11-01 09:57:43 | 2026-12-01 16:45:00 |
| `urgencia` | smallint | 0 | 0.0 | 3 | 1 | 3 |
| `estado` | character varying | 0 | 0.0 | 5 |  |  |
| `observacoes` | character varying | 7431 | 92.2 | 7 |  |  |
| `created_at` | timestamp without time zone | 0 | 0.0 | 8057 | 2024-11-01 09:57:43 | 2026-12-01 16:45:00 |
| `updated_at` | timestamp without time zone | 0 | 0.0 | 8058 | 2024-11-01 13:54:59 | 2026-12-01 16:45:00 |

## sgph_linhas_pedido

Linhas: 45552

| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |
| --- | --- | --- | --- | --- | --- | --- |
| `id_linha` | integer | 0 | 0.0 | 45552 | 1 | 45553 |
| `num_pedido` | integer | 0 | 0.0 | 8058 | 1 | 8058 |
| `num_linha` | smallint | 0 | 0.0 | 15 | 1 | 15 |
| `produto` | character varying | 0 | 0.0 | 3 |  |  |
| `grupo` | character varying | 0 | 0.0 | 8 |  |  |
| `quantidade` | smallint | 0 | 0.0 | 14 | 1 | 14 |
| `estado_linha` | character varying | 0 | 0.0 | 5 |  |  |

