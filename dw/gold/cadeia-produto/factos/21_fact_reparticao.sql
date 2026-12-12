-- Gold: fact_reparticao (passo 4 da cadeia do produto).
-- Grão: uma linha é uma unidade de componente produzida a partir de uma dádiva,
--       ou, nas plaquetas, a partir de um pool de 4 dádivas.
--       125 011 linhas: 56 421 GV, 56 421 plasma, 12 169 pools de plaquetas.
-- Tipo: transacional.
-- Origem: sil.unidades (data_producao) e sil.pool_plaquetas.
--
-- AQUI MUDA O GRÃO DA CADEIA. Os passos 1 a 3 contam dádivas; a partir daqui
-- contam-se unidades de componente. Uma dádiva dá 2 unidades (GV e plasma) e
-- 4 dádivas juntas dão 1 pool de plaquetas. É por isso que a tabela consolidada
-- tem de ser ao grão da unidade e não ao grão da dádiva.
--
-- Corre depois de: dim_data, dim_hora, dim_tipo_produto, dim_grupo_sanguineo.

CREATE TABLE IF NOT EXISTS gold.fact_reparticao (
    sk_data_producao     INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_producao     INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_data_colheita     INT NOT NULL REFERENCES gold.dim_data (sk_data),   -- papel 2
    sk_data_validade     INT NOT NULL REFERENCES gold.dim_data (sk_data),   -- papel 3
    sk_tipo_produto      INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo   INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),

    cod_unidade          VARCHAR(16) NOT NULL UNIQUE,  -- degenerada
    num_dadiva           VARCHAR(12),                  -- degenerada; vazia nas plaquetas

    qtd_unidades         INT NOT NULL DEFAULT 1 CHECK (qtd_unidades = 1),
    volume_ml            SMALLINT NOT NULL,
    dadivas_origem       SMALLINT NOT NULL,            -- 1 no GV e plasma, 4 nas plaquetas
    dias_validade        SMALLINT NOT NULL,            -- 42 GV, 365 plasma, 5 plaquetas
    horas_desde_chegada  NUMERIC(6,1)                  -- vazia nas plaquetas, que têm 4 chegadas
);

CREATE INDEX IF NOT EXISTS ix_reparticao_data ON gold.fact_reparticao (sk_data_producao);
