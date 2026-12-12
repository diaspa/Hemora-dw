-- Inaptidão repartida por motivo
SELECT rt.motivo_inaptidao,
       count(*) AS triagens
FROM gold.fact_triagem t
JOIN gold.dim_resultado_triagem rt ON rt.sk_resultado_triagem = t.sk_resultado_triagem
WHERE rt.apto = false
GROUP BY rt.motivo_inaptidao
ORDER BY triagens DESC;
