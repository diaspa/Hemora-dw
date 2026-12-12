-- Gold: fact_chegada (passo 2 da cadeia do produto).
-- Substitui o antigo fact_envio_rececao, que juntava envio e chegada.
-- Grão: uma linha é a chegada ao laboratório do saco de uma dádiva.
--       58 216 linhas.
-- Tipo: transacional.
-- Origem: sil.rececoes, cruzada com sgdd.dadivas.
-- Não tem dim_dador de propósito: a partir daqui o sangue é anónimo.
-- Corre depois de: dim_data, dim_hora, dim_grupo_sanguineo, dim_ponto_recolha, dim_conformidade.

CREATE TABLE IF NOT EXISTS gold.fact_chegada (
    sk_data_chegada     INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_chegada     INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_data_colheita    INT NOT NULL REFERENCES gold.dim_data (sk_data),   -- papel 2
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_ponto_recolha    INT NOT NULL REFERENCES gold.dim_ponto_recolha (sk_ponto_recolha),
    sk_conformidade     INT NOT NULL REFERENCES gold.dim_conformidade (sk_conformidade),

    num_dadiva          VARCHAR(12) NOT NULL UNIQUE,  -- degenerada

    qtd_chegadas        INT NOT NULL DEFAULT 1 CHECK (qtd_chegadas = 1),
    volume_colhido_ml   SMALLINT NOT NULL,
    volume_recebido_ml  SMALLINT NOT NULL,
    volume_perdido_ml   SMALLINT NOT NULL,
    conforme            INT NOT NULL CHECK (conforme IN (0, 1)),
    horas_transporte    NUMERIC(6,1) NOT NULL
);
