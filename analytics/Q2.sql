-- Q2 - Taxa de satisfacao dos pedidos por hospital, produto, grupo e mes
-- ---------------------------------------------------------------------
SELECT
    l.nome AS hospital,
    tp.tipo_produto,
    g.grupo,
    d.ano,
    d.mes_num,
    SUM(f.qtd_pedida) AS pedida,
    SUM(f.unidades_entregues) AS entregue,
    ROUND(100.0 * SUM(f.unidades_entregues) / NULLIF(SUM(f.qtd_pedida), 0), 2) AS taxa_satisfacao_pct
FROM gold.fact_gestao_pedidos f
JOIN gold.dim_data d            ON d.sk_data = f.sk_data_pedido
JOIN gold.dim_local l           ON l.sk_local = f.sk_local
JOIN gold.dim_tipo_produto tp   ON tp.sk_tipo_produto = f.sk_tipo_produto
JOIN gold.dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = f.sk_grupo_sanguineo
WHERE f.foi_cancelada = 0
GROUP BY l.nome, tp.tipo_produto, g.grupo, d.ano, d.mes_num
ORDER BY d.ano, d.mes_num, l.nome;
