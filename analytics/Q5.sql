-- Q5. Taxa de satisfação por hospital, tipo, grupo e mês
-- Pedidos ainda não entregues têm sk_data_entrega = -1; esta query não usa
-- a data de entrega, por isso não é afetada.
-- ---------------------------------------------------------------------
SELECT l.nome AS hospital,
	   t.tipo_produto,
	   g.grupo,
	   d.ano,
	   d.mes,
	   SUM(f.qtd_pedida)  AS pedida,
	   SUM(f.qtd_entregue) AS entregue,
	   ROUND(100.0 * SUM(f.qtd_entregue) / NULLIF(SUM(f.qtd_pedida), 0), 2) AS satisfacao_pct
FROM gold.fact_pedido f
JOIN gold.dim_data d            ON d.sk_data = f.sk_data_pedido
JOIN gold.dim_local l           ON l.sk_local = f.sk_local
JOIN gold.dim_tipo_produto t    ON t.sk_tipo_produto = f.sk_tipo_produto
JOIN gold.dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = f.sk_grupo_sanguineo
GROUP BY l.nome, t.tipo_produto, g.grupo, d.ano, d.mes
ORDER BY d.ano, d.mes;
