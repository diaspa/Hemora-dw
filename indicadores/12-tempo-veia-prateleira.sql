-- Tempo da colheita até estar em stock, em horas
SELECT round(avg(horas_colheita_stock)::numeric, 1) AS horas
FROM gold.fact_processamento_produto;
