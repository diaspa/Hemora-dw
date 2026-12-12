-- Q1 (rejeição laboratorial). Taxa de rejeição por tipo, grupo e mês
-- ---------------------------------------------------------------------
SELECT t.tipo_produto,
	   g.grupo,
	   d.ano,
	   d.mes,
	   SUM(f.saco_rejeitado) AS rejeitados,
	   SUM(f.qtd_sacos)      AS produzidos,
	   ROUND(100.0 * SUM(f.saco_rejeitado) / NULLIF(SUM(f.qtd_sacos), 0), 2) AS taxa_rejeicao_pct
FROM gold.fact_produto f
JOIN gold.dim_data d            ON d.sk_data = f.sk_data
JOIN gold.dim_tipo_produto t    ON t.sk_tipo_produto = f.sk_tipo_produto
JOIN gold.dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = f.sk_grupo_sanguineo
GROUP BY t.tipo_produto, g.grupo, d.ano, d.mes
ORDER BY d.ano, d.mes;



-- Q1 (expiração). Sacos expirados por mês, tipo e grupo
-- ---------------------------------------------------------------------
SELECT d.ano,
       d.mes,
       t.tipo_produto,
       g.grupo,
       SUM(f.sacos_expirados) AS expirados
FROM gold.fact_stock_diario f
JOIN gold.dim_data d            ON d.sk_data = f.sk_data
JOIN gold.dim_tipo_produto t    ON t.sk_tipo_produto = f.sk_tipo_produto
JOIN gold.dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = f.sk_grupo_sanguineo
GROUP BY d.ano, d.mes, t.tipo_produto, g.grupo
ORDER BY d.ano, d.mes;
