-- Q10. Taxa de retorno de dadores (versão simplificada)
-- Conta quem doou mais de uma vez, por grupo. Não aplica a janela de 12 meses.
-- ---------------------------------------------------------------------
SELECT g.grupo,
	   COUNT(*) AS dadores_total,
	   SUM(CASE WHEN x.doacoes > 1 THEN 1 ELSE 0 END) AS dadores_que_voltaram,
	   ROUND(100.0 * SUM(CASE WHEN x.doacoes > 1 THEN 1 ELSE 0 END)
			 / COUNT(*), 2) AS taxa_retorno_pct
FROM (
	SELECT d.cod_dador,
		   f.sk_grupo_sanguineo,
		   SUM(f.dadiva_efetuada) AS doacoes
	FROM gold.fact_atendimento f
	JOIN gold.dim_dador d ON d.sk_dador = f.sk_dador
	GROUP BY d.cod_dador, f.sk_grupo_sanguineo
) x
JOIN gold.dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = x.sk_grupo_sanguineo
GROUP BY g.grupo;
