-- Taxa de satisfação em unidades = entregues / pedidas
SELECT round(100.0 * sum(unidades_entregues) / sum(qtd_pedida), 1) AS taxa_satisfacao
FROM gold.fact_gestao_pedidos;
