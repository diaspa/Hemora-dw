-- Gold: fact_analise (passo 3 da cadeia do produto).
-- Grão: uma linha é um teste de despiste feito ao sangue de uma dádiva.
--       281 575 linhas: 56 315 dádivas x 5 testes (ABO_RH, VIH, VHB, VHC, SIFILIS).
-- Tipo: transacional.
-- Origem: sil.analises.
--
-- Nota de qualidade: há 58 216 receções mas só 56 315 dádivas analisadas. A
-- diferença são sobretudo os sacos não conformes, rejeitados à chegada e nunca
-- testados. Ver docs/qualidade.md.
--
-- Corre depois de: dim_data, dim_hora, dim_teste, dim_profissional, dim_grupo_sanguineo.

CREATE TABLE IF NOT EXISTS gold.fact_analise (
    sk_data_resultado    INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_resultado    INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_teste             INT NOT NULL REFERENCES gold.dim_teste (sk_teste),
    sk_profissional      INT NOT NULL REFERENCES gold.dim_profissional (sk_profissional),
    sk_grupo_sanguineo   INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),

    num_analise          BIGINT      NOT NULL UNIQUE,  -- degenerada
    num_dadiva           VARCHAR(12) NOT NULL,         -- degenerada, 5 linhas por dádiva

    qtd_analises         INT NOT NULL DEFAULT 1 CHECK (qtd_analises = 1),
    reprovou             INT NOT NULL CHECK (reprovou IN (0, 1)),
    horas_desde_chegada  NUMERIC(6,1) NOT NULL
);

CREATE INDEX IF NOT EXISTS ix_analise_dadiva ON gold.fact_analise (num_dadiva);
