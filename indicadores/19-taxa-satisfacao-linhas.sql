-- Taxa de satisfação em linhas = linhas satisfeitas / linhas
SELECT round(100.0 * sum(foi_satisfeita) / count(*), 1) AS taxa_linhas
FROM gold.fact_gestao_pedidos;
