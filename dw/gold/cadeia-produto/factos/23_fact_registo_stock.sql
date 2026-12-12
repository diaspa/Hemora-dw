-- Gold: fact_registo_stock (passo 6 da cadeia do produto).
-- Grão: uma linha é a entrada de uma unidade no stock de um centro.
--       123 295 linhas, batem certo com os movimentos de ENTRADA do inventário.
-- Tipo: transacional. Não confundir com o star de stock diário, que é um
--       snapshot periódico: este conta entradas, aquele fotografa existências.
-- Origem: sgi.unidades (data_entrada) e sgi.movimentos (tipo ENTRADA).
-- Corre depois de: dim_data, dim_hora, dim_tipo_produto, dim_grupo_sanguineo, dim_local.

CREATE TABLE IF NOT EXISTS gold.fact_registo_stock (
    sk_data_entrada      INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_entrada      INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_data_validade     INT NOT NULL REFERENCES gold.dim_data (sk_data),   -- papel 2
    sk_tipo_produto      INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo   INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_local             INT NOT NULL REFERENCES gold.dim_local (sk_local),

    cod_unidade          VARCHAR(16) NOT NULL UNIQUE,  -- degenerada

    qtd_entradas         INT NOT NULL DEFAULT 1 CHECK (qtd_entradas = 1),
    dias_ate_expirar     SMALLINT NOT NULL,            -- validade - data de entrada
    horas_desde_producao NUMERIC(6,1) NOT NULL
);

CREATE INDEX IF NOT EXISTS ix_registo_stock_data ON gold.fact_registo_stock (sk_data_entrada);
