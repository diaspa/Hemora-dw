-- Gold: fact_check_in (star 1 da cadeia da dádiva).
-- Grão: uma linha é a chegada de um dador a uma sessão de colheita.
-- Tipo: transacional, sem medidas próprias (tabela de factos sem factos).
-- Origem: sgdd.atendimentos (data_hora_chegada).
-- Corre depois de: dim_data, dim_hora, dim_dador, dim_ponto_recolha.

CREATE TABLE IF NOT EXISTS gold.fact_check_in (
    sk_data_chegada     INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_chegada     INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_dador            INT NOT NULL REFERENCES gold.dim_dador (sk_dador),
    sk_ponto_recolha    INT NOT NULL REFERENCES gold.dim_ponto_recolha (sk_ponto_recolha),

    num_atendimento     BIGINT NOT NULL UNIQUE,   -- dimensão degenerada, evita duplicados na carga
    num_sessao          INT    NOT NULL,          -- dimensão degenerada

    qtd_check_ins       INT NOT NULL DEFAULT 1 CHECK (qtd_check_ins = 1)
);

CREATE INDEX IF NOT EXISTS ix_check_in_data ON gold.fact_check_in (sk_data_chegada);
