-- Tempo do pedido até à chegada ao hospital, em horas
SELECT round(avg(horas_pedido_chegada)::numeric, 1) AS horas
FROM gold.fact_gestao_pedidos;
