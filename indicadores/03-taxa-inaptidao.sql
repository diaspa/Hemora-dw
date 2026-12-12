-- Taxa de inaptidão na triagem = não aptos / atendimentos
SELECT round(100.0 * count(*) FILTER (WHERE passou_triagem = 0) / count(*), 1) AS taxa_inaptidao
FROM gold.fact_dadiva;
