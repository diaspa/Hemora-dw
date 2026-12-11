-- Star 5: Cobertura mensal — carga e consulta à questão 7 (SQL Server)
-- PROPOSTA, não testada

-- Carga: drill-across entre os stars produtos e pedidos.
-- Cada star é somado sozinho por mês, produto e grupo; só depois se juntam os totais.
-- (sk_data / 100) * 100 + 1 transforma qualquer dia no dia 1 do mês: 20250314 → 20250301.
INSERT INTO fact_cobertura_mensal
  (sk_data, sk_tipo_produto, sk_grupo_sanguineo, sacos_aprovados, sacos_rejeitados, qtd_pedida)
SELECT COALESCE(pr.sk_mes, pe.sk_mes),
       COALESCE(pr.sk_tipo_produto, pe.sk_tipo_produto),
       COALESCE(pr.sk_grupo_sanguineo, pe.sk_grupo_sanguineo),
       COALESCE(pr.aprovados, 0),
       COALESCE(pr.rejeitados, 0),
       COALESCE(pe.pedidos, 0)
FROM (
  SELECT (sk_data / 100) * 100 + 1 AS sk_mes, sk_tipo_produto, sk_grupo_sanguineo,
         SUM(qtd_sacos) - SUM(saco_rejeitado) AS aprovados,
         SUM(saco_rejeitado)                  AS rejeitados
  FROM fact_produto
  GROUP BY (sk_data / 100) * 100 + 1, sk_tipo_produto, sk_grupo_sanguineo
) pr
FULL OUTER JOIN (
  SELECT (sk_data_pedido / 100) * 100 + 1 AS sk_mes, sk_tipo_produto, sk_grupo_sanguineo,
         SUM(qtd_pedida) AS pedidos
  FROM fact_pedido
  GROUP BY (sk_data_pedido / 100) * 100 + 1, sk_tipo_produto, sk_grupo_sanguineo
) pe
  ON  pe.sk_mes = pr.sk_mes
  AND pe.sk_tipo_produto = pr.sk_tipo_produto
  AND pe.sk_grupo_sanguineo = pr.sk_grupo_sanguineo;

-- Questão 7. Em que meses há menos produção e mais pedidos, por tipo de produto e grupo?
SELECT d.ano, d.mes, tp.tipo_produto, g.grupo,
       f.sacos_aprovados, f.sacos_rejeitados, f.qtd_pedida,
       CAST(f.sacos_aprovados AS DECIMAL(10,4)) / NULLIF(f.qtd_pedida, 0) AS racio_cobertura
FROM fact_cobertura_mensal f
JOIN dim_data d             ON d.sk_data = f.sk_data
JOIN dim_tipo_produto tp    ON tp.sk_tipo_produto = f.sk_tipo_produto
JOIN dim_grupo_sanguineo g  ON g.sk_grupo_sanguineo = f.sk_grupo_sanguineo
ORDER BY racio_cobertura;
