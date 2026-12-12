-- Gold: fact_distribuicao_envio (passo 4a da cadeia do pedido: Envio).
-- Grão: uma linha é uma unidade expedida de um centro para um hospital,
--       dentro de uma expedição. 86 355 linhas, em 7 902 expedições.
-- Tipo: transacional.
-- Origem: sgi.expedicoes e sgi.expedicao_unidades.
-- Corre depois de: dim_data, dim_hora, dim_local, dim_tipo_produto, dim_grupo_sanguineo.

CREATE TABLE IF NOT EXISTS gold.fact_distribuicao_envio (
    sk_data_expedicao   INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_expedicao   INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_data_validade    INT NOT NULL REFERENCES gold.dim_data (sk_data),   -- papel 2
    sk_local_origem     INT NOT NULL REFERENCES gold.dim_local (sk_local), -- centro
    sk_local_destino    INT NOT NULL REFERENCES gold.dim_local (sk_local), -- hospital
    sk_tipo_produto     INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),

    cod_unidade         VARCHAR(16) NOT NULL UNIQUE,  -- degenerada: cada unidade sai uma vez
    num_expedicao       INT NOT NULL,                 -- degenerada
    num_pedido          INT NOT NULL,                 -- degenerada
    id_linha            INT NOT NULL,                 -- degenerada: linha que esta unidade satisfaz

    qtd_unidades        INT NOT NULL DEFAULT 1 CHECK (qtd_unidades = 1),
    dias_ate_expirar    SMALLINT NOT NULL,            -- validade - data de expedição
    horas_desde_pedido  NUMERIC(8,1) NOT NULL         -- pedido -> expedição
);

CREATE INDEX IF NOT EXISTS ix_distrib_envio_linha ON gold.fact_distribuicao_envio (id_linha);
