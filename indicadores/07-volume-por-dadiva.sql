-- Volume médio colhido por dádiva, em ml
SELECT round(sum(volume_ml)::numeric / sum(deu_sangue), 0) AS volume_ml
FROM gold.fact_dadiva;
