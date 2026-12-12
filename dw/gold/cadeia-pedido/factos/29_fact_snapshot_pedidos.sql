-- Gold: fact_snapshot_pedidos (passo 2 da cadeia do pedido).
-- Grão: uma linha é uma linha de pedido ainda por satisfazer, num dia.
-- Tipo: snapshot periódico. Todos os dias fotografa-se a carteira de pedidos em
--       aberto, haja ou não movimento. É o par do snapshot de stock: um diz o
--       que há, o outro diz o que está prometido.
-- Origem: derivada de fact_pedido_hospital e das expedições já feitas.
--
-- Medida semi-aditiva: qtd_por_satisfazer soma-se por hospital, produto e grupo,
-- mas NÃO se soma ao longo do tempo. Somar os dias dava a mesma linha contada
-- muitas vezes. Ao longo do tempo usa-se o último dia, ou a média.
--
-- Corre depois de: dim_data, dim_local, dim_tipo_produto, dim_grupo_sanguineo,
--                  dim_urgencia, dim_estado_linha.

CREATE TABLE IF NOT EXISTS gold.fact_snapshot_pedidos (
    sk_data             INT NOT NULL REFERENCES gold.dim_data (sk_data),      -- dia da fotografia
    sk_data_pedido      INT NOT NULL REFERENCES gold.dim_data (sk_data),      -- papel 2
    sk_local            INT NOT NULL REFERENCES gold.dim_local (sk_local),
    sk_tipo_produto     INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_urgencia         INT NOT NULL REFERENCES gold.dim_urgencia (sk_urgencia),
    sk_estado_linha     INT NOT NULL REFERENCES gold.dim_estado_linha (sk_estado_linha),

    num_pedido          INT      NOT NULL,   -- degenerada
    id_linha            INT      NOT NULL,   -- degenerada

    qtd_pedida          SMALLINT NOT NULL,
    qtd_ja_entregue     SMALLINT NOT NULL,
    qtd_por_satisfazer  SMALLINT NOT NULL,   -- semi-aditiva: não somar no tempo
    dias_em_espera      SMALLINT NOT NULL,   -- dia da fotografia - dia do pedido

    PRIMARY KEY (sk_data, id_linha)
);
