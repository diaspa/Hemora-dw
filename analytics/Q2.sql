-- Q2. Unidades em stock que expiram nos próximos 3 dias, por tipo e grupo
-- ---------------------------------------------------------------------
SELECT t.tipo_produto,
       g.grupo,
       SUM(f.qtd_sacos_stock) AS unidades_a_expirar
FROM gold.fact_stock_diario f
JOIN gold.dim_data d            ON d.sk_data = f.sk_data
JOIN gold.dim_data dv           ON dv.sk_data = f.sk_data_validade
JOIN gold.dim_tipo_produto t    ON t.sk_tipo_produto = f.sk_tipo_produto
JOIN gold.dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = f.sk_grupo_sanguineo
WHERE d.data = DATE '2026-11-30'                 -- último dia disponível
  AND dv.data BETWEEN d.data AND d.data + 3      -- próximos 3 dias
GROUP BY t.tipo_produto, g.grupo;


