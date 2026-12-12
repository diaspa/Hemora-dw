-- Q9. Taxa de dadores não aptos, por motivo, grupo e ponto de recolha
-- ---------------------------------------------------------------------
SELECT t.motivo_nao_apto,
	   g.grupo,
	   p.nome AS ponto,
	   COUNT(*) AS atendimentos,
	   SUM(CASE WHEN t.resultado = 'NAO_APTO' THEN 1 ELSE 0 END) AS nao_aptos,
	   ROUND(100.0 * SUM(CASE WHEN t.resultado = 'NAO_APTO' THEN 1 ELSE 0 END)
			 / COUNT(*), 2) AS taxa_pct
FROM gold.fact_atendimento f
JOIN gold.dim_triagem t         ON t.sk_triagem = f.sk_triagem
JOIN gold.dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = f.sk_grupo_sanguineo
JOIN gold.dim_ponto_recolha p   ON p.sk_ponto_recolha = f.sk_ponto_recolha
GROUP BY t.motivo_nao_apto, g.grupo, p.nome;
