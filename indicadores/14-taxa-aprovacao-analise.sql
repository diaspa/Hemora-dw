-- Taxa de aprovação na análise = aprovadas / unidades
SELECT round(100.0 * sum(analise_aprovada) / count(*), 1) AS taxa_aprovacao
FROM gold.fact_processamento_produto;
