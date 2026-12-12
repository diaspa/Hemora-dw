-- Duração média da suspensão temporária, em dias
SELECT round(avg(dias_suspensao)::numeric, 0) AS dias_medios
FROM gold.fact_suspensao;
