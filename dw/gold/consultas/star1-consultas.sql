-- Star 1: Atendimentos — consultas às questões 8, 9 e 10 (PostgreSQL)
-- PROPOSTA. Convertida do SQL Server (original-sqlserver/star1-consultas.sql).

-- Questão 8: Que pontos de recolha recolhem mais dádivas dos grupos sanguíneos em falta no stock central?
-- Os grupos "em falta" vêm do star do stock (ainda por definir). Aqui ficam numa lista provisória.
-- No SQL Server era uma variável de tabela (DECLARE @grupos_em_falta); aqui é uma CTE.
WITH grupos_em_falta AS (
    SELECT grupo
    FROM (VALUES ('O-'), ('B-')) AS lista (grupo)
)
SELECT p.nome AS ponto_recolha,
       SUM(f.dadiva_efetuada) AS dadivas_grupos_em_falta
FROM gold.fact_atendimento f
JOIN gold.dim_ponto_recolha p    ON p.sk_ponto_recolha = f.sk_ponto_recolha
JOIN gold.dim_grupo_sanguineo g  ON g.sk_grupo_sanguineo = f.sk_grupo_sanguineo
WHERE g.grupo IN (SELECT grupo FROM grupos_em_falta)
GROUP BY p.nome
ORDER BY dadivas_grupos_em_falta DESC;

-- Questão 9: Qual é a taxa de dadores não aptos na triagem, por motivo, grupo sanguíneo e ponto de recolha?
-- A taxa soma primeiro e divide depois (ver tabela de aditividade).
WITH totais AS (
    SELECT f.sk_ponto_recolha, f.sk_grupo_sanguineo,
           SUM(f.qtd_atendimentos) AS total_atendimentos
    FROM gold.fact_atendimento f
    GROUP BY f.sk_ponto_recolha, f.sk_grupo_sanguineo
),
nao_aptos AS (
    SELECT f.sk_ponto_recolha, f.sk_grupo_sanguineo, t.motivo_nao_apto,
           SUM(f.qtd_atendimentos) AS nao_aptos
    FROM gold.fact_atendimento f
    JOIN gold.dim_triagem t ON t.sk_triagem = f.sk_triagem
    WHERE t.resultado = 'não apto'
    GROUP BY f.sk_ponto_recolha, f.sk_grupo_sanguineo, t.motivo_nao_apto
)
SELECT p.nome AS ponto_recolha, g.grupo, n.motivo_nao_apto,
       n.nao_aptos, tt.total_atendimentos,
       1.0 * n.nao_aptos / tt.total_atendimentos AS taxa_nao_aptos
FROM nao_aptos n
JOIN totais tt ON tt.sk_ponto_recolha = n.sk_ponto_recolha
              AND tt.sk_grupo_sanguineo = n.sk_grupo_sanguineo
JOIN gold.dim_ponto_recolha p   ON p.sk_ponto_recolha = n.sk_ponto_recolha
JOIN gold.dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = n.sk_grupo_sanguineo;

-- Questão 10: Que percentagem dos dadores volta a doar em 12 meses, por grupo sanguíneo?
-- Conta pelo cod_dador (não pelo sk_dador), porque com SCD2 o mesmo dador pode ter vários sk_dador.
-- Exclui o dador "Desconhecido" (sk_dador = 0).
WITH dadivas AS (
    SELECT dd.cod_dador, g.grupo, d.data
    FROM gold.fact_atendimento f
    JOIN gold.dim_dador dd           ON dd.sk_dador = f.sk_dador
    JOIN gold.dim_grupo_sanguineo g  ON g.sk_grupo_sanguineo = f.sk_grupo_sanguineo
    JOIN gold.dim_data d             ON d.sk_data = f.sk_data
    WHERE f.dadiva_efetuada = 1 AND dd.sk_dador <> 0
),
por_dador AS (
    SELECT a.cod_dador, a.grupo,
           MAX(CASE WHEN b.cod_dador IS NOT NULL THEN 1 ELSE 0 END) AS voltou
    FROM dadivas a
    LEFT JOIN dadivas b
           ON b.cod_dador = a.cod_dador
          AND b.data > a.data
          AND b.data <= a.data + interval '12 months'   -- no SQL Server: DATEADD(MONTH, 12, a.data)
    GROUP BY a.cod_dador, a.grupo
)
SELECT grupo,
       COUNT(*) AS dadores,
       SUM(voltou) AS voltaram,
       1.0 * SUM(voltou) / COUNT(*) AS taxa_retorno
FROM por_dador
GROUP BY grupo;
