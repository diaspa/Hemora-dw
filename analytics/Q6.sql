-- Q6. Dias de cobertura = stock atual ÷ média diária de pedidos
-- 760 = número de dias do período (01/11/2024 a 30/11/2026).
-- ---------------------------------------------------------------------
WITH stock AS (
	SELECT t.tipo_produto, g.grupo,
		   SUM(f.qtd_sacos_stock) AS stock_atual
	FROM gold.fact_stock_diario f
	JOIN gold.dim_data d            ON d.sk_data = f.sk_data
	JOIN gold.dim_tipo_produto t    ON t.sk_tipo_produto = f.sk_tipo_produto
	JOIN gold.dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = f.sk_grupo_sanguineo
	WHERE d.data = DATE '2026-11-30'
	GROUP BY t.tipo_produto, g.grupo
),
media AS (
	SELECT t.tipo_produto, g.grupo,
		   SUM(f.qtd_pedida) * 1.0 / 760 AS media_diaria
	FROM gold.fact_pedido f
	JOIN gold.dim_tipo_produto t    ON t.sk_tipo_produto = f.sk_tipo_produto
	JOIN gold.dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = f.sk_grupo_sanguineo
	GROUP BY t.tipo_produto, g.grupo
)
SELECT s.tipo_produto, s.grupo,
	   s.stock_atual,
	   ROUND(m.media_diaria, 2) AS media_diaria,
	   ROUND(s.stock_atual / NULLIF(m.media_diaria, 0), 1) AS dias_cobertura
FROM stock s
JOIN media m ON m.tipo_produto = s.tipo_produto AND m.grupo = s.grupo;
