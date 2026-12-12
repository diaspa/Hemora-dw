-- Gold: fact_envio (passo 1 da cadeia do produto).
-- Grão: uma linha é o envio do saco de uma dádiva, do posto de colheita para o
--       laboratório. 58 216 linhas, uma por dádiva.
-- Tipo: transacional.
--
-- PRESSUPOSTO: nenhuma fonte regista o instante do envio. Assume-se que o saco
-- sai no fim da sessão de colheita (sgdd.sessoes_colheita.hora_fim), que é como
-- funciona uma recolha móvel. Se o gerador vier a produzir uma guia de transporte,
-- esta medida passa a ser lida e deixa de ser derivada.
--
-- Corre depois de: dim_data, dim_hora, dim_grupo_sanguineo, dim_ponto_recolha.

CREATE TABLE IF NOT EXISTS gold.fact_envio (
    sk_data_envio       INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_envio       INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_data_colheita    INT NOT NULL REFERENCES gold.dim_data (sk_data),   -- papel 2
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_ponto_recolha    INT NOT NULL REFERENCES gold.dim_ponto_recolha (sk_ponto_recolha),

    num_dadiva          VARCHAR(12) NOT NULL UNIQUE,  -- degenerada
    num_sessao          INT         NOT NULL,         -- degenerada

    qtd_envios          INT NOT NULL DEFAULT 1 CHECK (qtd_envios = 1),
    volume_ml           SMALLINT NOT NULL,
    horas_desde_colheita NUMERIC(6,1) NOT NULL
);
