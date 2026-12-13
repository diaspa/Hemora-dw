-- Dias com stock a zero e dias com pedidos por satisfazer, por produto e grupo
WITH periodo AS (
    SELECT max(inicio) AS de, min(fim) AS ate
    FROM (
        SELECT min(sk_data) AS inicio, max(sk_data) AS fim
        FROM gold.fact_stock_diario
        UNION ALL
        SELECT min(sk_data_pedido), max(sk_data_pedido)
        FROM gold.fact_gestao_pedidos
    ) limites
),
calendario AS (
    SELECT d.sk_data, t.sk_tipo_produto, t.tipo_produto, g.sk_grupo_sanguineo, g.grupo
    FROM gold.dim_data d, gold.dim_tipo_produto t, gold.dim_grupo_sanguineo g, periodo p
    WHERE d.sk_data BETWEEN p.de AND p.ate
      AND g.sk_grupo_sanguineo > 0
),
stock AS (
    SELECT sk_data, sk_tipo_produto, sk_grupo_sanguineo, sum(qtd_sacos_stock) AS sacos
    FROM gold.fact_stock_diario
    GROUP BY sk_data, sk_tipo_produto, sk_grupo_sanguineo
),
falhas AS (
    SELECT sk_data_pedido AS sk_data, sk_tipo_produto, sk_grupo_sanguineo,
           sum(qtd_em_falta) AS em_falta
    FROM gold.fact_gestao_pedidos
    GROUP BY sk_data_pedido, sk_tipo_produto, sk_grupo_sanguineo
)
SELECT c.tipo_produto,
       c.grupo,
       count(*)                                                   AS dias,
       sum(CASE WHEN coalesce(s.sacos, 0) = 0 THEN 1 ELSE 0 END)  AS dias_a_zero,
       min(coalesce(s.sacos, 0))                                  AS stock_minimo,
       round(avg(coalesce(s.sacos, 0)), 1)                        AS stock_medio,
       sum(CASE WHEN coalesce(f.em_falta, 0) > 0 THEN 1 ELSE 0 END) AS dias_com_falhas,
       sum(coalesce(f.em_falta, 0))                               AS unidades_em_falta
FROM calendario c
LEFT JOIN stock s ON s.sk_data = c.sk_data
                 AND s.sk_tipo_produto = c.sk_tipo_produto
                 AND s.sk_grupo_sanguineo = c.sk_grupo_sanguineo
LEFT JOIN falhas f ON f.sk_data = c.sk_data
                  AND f.sk_tipo_produto = c.sk_tipo_produto
                  AND f.sk_grupo_sanguineo = c.sk_grupo_sanguineo
GROUP BY c.tipo_produto, c.grupo
ORDER BY c.tipo_produto, dias_a_zero DESC;
