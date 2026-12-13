-- Q3 - Dias de cobertura do stock atual, por produto e grupo (so stock Hemora)
WITH stock AS (
    SELECT tp.tipo_produto, g.grupo, SUM(m.delta_unidades) AS stock_atual
    FROM gold.fact_atualizacao_stock m
    JOIN gold.dim_tipo_produto tp   ON tp.sk_tipo_produto = m.sk_tipo_produto
    JOIN gold.dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = m.sk_grupo_sanguineo
    GROUP BY tp.tipo_produto, g.grupo
),
consumo AS (
    SELECT tp.tipo_produto, g.grupo,
           SUM(f.qtd_pedida) * 1.0 / (DATE '2026-11-30' - DATE '2025-01-01' + 1) AS media_diaria
    FROM gold.fact_gestao_pedidos f
    JOIN gold.dim_data d            ON d.sk_data = f.sk_data_pedido
    JOIN gold.dim_tipo_produto tp   ON tp.sk_tipo_produto = f.sk_tipo_produto
    JOIN gold.dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = f.sk_grupo_sanguineo
    WHERE d.data BETWEEN DATE '2025-01-01' AND DATE '2026-11-30'
      AND f.foi_cancelada = 0
    GROUP BY tp.tipo_produto, g.grupo
)
SELECT s.tipo_produto,
       s.grupo,
       s.stock_atual,
       ROUND(c.media_diaria, 2) AS media_diaria_pedidos,
       ROUND(s.stock_atual / NULLIF(c.media_diaria, 0), 1) AS dias_cobertura
FROM stock s
JOIN consumo c ON c.tipo_produto = s.tipo_produto AND c.grupo = s.grupo
ORDER BY dias_cobertura;
