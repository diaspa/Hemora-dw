-- Gold: tabela de factos fact_produto (star 2: Produtos).
-- Uma linha por saco produzido no laboratório, com o resultado da análise.
-- Corre depois de 01, 02, 03 e 08 (dimensões a que aponta).

CREATE TABLE IF NOT EXISTS gold.fact_produto (
    sk_data               INT NOT NULL REFERENCES gold.dim_data (sk_data),              -- dia de produção
    sk_data_validade      INT NOT NULL REFERENCES gold.dim_data (sk_data),              -- último dia de uso
    sk_tipo_produto       INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo    INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_analise_resultado  INT NOT NULL REFERENCES gold.dim_analise_resultado (sk_analise_resultado),
    cod_saco              VARCHAR(20) NOT NULL UNIQUE,                                  -- evita duplicados
    cod_dadiva            VARCHAR(20) NOT NULL,
    qtd_sacos             INT NOT NULL DEFAULT 1,
    saco_rejeitado        INT NOT NULL CHECK (saco_rejeitado IN (0, 1))                 -- 1 = rejeitado
);
