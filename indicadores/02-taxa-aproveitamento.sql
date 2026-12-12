-- Taxa de aproveitamento = sacos conformes / atendimentos
SELECT round(100.0 * sum(saco_conforme) / count(*), 1) AS taxa_aproveitamento
FROM gold.fact_dadiva;
