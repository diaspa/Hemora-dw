-- Taxa de cancelamento = linhas canceladas / linhas
SELECT round(100.0 * sum(foi_cancelada) / count(*), 1) AS taxa_cancelamento
FROM gold.fact_gestao_pedidos;
