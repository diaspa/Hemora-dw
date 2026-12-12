-- Consultas às questões 5 e 6 (star pedidos, com drill-across) — SQL Server
-- PROPOSTA, não testada

-- Questão 5. Taxa de satisfação dos pedidos, por hospital, tipo de produto, grupo e mês do pedido.
SELECT l.nome AS hospital, tp.tipo_produto, g.grupo, d.ano, d.mes,
       SUM(f.qtd_pedida)   AS pedidos,
       SUM(f.qtd_entregue) AS entregues,
       CAST(SUM(f.qtd_entregue) AS DECIMAL(10,4)) / NULLIF(SUM(f.qtd_pedida), 0) AS taxa_satisfacao
FROM fact_pedido f
JOIN dim_data d             ON d.sk_data = f.sk_data_pedido
JOIN dim_local l            ON l.sk_local = f.sk_local
JOIN dim_tipo_produto tp    ON tp.sk_tipo_produto = f.sk_tipo_produto
JOIN dim_grupo_sanguineo g  ON g.sk_grupo_sanguineo = f.sk_grupo_sanguineo
GROUP BY l.nome, tp.tipo_produto, g.grupo, d.ano, d.mes
ORDER BY taxa_satisfacao;

-- Questão 6. Dias de cobertura: stock de hoje ÷ média diária de sacos pedidos (drill-across stock + pedidos).
DECLARE @dia INT = 20250316;          -- dia da fotografia ao stock
DECLARE @dias_historico INT = 90;     -- período da média de pedidos (por definir)

WITH stock AS (
  SELECT f.sk_tipo_produto, f.sk_grupo_sanguineo, SUM(f.qtd_sacos_stock) AS sacos_stock
  FROM fact_stock_diario f
  WHERE f.sk_data = @dia                       -- um só dia (stock é semi-aditivo); central + hospitais
  GROUP BY f.sk_tipo_produto, f.sk_grupo_sanguineo
),
pedidos AS (
  SELECT f.sk_tipo_produto, f.sk_grupo_sanguineo,
         CAST(SUM(f.qtd_pedida) AS DECIMAL(10,2)) / @dias_historico AS media_diaria_pedida
  FROM fact_pedido f
  JOIN dim_data d     ON d.sk_data = f.sk_data_pedido
  JOIN dim_data hoje  ON hoje.sk_data = @dia
  WHERE d.data >  DATEADD(day, -@dias_historico, hoje.data)
    AND d.data <= hoje.data
  GROUP BY f.sk_tipo_produto, f.sk_grupo_sanguineo
)
SELECT tp.tipo_produto, g.grupo, s.sacos_stock, p.media_diaria_pedida,
       s.sacos_stock / NULLIF(p.media_diaria_pedida, 0) AS dias_cobertura
FROM stock s
LEFT JOIN pedidos p ON p.sk_tipo_produto = s.sk_tipo_produto
                   AND p.sk_grupo_sanguineo = s.sk_grupo_sanguineo
JOIN dim_tipo_produto tp   ON tp.sk_tipo_produto = s.sk_tipo_produto
JOIN dim_grupo_sanguineo g ON g.sk_grupo_sanguineo = s.sk_grupo_sanguineo
ORDER BY dias_cobertura;
