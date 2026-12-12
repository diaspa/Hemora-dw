-- Gold: fact_suspensao (star 6 da cadeia da dádiva).
-- Grão: uma linha é uma suspensão de um dador.
-- Tipo: transacional com dois marcos de data (início e fim).
-- Origem: sgdd.suspensoes. 8 841 linhas, 8 231 temporárias e 610 definitivas.
-- Substitui o estado_elegibilidade que não entrou na dim_dador.
-- Corre depois de: dim_data, dim_dador, dim_motivo_suspensao.

CREATE TABLE IF NOT EXISTS gold.fact_suspensao (
    sk_data_inicio       INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_fim          INT NOT NULL REFERENCES gold.dim_data (sk_data),  -- 0 nas definitivas
    sk_dador             INT NOT NULL REFERENCES gold.dim_dador (sk_dador),
    sk_motivo_suspensao  INT NOT NULL REFERENCES gold.dim_motivo_suspensao (sk_motivo_suspensao),

    num_suspensao        INT    NOT NULL UNIQUE,  -- dimensão degenerada
    num_atendimento      BIGINT,                  -- degenerada; vazia quando vem do laboratório

    -- medidas aditivas
    qtd_suspensoes       INT NOT NULL DEFAULT 1 CHECK (qtd_suspensoes = 1),
    definitiva           INT NOT NULL CHECK (definitiva IN (0, 1)),
    dias_suspensao       INT                      -- vazio nas definitivas, que não acabam
);

CREATE INDEX IF NOT EXISTS ix_suspensao_data ON gold.fact_suspensao (sk_data_inicio);
