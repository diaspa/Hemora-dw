-- Duração média da visita, em minutos
SELECT round(avg(min_visita_total)::numeric, 1) AS visita_min
FROM gold.fact_dadiva;
