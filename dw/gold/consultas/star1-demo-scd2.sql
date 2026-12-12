-- Star 1: Atendimentos — demonstração do SCD2 da dim_dador (PostgreSQL)
-- PROPOSTA. Convertida do SQL Server (original-sqlserver/star1-demo-scd2.sql).
-- Correr depois de os dados e os pipelines existirem.
--
-- Cenário
-- 1. Antes: o dador D001 vive em Lisboa e faz um atendimento a 10/03/2025.
-- 2. Alteração na origem: a 01/04/2025, o D001 muda a morada para o Porto
--    no sistema de Gestão de Dadores e Dádivas.
-- 3. Nova carga: os pipelines voltam a correr. O CDC deteta a alteração e a
--    dim_dador fecha a versão de Lisboa e cria a versão do Porto.
-- 4. Depois: o D001 faz um atendimento a 15/05/2025.
-- 5. Verificação: o atendimento de março fica ligado à versão de Lisboa e o
--    de maio à do Porto.
--
-- Resultado esperado na dim_dador
-- | sk_dador | cod_dador | localidade | data_inicio | data_fim   |
-- | 1        | D001      | Lisboa     | 2020-01-01  | 2025-03-31 |
-- | 2        | D001      | Porto      | 2025-04-01  | (vazia)    |

-- Consulta 1: o histórico do dador
SELECT sk_dador, cod_dador, localidade, data_inicio, data_fim
FROM gold.dim_dador
WHERE cod_dador = 'D001'
ORDER BY data_inicio;

-- Consulta 2: cada atendimento ligado à versão certa
-- Esperado: março -> sk_dador 1, Lisboa. Maio -> sk_dador 2, Porto.
SELECT f.num_atendimento, d.data, dd.sk_dador, dd.localidade
FROM gold.fact_atendimento f
JOIN gold.dim_dador dd ON dd.sk_dador = f.sk_dador
JOIN gold.dim_data d   ON d.sk_data = f.sk_data
WHERE dd.cod_dador = 'D001'
ORDER BY d.data;

-- Consulta 3: versão atual
-- Esperado: só a linha do Porto.
SELECT sk_dador, cod_dador, localidade
FROM gold.dim_dador
WHERE cod_dador = 'D001' AND data_fim IS NULL;
