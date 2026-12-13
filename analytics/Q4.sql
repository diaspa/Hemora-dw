-- Q4 - Pontos de recolha que mais recolhem dos grupos em falta
WITH falta_por_grupo AS (
    SELECT g.grupo,
           SUM(f.qtd_em_falta) * 1.0 / NULLIF(SUM(f.qtd_pedida), 0) AS taxa_falta
    FROM gold.fact_gestao_pedidos f
    JOIN gold.dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = f.sk_grupo_sanguineo
    WHERE f.foi_cancelada = 0
    GROUP BY g.grupo
),
grupos_em_falta AS (
    SELECT grupo
    FROM falta_por_grupo
    WHERE taxa_falta > (SELECT AVG(taxa_falta) FROM falta_por_grupo)
)
SELECT pr.nome AS ponto_recolha,
       g.grupo,
       COUNT(*) AS colheitas
FROM gold.fact_colheita c
JOIN gold.dim_ponto_recolha pr  ON pr.sk_ponto_recolha = c.sk_ponto_recolha
JOIN gold.dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = c.sk_grupo_sanguineo
WHERE g.grupo IN (SELECT grupo FROM grupos_em_falta)
GROUP BY pr.nome, g.grupo
ORDER BY colheitas DESC;

