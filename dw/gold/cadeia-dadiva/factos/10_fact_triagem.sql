-- Gold: fact_triagem (star 2 da cadeia da dádiva).
-- Grão: uma linha é a triagem clínica feita a um dador num atendimento.
-- Tipo: transacional.
-- Origem: sgdd.triagens, com o tempo de espera calculado contra atendimentos.data_hora_chegada.
-- Corre depois de: dim_data, dim_hora, dim_dador,
--                  dim_ponto_recolha, dim_profissional, dim_resultado_triagem.

CREATE TABLE IF NOT EXISTS gold.fact_triagem (
    sk_data_triagem       INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_triagem       INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_dador              INT NOT NULL REFERENCES gold.dim_dador (sk_dador),
    sk_ponto_recolha      INT NOT NULL REFERENCES gold.dim_ponto_recolha (sk_ponto_recolha),
    sk_profissional       INT NOT NULL REFERENCES gold.dim_profissional (sk_profissional),
    sk_resultado_triagem  INT NOT NULL REFERENCES gold.dim_resultado_triagem (sk_resultado_triagem),

    num_atendimento       BIGINT NOT NULL UNIQUE,   -- dimensão degenerada

    -- medidas aditivas
    qtd_triagens          INT NOT NULL DEFAULT 1 CHECK (qtd_triagens = 1),
    apto                  INT NOT NULL CHECK (apto IN (0, 1)),
    tempo_espera_min      NUMERIC(6,1) NOT NULL,    -- chegada -> triagem

    -- medidas não aditivas: nunca se somam, só se faz média ao nível pedido
    peso_kg               NUMERIC(5,1),
    hemoglobina_g_dl      NUMERIC(4,1) NOT NULL,
    tensao_sistolica      SMALLINT NOT NULL,
    tensao_diastolica     SMALLINT NOT NULL
);

CREATE INDEX IF NOT EXISTS ix_triagem_data ON gold.fact_triagem (sk_data_triagem);
