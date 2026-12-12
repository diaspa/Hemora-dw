-- Q8. Pontos de recolha que mais dádivas fazem dos grupos em falta
-- ---------------------------------------------------------------------
SELECT p.nome AS ponto,
	   g.grupo,
	   SUM(f.dadiva_efetuada) AS dadivas
FROM gold.fact_atendimento f
JOIN gold.dim_ponto_recolha p   ON p.sk_ponto_recolha = f.sk_ponto_recolha
JOIN gold.dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = f.sk_grupo_sanguineo
WHERE g.grupo IN ('O-', 'B-', 'AB-')          -- grupos em falta (exemplo)
GROUP BY p.nome, g.grupo
ORDER BY dadivas DESC;
