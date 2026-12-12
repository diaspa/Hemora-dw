-- Consultas às questões 1, 2, 3 e 4 (stars produtos e stock diário) — PostgreSQL
-- PROPOSTA. Convertida do SQL Server (original-sqlserver/star2-3-consultas.sql).

-- Questão 1. Taxa de desperdício por tipo de produto, grupo e mês,
-- e que parte se deve a expiração ou a rejeição (drill-across produtos + stock).
-- Nota: os expirados de um mês podem vir de sacos produzidos no mês anterior; a taxa mensal é uma aproximação.
-- O mes_num serve só para ordenar os meses pela ordem do calendário (e não por ordem alfabética).
WITH produtos AS (
    SELECT d.ano, d.mes_num, d.mes, f.sk_tipo_produto, f.sk_grupo_sanguineo,
           SUM(f.qtd_sacos) AS produzidos,
           SUM(f.saco_rejeitado) AS rejeitados
    FROM gold.fact_produto f
    JOIN gold.dim_data d ON d.sk_data = f.sk_data
    GROUP BY d.ano, d.mes_num, d.mes, f.sk_tipo_produto, f.sk_grupo_sanguineo
),
stock AS (
    SELECT d.ano, d.mes_num, f.sk_tipo_produto, f.sk_grupo_sanguineo,
           SUM(f.sacos_expirados) AS expirados
    FROM gold.fact_stock_diario f
    JOIN gold.dim_data d ON d.sk_data = f.sk_data
    GROUP BY d.ano, d.mes_num, f.sk_tipo_produto, f.sk_grupo_sanguineo
)
SELECT p.ano, p.mes, tp.tipo_produto, g.grupo,
       p.produzidos, p.rejeitados, COALESCE(s.expirados, 0) AS expirados,
       (p.rejeitados + COALESCE(s.expirados, 0))::numeric(10,4) / NULLIF(p.produzidos, 0) AS taxa_desperdicio,
       p.rejeitados::numeric(10,4) / NULLIF(p.produzidos, 0) AS parte_rejeicao,
       COALESCE(s.expirados, 0)::numeric(10,4) / NULLIF(p.produzidos, 0) AS parte_expiracao
FROM produtos p
LEFT JOIN stock s ON s.ano = p.ano AND s.mes_num = p.mes_num
                 AND s.sk_tipo_produto = p.sk_tipo_produto
                 AND s.sk_grupo_sanguineo = p.sk_grupo_sanguineo
JOIN gold.dim_tipo_produto tp   ON tp.sk_tipo_produto = p.sk_tipo_produto
JOIN gold.dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = p.sk_grupo_sanguineo
ORDER BY p.ano, p.mes_num, tp.tipo_produto, g.grupo;

-- Questão 2. Sacos em stock que expiram nos próximos dias, por tipo de produto e grupo (stock central).
-- No SQL Server eram variáveis (DECLARE @dia, @dias); aqui ficam numa CTE "parametros".
WITH parametros AS (
    SELECT 20250316 AS dia,    -- dia da fotografia
           3        AS dias    -- "próximos N dias" (por definir)
)
SELECT tp.tipo_produto, g.grupo,
       SUM(f.qtd_sacos_stock) AS sacos_a_expirar
FROM gold.fact_stock_diario f
CROSS JOIN parametros
JOIN gold.dim_data d             ON d.sk_data = f.sk_data
JOIN gold.dim_data v             ON v.sk_data = f.sk_data_validade
JOIN gold.dim_tipo_produto tp    ON tp.sk_tipo_produto = f.sk_tipo_produto
JOIN gold.dim_grupo_sanguineo g  ON g.sk_grupo_sanguineo = f.sk_grupo_sanguineo
JOIN gold.dim_local l            ON l.sk_local = f.sk_local
WHERE f.sk_data = parametros.dia
  AND l.tipo_local = 'stock central'
  AND v.data <= d.data + parametros.dias * interval '1 day'   -- no SQL Server: DATEADD(day, @dias, d.data)
GROUP BY tp.tipo_produto, g.grupo
ORDER BY sacos_a_expirar DESC;

-- Questão 3. Percentagem dos sacos produzidos que expira sem ser pedida, por tipo de produto e grupo.
WITH produtos AS (
    SELECT f.sk_tipo_produto, f.sk_grupo_sanguineo, SUM(f.qtd_sacos) AS produzidos
    FROM gold.fact_produto f
    GROUP BY f.sk_tipo_produto, f.sk_grupo_sanguineo
),
stock AS (
    SELECT f.sk_tipo_produto, f.sk_grupo_sanguineo, SUM(f.sacos_expirados) AS expirados
    FROM gold.fact_stock_diario f
    GROUP BY f.sk_tipo_produto, f.sk_grupo_sanguineo
)
SELECT tp.tipo_produto, g.grupo, p.produzidos, COALESCE(s.expirados, 0) AS expirados,
       COALESCE(s.expirados, 0)::numeric(10,4) / NULLIF(p.produzidos, 0) AS perc_expira_sem_pedido
FROM produtos p
LEFT JOIN stock s ON s.sk_tipo_produto = p.sk_tipo_produto
                 AND s.sk_grupo_sanguineo = p.sk_grupo_sanguineo
JOIN gold.dim_tipo_produto tp   ON tp.sk_tipo_produto = p.sk_tipo_produto
JOIN gold.dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = p.sk_grupo_sanguineo
ORDER BY perc_expira_sem_pedido DESC;

-- Questão 4. Stock de cada tipo de produto e grupo em cada hospital, num dia.
SELECT l.nome AS hospital, tp.tipo_produto, g.grupo,
       SUM(f.qtd_sacos_stock) AS sacos_em_stock
FROM gold.fact_stock_diario f
JOIN gold.dim_tipo_produto tp    ON tp.sk_tipo_produto = f.sk_tipo_produto
JOIN gold.dim_grupo_sanguineo g  ON g.sk_grupo_sanguineo = f.sk_grupo_sanguineo
JOIN gold.dim_local l            ON l.sk_local = f.sk_local
WHERE f.sk_data = 20250316          -- um só dia (stock é semi-aditivo)
  AND l.tipo_local = 'hospital'
GROUP BY l.nome, tp.tipo_produto, g.grupo
ORDER BY l.nome, tp.tipo_produto, g.grupo;
