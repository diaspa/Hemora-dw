-- Consultas às questões 5 e 6 (star pedidos, com drill-across) — PostgreSQL
-- PROPOSTA. Convertida do SQL Server (original-sqlserver/star4-consultas.sql).

-- Questão 5. Taxa de satisfação dos pedidos, por hospital, tipo de produto, grupo e mês do pedido.
SELECT l.nome AS hospital, tp.tipo_produto, g.grupo, d.ano, d.mes,
       SUM(f.qtd_pedida)   AS pedidos,
       SUM(f.qtd_entregue) AS entregues,
       SUM(f.qtd_entregue)::numeric(10,4) / NULLIF(SUM(f.qtd_pedida), 0) AS taxa_satisfacao
FROM gold.fact_pedido f
JOIN gold.dim_data d             ON d.sk_data = f.sk_data_pedido
JOIN gold.dim_local l            ON l.sk_local = f.sk_local
JOIN gold.dim_tipo_produto tp    ON tp.sk_tipo_produto = f.sk_tipo_produto
JOIN gold.dim_grupo_sanguineo g  ON g.sk_grupo_sanguineo = f.sk_grupo_sanguineo
GROUP BY l.nome, tp.tipo_produto, g.grupo, d.ano, d.mes
ORDER BY taxa_satisfacao;

-- Questão 6. Dias de cobertura: stock de hoje ÷ média diária de sacos pedidos (drill-across stock + pedidos).
-- No SQL Server eram variáveis (DECLARE @dia, @dias_historico); aqui ficam numa CTE "parametros".
WITH parametros AS (
    SELECT 20250316 AS dia,              -- dia da fotografia ao stock
           90       AS dias_historico    -- período da média de pedidos (por definir)
),
stock AS (
    SELECT f.sk_tipo_produto, f.sk_grupo_sanguineo, SUM(f.qtd_sacos_stock) AS sacos_stock
    FROM gold.fact_stock_diario f
    CROSS JOIN parametros
    WHERE f.sk_data = parametros.dia             -- um só dia (stock é semi-aditivo); central + hospitais
    GROUP BY f.sk_tipo_produto, f.sk_grupo_sanguineo
),
pedidos AS (
    SELECT f.sk_tipo_produto, f.sk_grupo_sanguineo,
           SUM(f.qtd_pedida)::numeric(10,2) / parametros.dias_historico AS media_diaria_pedida
    FROM gold.fact_pedido f
    CROSS JOIN parametros
    JOIN gold.dim_data d     ON d.sk_data = f.sk_data_pedido
    JOIN gold.dim_data hoje  ON hoje.sk_data = parametros.dia
    WHERE d.data >  hoje.data - parametros.dias_historico * interval '1 day'   -- no SQL Server: DATEADD(day, -@dias_historico, hoje.data)
      AND d.data <= hoje.data
    -- o parâmetro entra no GROUP BY porque é usado no SELECT (tem um só valor)
    GROUP BY f.sk_tipo_produto, f.sk_grupo_sanguineo, parametros.dias_historico
)
SELECT tp.tipo_produto, g.grupo, s.sacos_stock, p.media_diaria_pedida,
       s.sacos_stock / NULLIF(p.media_diaria_pedida, 0) AS dias_cobertura
FROM stock s
LEFT JOIN pedidos p ON p.sk_tipo_produto = s.sk_tipo_produto
                   AND p.sk_grupo_sanguineo = s.sk_grupo_sanguineo
JOIN gold.dim_tipo_produto tp   ON tp.sk_tipo_produto = s.sk_tipo_produto
JOIN gold.dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = s.sk_grupo_sanguineo
ORDER BY dias_cobertura;
