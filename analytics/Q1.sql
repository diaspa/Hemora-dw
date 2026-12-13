-- Q1 - Desperdicio por produto, grupo e mes (expirado vs rejeitado pelo laboratorio)
SELECT
    d.ano,
    d.mes_num,
    tp.tipo_produto,
    g.grupo,
    COUNT(*) AS produzidas,
    SUM(CASE WHEN eu.estado = 'REJEITADA' THEN 1 ELSE 0 END) AS rejeitadas_laboratorio,
    SUM(CASE WHEN ex.cod_unidade IS NOT NULL THEN 1 ELSE 0 END) AS expiradas,
    ROUND(100.0 * SUM(CASE WHEN eu.estado = 'REJEITADA' THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_rejeitadas,
    ROUND(100.0 * SUM(CASE WHEN ex.cod_unidade IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_expiradas
FROM gold.fact_processamento_produto p
JOIN gold.dim_data d            ON d.sk_data = p.sk_data_producao
JOIN gold.dim_tipo_produto tp   ON tp.sk_tipo_produto = p.sk_tipo_produto
JOIN gold.dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = p.sk_grupo_sanguineo
JOIN gold.dim_estado_unidade eu ON eu.sk_estado_unidade = p.sk_estado_unidade
LEFT JOIN (
    SELECT m.cod_unidade
    FROM gold.fact_atualizacao_stock m
    JOIN gold.dim_tipo_movimento tm ON tm.sk_tipo_movimento = m.sk_tipo_movimento
    WHERE tm.tipo_movimento = 'EXPIRACAO'
) ex ON ex.cod_unidade = p.cod_unidade
GROUP BY d.ano, d.mes_num, tp.tipo_produto, g.grupo
ORDER BY d.ano, d.mes_num;
