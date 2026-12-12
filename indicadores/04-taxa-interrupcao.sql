-- Taxa de colheita interrompida = incompletas / colheitas
SELECT round(100.0 * count(*) FILTER (WHERE deu_sangue = 1 AND dadiva_completa = 0)
                   / sum(deu_sangue), 1) AS taxa_interrupcao
FROM gold.fact_dadiva;
