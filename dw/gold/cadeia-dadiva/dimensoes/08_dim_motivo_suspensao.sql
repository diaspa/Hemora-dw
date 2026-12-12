-- Gold: dimensão junk dim_motivo_suspensao.
-- Combinação de tipo de suspensão e motivo clínico.

CREATE TABLE IF NOT EXISTS gold.dim_motivo_suspensao (
    sk_motivo_suspensao  INT PRIMARY KEY,
    tipo                 VARCHAR(10) NOT NULL,  -- TEMPORARIA ou DEFINITIVA
    motivo               VARCHAR(60) NOT NULL
);
