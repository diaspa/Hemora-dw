-- Falta de um lado e desperdício do outro, por grupo (glóbulos vermelhos)
WITH stock_dia AS (
    SELECT sk_data, sk_grupo_sanguineo, sum(qtd_sacos_stock) AS sacos
    FROM gold.fact_stock_diario
    WHERE sk_tipo_produto = 1
    GROUP BY sk_data, sk_grupo_sanguineo
),
stock AS (
    SELECT sk_grupo_sanguineo, avg(sacos) AS stock_medio, count(*) AS dias
    FROM stock_dia
    GROUP BY sk_grupo_sanguineo
),
pedidos AS (
    SELECT sk_grupo_sanguineo,
           sum(qtd_pedida)         AS pedidas,
           sum(unidades_entregues) AS entregues,
           sum(qtd_em_falta)       AS em_falta
    FROM gold.fact_gestao_pedidos
    WHERE sk_tipo_produto = 1
    GROUP BY sk_grupo_sanguineo
),
movimentos AS (
    SELECT a.sk_grupo_sanguineo,
           sum(CASE WHEN m.desperdicio THEN 1 ELSE 0 END)             AS perdidas,
           sum(CASE WHEN m.tipo_movimento = 'ENTRADA' THEN 1 ELSE 0 END) AS entradas
    FROM gold.fact_atualizacao_stock a
    JOIN gold.dim_tipo_movimento m ON m.sk_tipo_movimento = a.sk_tipo_movimento
    WHERE a.sk_tipo_produto = 1
    GROUP BY a.sk_grupo_sanguineo
)
SELECT g.grupo,
       round(s.stock_medio / (p.pedidas::numeric / s.dias), 1) AS dias_cobertura,
       round(100.0 * p.entregues / p.pedidas, 1)               AS pct_satisfeito,
       p.em_falta                                              AS unidades_em_falta,
       round(100.0 * v.perdidas / v.entradas, 1)               AS pct_desperdicio
FROM stock s
JOIN pedidos p                  ON p.sk_grupo_sanguineo = s.sk_grupo_sanguineo
JOIN movimentos v               ON v.sk_grupo_sanguineo = s.sk_grupo_sanguineo
JOIN gold.dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = s.sk_grupo_sanguineo
ORDER BY dias_cobertura;
