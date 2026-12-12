-- Taxa de reprovação por tipo de teste
SELECT te.tipo_teste,
       count(*)                                   AS analises,
       sum(a.reprovou)                            AS reprovadas,
       round(100.0 * sum(a.reprovou) / count(*), 2) AS taxa_reprovacao
FROM gold.fact_analise a
JOIN gold.dim_teste te ON te.sk_teste = a.sk_teste
GROUP BY te.tipo_teste
ORDER BY taxa_reprovacao DESC;
