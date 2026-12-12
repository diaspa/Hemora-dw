-- Gold: fact_colheita (star 3 da cadeia).
-- Grão: uma linha é a colheita de sangue feita a um dador num atendimento,
--       numa sessão de colheita, num dia. Inclui as colheitas interrompidas.
-- Tipo: transacional.
-- Origem: sgdd.dadivas.
-- Corre depois de: dim_data, dim_hora, dim_dador, dim_grupo_sanguineo,
--                  dim_ponto_recolha, dim_estado_dadiva.

CREATE TABLE IF NOT EXISTS gold.fact_colheita (
    sk_data_colheita   INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_inicio     INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_dador           INT NOT NULL REFERENCES gold.dim_dador (sk_dador),
    sk_grupo_sanguineo INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_ponto_recolha   INT NOT NULL REFERENCES gold.dim_ponto_recolha (sk_ponto_recolha),
    sk_estado_dadiva   INT NOT NULL REFERENCES gold.dim_estado_dadiva (sk_estado_dadiva),

    num_dadiva         VARCHAR(12) NOT NULL UNIQUE,  -- dimensão degenerada (código de barras do saco)
    num_atendimento    BIGINT NOT NULL UNIQUE,       -- dimensão degenerada, liga à restante cadeia

    -- medidas aditivas
    qtd_colheitas        INT NOT NULL DEFAULT 1 CHECK (qtd_colheitas = 1),
    volume_ml          SMALLINT NOT NULL,
    duracao_min        NUMERIC(4,1) NOT NULL,
    dadiva_completa    INT NOT NULL CHECK (dadiva_completa IN (0, 1)),
    volume_em_falta_ml SMALLINT NOT NULL              -- 450 - volume_ml, nunca negativo
);

CREATE INDEX IF NOT EXISTS ix_colheita_data ON gold.fact_colheita (sk_data_colheita);
