-- Gold: fact_check_out (star 5 da cadeia da dádiva).
-- Grão: uma linha é a saída de um dador no fim do atendimento.
-- Tipo: transacional. É o marco que fecha a visita e dá a sua duração total.
-- Origem: sgdd.atendimentos (updated_at = instante em que o atendimento fechou).
-- Corre depois de: dim_data, dim_hora, dim_dador,
--                  dim_ponto_recolha, dim_resultado_atendimento.

CREATE TABLE IF NOT EXISTS gold.fact_check_out (
    sk_data_saida             INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_saida             INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_dador                  INT NOT NULL REFERENCES gold.dim_dador (sk_dador),
    sk_ponto_recolha          INT NOT NULL REFERENCES gold.dim_ponto_recolha (sk_ponto_recolha),
    sk_resultado_atendimento  INT NOT NULL REFERENCES gold.dim_resultado_atendimento (sk_resultado_atendimento),

    num_atendimento           BIGINT NOT NULL UNIQUE,  -- dimensão degenerada

    -- medidas aditivas
    qtd_check_outs            INT NOT NULL DEFAULT 1 CHECK (qtd_check_outs = 1),
    duracao_visita_min        NUMERIC(6,1) NOT NULL    -- chegada -> saída
);

CREATE INDEX IF NOT EXISTS ix_check_out_data ON gold.fact_check_out (sk_data_saida);
