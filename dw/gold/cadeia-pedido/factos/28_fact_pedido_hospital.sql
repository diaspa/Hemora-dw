-- Gold: fact_pedido_hospital (passo 1 da cadeia do pedido).
-- Grão: uma linha é uma linha de pedido feita por um hospital: um tipo de
--       produto e um grupo sanguíneo pedidos num pedido. 45 549 linhas,
--       repartidas por 8 056 pedidos.
-- Tipo: transacional. Regista o pedido no momento em que entra, e não muda.
-- Origem: sgph.pedidos e sgph.linhas_pedido.
--
-- Nota de conformidade: a fonte dos pedidos usa CE, PFC e CP; o laboratório usa
-- GV, PLAS e PLQ. A Silver faz a correspondência para que a dim_tipo_produto
-- seja mesmo a mesma dimensão nas três cadeias.
--
-- Corre depois de: dim_data, dim_hora, dim_local, dim_tipo_produto,
--                  dim_grupo_sanguineo, dim_urgencia.

CREATE TABLE IF NOT EXISTS gold.fact_pedido_hospital (
    sk_data_pedido      INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_pedido      INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_local            INT NOT NULL REFERENCES gold.dim_local (sk_local),   -- hospital
    sk_tipo_produto     INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_urgencia         INT NOT NULL REFERENCES gold.dim_urgencia (sk_urgencia),

    num_pedido          INT      NOT NULL,          -- degenerada
    num_linha           SMALLINT NOT NULL,          -- degenerada
    id_linha            INT      NOT NULL UNIQUE,   -- degenerada, chave da origem

    qtd_linhas_pedido   INT NOT NULL DEFAULT 1 CHECK (qtd_linhas_pedido = 1),
    qtd_pedida          SMALLINT NOT NULL           -- sacos pedidos nesta linha
);

CREATE INDEX IF NOT EXISTS ix_pedido_hosp_data ON gold.fact_pedido_hospital (sk_data_pedido);
