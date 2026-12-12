-- Gold: tabela de factos fact_stock_diario (star 3: Stock diário).
-- Snapshot periódico: uma linha por tipo de produto, grupo, data de validade, local e dia.
-- Corre depois de 01, 02, 03 e 04 (dimensões a que aponta).

CREATE TABLE IF NOT EXISTS gold.fact_stock_diario (
    sk_data             INT NOT NULL REFERENCES gold.dim_data (sk_data),              -- dia da fotografia
    sk_data_validade    INT NOT NULL REFERENCES gold.dim_data (sk_data),              -- último dia de uso
    sk_tipo_produto     INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_local            INT NOT NULL REFERENCES gold.dim_local (sk_local),
    qtd_sacos_stock     INT NOT NULL CHECK (qtd_sacos_stock >= 0),                    -- semi-aditiva
    sacos_expedidos     INT NOT NULL DEFAULT 0,
    sacos_expirados     INT NOT NULL DEFAULT 0,
    -- uma linha por combinação, evita duplicados
    PRIMARY KEY (sk_data, sk_data_validade, sk_tipo_produto, sk_grupo_sanguineo, sk_local)
);
