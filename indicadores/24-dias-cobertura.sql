-- Dias de cobertura por produto e grupo = stock médio diário / procura média diária
-- Separa por produto de propósito: juntá-los esconde a rutura, porque o plasma
-- é mais de metade do stock e quase ninguém o pede.
WITH stock_do_dia AS (
    SELECT sk_data, sk_tipo_produto, sk_grupo_sanguineo, sum(qtd_sacos_stock) AS stock
    FROM gold.fact_stock_diario
    GROUP BY sk_data, sk_tipo_produto, sk_grupo_sanguineo
),
stock AS (
    SELECT sk_tipo_produto, sk_grupo_sanguineo, avg(stock) AS stock_medio, count(*) AS dias
    FROM stock_do_dia
    GROUP BY sk_tipo_produto, sk_grupo_sanguineo
),
procura AS (
    SELECT sk_tipo_produto, sk_grupo_sanguineo, sum(qtd_pedida) AS pedidas
    FROM gold.fact_gestao_pedidos
    GROUP BY sk_tipo_produto, sk_grupo_sanguineo
)
SELECT tp.tipo_produto,
       g.grupo,
       round(s.stock_medio::numeric, 0)                                  AS stock_medio,
       round(p.pedidas / s.dias::numeric, 1)                             AS procura_dia,
       round(s.stock_medio::numeric / (p.pedidas / s.dias::numeric), 1)  AS dias_cobertura
FROM stock s
JOIN procura p                   ON p.sk_tipo_produto = s.sk_tipo_produto
                                AND p.sk_grupo_sanguineo = s.sk_grupo_sanguineo
JOIN gold.dim_tipo_produto tp    ON tp.sk_tipo_produto = s.sk_tipo_produto
JOIN gold.dim_grupo_sanguineo g  ON g.sk_grupo_sanguineo = s.sk_grupo_sanguineo
ORDER BY tp.tipo_produto, dias_cobertura;
