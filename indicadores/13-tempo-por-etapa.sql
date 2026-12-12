-- Tempo médio de cada etapa da cadeia do produto, em horas
SELECT round(avg(horas_colheita_chegada)::numeric, 1) AS ate_laboratorio,
       round(avg(horas_chegada_producao)::numeric, 1)  AS reparticao,
       round(avg(horas_producao_analise)::numeric, 1)  AS espera_analise,
       round(avg(horas_analise_liberacao)::numeric, 1) AS liberacao
FROM gold.fact_processamento_produto;
