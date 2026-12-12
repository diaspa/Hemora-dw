-- Taxa de liberação = unidades em stock / unidades produzidas
SELECT round(100.0 * sum(entrou_em_stock) / count(*), 1) AS taxa_liberacao
FROM gold.fact_processamento_produto;
