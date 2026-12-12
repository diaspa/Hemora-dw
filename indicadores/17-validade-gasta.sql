-- Percentagem da validade gasta antes de a unidade estar disponível
SELECT tp.tipo_produto,
       round(avg(p.dias_validade)::numeric, 0) AS dias_validade,
       round(100.0 * (avg(p.horas_colheita_stock)::numeric / 24)
                   / avg(p.dias_validade)::numeric, 1) AS pct_gasta
FROM gold.fact_processamento_produto p
JOIN gold.dim_tipo_produto tp ON tp.sk_tipo_produto = p.sk_tipo_produto
GROUP BY tp.tipo_produto
ORDER BY pct_gasta DESC NULLS LAST;
