-- Taxa de desperdício = unidades expiradas ou descartadas / entradas em stock
SELECT count(*) FILTER (WHERE tm.desperdicio)                     AS perdidas,
       count(*) FILTER (WHERE tm.tipo_movimento = 'ENTRADA')      AS entradas,
       round(100.0 * count(*) FILTER (WHERE tm.desperdicio)
                   / count(*) FILTER (WHERE tm.tipo_movimento = 'ENTRADA'), 2) AS taxa_desperdicio
FROM gold.fact_atualizacao_stock a
JOIN gold.dim_tipo_movimento tm ON tm.sk_tipo_movimento = a.sk_tipo_movimento;
