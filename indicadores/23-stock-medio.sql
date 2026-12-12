-- Stock médio diário, em sacos (o stock nunca se soma entre dias)
WITH stock_do_dia AS (
    SELECT sk_data, sum(qtd_sacos_stock) AS stock
    FROM gold.fact_stock_diario
    GROUP BY sk_data
)
SELECT round(avg(stock)::numeric, 0) AS stock_medio_diario
FROM stock_do_dia;
