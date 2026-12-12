-- Gold: fact_atualizacao_stock (passo 4b da cadeia do pedido: Atualizar stock).
-- Grão: uma linha é um movimento de stock de uma unidade num centro.
--       238 415 linhas: 123 295 entradas, 86 355 expedições, 25 730 envios para
--       a indústria, 2 959 expirações e 76 descartes.
-- Tipo: transacional.
--
-- Não confundir com o star de stock diário, que é um snapshot periódico: este
-- conta os movimentos que mexem no stock, aquele fotografa o que lá está. Ter os
-- dois é de propósito: o snapshot responde depressa a "quanto há", os movimentos
-- respondem a "porque é que mudou".
--
-- Origem: sgi.movimentos.
-- Corre depois de: dim_data, dim_hora, dim_local, dim_tipo_produto,
--                  dim_grupo_sanguineo, dim_tipo_movimento.

CREATE TABLE IF NOT EXISTS gold.fact_atualizacao_stock (
    sk_data_movimento   INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_movimento   INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_local            INT NOT NULL REFERENCES gold.dim_local (sk_local),
    sk_tipo_produto     INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_tipo_movimento   INT NOT NULL REFERENCES gold.dim_tipo_movimento (sk_tipo_movimento),

    num_movimento       BIGINT      NOT NULL UNIQUE,  -- degenerada
    cod_unidade         VARCHAR(16) NOT NULL,         -- degenerada
    num_expedicao       INT,                          -- degenerada; só nas expedições

    qtd_movimentos      INT NOT NULL DEFAULT 1 CHECK (qtd_movimentos = 1),
    delta_unidades      SMALLINT NOT NULL CHECK (delta_unidades IN (-1, 1)),  -- +1 entra, -1 sai
    desperdicio         INT NOT NULL CHECK (desperdicio IN (0, 1))            -- expirou ou foi descartada
);

CREATE INDEX IF NOT EXISTS ix_atualizacao_stock_data ON gold.fact_atualizacao_stock (sk_data_movimento);
