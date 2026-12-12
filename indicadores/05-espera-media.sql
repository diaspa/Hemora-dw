-- Espera média até à triagem, em minutos
SELECT round(avg(min_chegada_triagem)::numeric, 1) AS espera_min
FROM gold.fact_dadiva;
