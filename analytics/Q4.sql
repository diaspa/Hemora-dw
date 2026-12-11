-- Q4. Stock de cada tipo e grupo em cada hospital, no último dia
-- ---------------------------------------------------------------------
SELECT l.nome AS hospital,
			 t.tipo_produto,
			 g.grupo,
			 SUM(f.qtd_sacos_stock) AS stock
FROM gold.fact_stock_diario f
JOIN gold.dim_data d            ON d.sk_data = f.sk_data
JOIN gold.dim_local l           ON l.sk_local = f.sk_local
JOIN gold.dim_tipo_produto t    ON t.sk_tipo_produto = f.sk_tipo_produto
JOIN gold.dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = f.sk_grupo_sanguineo
WHERE d.data = DATE '2026-11-30'
	AND l.tipo_local = 'HOSPITAL'
GROUP BY l.nome, t.tipo_produto, g.grupo
ORDER BY l.nome, t.tipo_produto, g.grupo;
