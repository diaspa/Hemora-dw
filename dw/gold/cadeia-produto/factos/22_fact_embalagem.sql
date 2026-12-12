-- Gold: fact_embalagem (passo 5 da cadeia do produto).
-- Grão: uma linha é uma unidade embalada e libertada da quarentena.
--       123 295 linhas, as unidades que saíram com estado LIBERADA.
-- Tipo: transacional.
-- Origem: sil.unidades (data_liberacao).
--
-- PRESSUPOSTO: nenhuma fonte regista a embalagem em separado. Assume-se que a
-- unidade é embalada no momento em que é libertada da quarentena, que é o último
-- instante registado no laboratório antes de entrar em stock. As 1 494 unidades
-- rejeitadas e as 222 que ficaram em quarentena não têm linha aqui.
--
-- Corre depois de: dim_data, dim_hora, dim_tipo_produto, dim_grupo_sanguineo, dim_estado_unidade.

CREATE TABLE IF NOT EXISTS gold.fact_embalagem (
    sk_data_liberacao    INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_liberacao    INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_data_producao     INT NOT NULL REFERENCES gold.dim_data (sk_data),   -- papel 2
    sk_tipo_produto      INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo   INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_estado_unidade    INT NOT NULL REFERENCES gold.dim_estado_unidade (sk_estado_unidade),

    cod_unidade          VARCHAR(16) NOT NULL UNIQUE,  -- degenerada

    qtd_embalagens       INT NOT NULL DEFAULT 1 CHECK (qtd_embalagens = 1),
    horas_em_quarentena  NUMERIC(6,1) NOT NULL         -- produção -> libertação
);
