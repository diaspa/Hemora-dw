-- Q5a - Dadivas por regiao do dador: COMO ERA (regiao na altura da dadiva)
SELECT dd.regiao AS regiao_na_altura,
       COUNT(*) AS dadivas
FROM gold.fact_dadiva f
JOIN gold.dim_dador dd ON dd.sk_dador = f.sk_dador
WHERE f.deu_sangue = 1
GROUP BY dd.regiao
ORDER BY dadivas DESC;

-- Q5b - Dadivas por regiao do dador: COMO E AGORA (regiao atual, SCD tipo 2)
SELECT atual.regiao AS regiao_atual,
       COUNT(*) AS dadivas
FROM gold.fact_dadiva f
JOIN gold.dim_dador antiga ON antiga.sk_dador = f.sk_dador
JOIN gold.dim_dador atual  ON atual.cod_dador = antiga.cod_dador
                          AND atual.is_current = 1
WHERE f.deu_sangue = 1
GROUP BY atual.regiao
ORDER BY dadivas DESC;