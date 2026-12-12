-- Unidades pedidas e nunca entregues
SELECT sum(qtd_em_falta) AS unidades_em_falta
FROM gold.fact_gestao_pedidos;
