-- Gold: fact_dadiva, a tabela principal da cadeia.
--
-- Grão: uma linha é a visita completa de um dador a uma sessão de colheita,
--       do check-in ao check-out. 66 775 linhas, uma por atendimento.
--
-- Tipo: snapshot acumulado (accumulating snapshot). A linha nasce no check-in
--       com os marcos por preencher e é atualizada à medida que a visita avança.
--       O último marco, a receção no laboratório, só acontece no dia seguinte,
--       por isso a linha é mesmo reescrita depois de criada.
--
-- Construção: não lê das fontes. É montada a partir dos cinco factos de detalhe,
--       unidos pelo num_atendimento, que é a dimensão degenerada comum a todos.
--       Em Kimball isto chama-se tabela de factos consolidada: não substitui os
--       factos de detalhe, junta-os ao grão que eles já partilham para responder
--       de uma assentada às perguntas de funil e de tempos de ciclo.
--
-- Marcos que não se aplicam a uma linha (ex.: um dador reprovado na triagem nunca
--       tem data de colheita) apontam para as linhas especiais 0, "Não aplicável",
--       em vez de ficarem vazios.
--
-- Corre depois de: 30 a 35 (os cinco factos de detalhe) e de 26 (linha 0 da dim_data).

CREATE TABLE IF NOT EXISTS gold.fact_dadiva (
    -- os cinco marcos da visita, todos papéis da mesma dim_data
    sk_data_chegada           INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_chegada           INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_data_triagem           INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_colheita          INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_saida             INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_rececao           INT NOT NULL REFERENCES gold.dim_data (sk_data),

    sk_dador                  INT NOT NULL REFERENCES gold.dim_dador (sk_dador),
    sk_ponto_recolha          INT NOT NULL REFERENCES gold.dim_ponto_recolha (sk_ponto_recolha),
    sk_grupo_sanguineo        INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_resultado_triagem      INT NOT NULL REFERENCES gold.dim_resultado_triagem (sk_resultado_triagem),
    sk_estado_dadiva          INT NOT NULL REFERENCES gold.dim_estado_dadiva (sk_estado_dadiva),
    sk_conformidade           INT NOT NULL REFERENCES gold.dim_conformidade (sk_conformidade),
    sk_resultado_atendimento  INT NOT NULL REFERENCES gold.dim_resultado_atendimento (sk_resultado_atendimento),

    num_atendimento           BIGINT      NOT NULL PRIMARY KEY,  -- degenerada
    num_sessao                INT         NOT NULL,              -- degenerada
    num_dadiva                VARCHAR(12),                       -- degenerada; vazia sem colheita

    -- funil: cada medida é 0 ou 1 e soma-se em qualquer dimensão
    qtd_atendimentos          INT NOT NULL DEFAULT 1 CHECK (qtd_atendimentos = 1),
    passou_triagem            INT NOT NULL CHECK (passou_triagem   IN (0, 1)),
    deu_sangue                INT NOT NULL CHECK (deu_sangue       IN (0, 1)),
    dadiva_completa           INT NOT NULL CHECK (dadiva_completa  IN (0, 1)),
    saco_conforme             INT NOT NULL CHECK (saco_conforme    IN (0, 1)),

    -- produção
    volume_ml                 SMALLINT NOT NULL,   -- 0 quando não houve colheita

    -- tempos de ciclo entre marcos; vazios quando o marco não aconteceu
    min_chegada_triagem       NUMERIC(6,1),
    min_triagem_colheita      NUMERIC(6,1),
    min_colheita_saida        NUMERIC(6,1),
    min_visita_total          NUMERIC(6,1) NOT NULL,
    horas_colheita_rececao    NUMERIC(6,1)
);

CREATE INDEX IF NOT EXISTS ix_dadiva_data   ON gold.fact_dadiva (sk_data_chegada);
CREATE INDEX IF NOT EXISTS ix_dadiva_dador  ON gold.fact_dadiva (sk_dador);
