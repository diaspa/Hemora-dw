-- Taxa de suspensão definitiva = definitivas / suspensões
SELECT round(100.0 * sum(definitiva) / count(*), 1) AS taxa_definitiva
FROM gold.fact_suspensao;
