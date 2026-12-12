-- Gold: tabela de factos fact_atendimento (star 1: Atendimentos).
-- Uma linha por atendimento de um dador num ponto de recolha, num dia, com ou sem dádiva.
-- Corre depois de 01, 02, 05, 06 e 07 (dimensões a que aponta).

CREATE TABLE IF NOT EXISTS gold.fact_atendimento (
    sk_data             INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_dador            INT NOT NULL REFERENCES gold.dim_dador (sk_dador),
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_ponto_recolha    INT NOT NULL REFERENCES gold.dim_ponto_recolha (sk_ponto_recolha),
    sk_triagem          INT NOT NULL REFERENCES gold.dim_triagem (sk_triagem),
    num_atendimento     VARCHAR(20) NOT NULL UNIQUE,                        -- evita duplicados
    qtd_atendimentos    INT NOT NULL DEFAULT 1,
    dadiva_efetuada     INT NOT NULL CHECK (dadiva_efetuada IN (0, 1))      -- 1 = houve colheita
);
