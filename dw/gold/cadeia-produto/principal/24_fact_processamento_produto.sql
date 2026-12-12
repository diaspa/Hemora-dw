-- Gold: fact_processamento_produto, a tabela principal da cadeia do produto.
--
-- Grão: uma linha é uma unidade de componente, do envio do saco até ao registo
--       em stock. 125 011 linhas, uma por unidade produzida.
--
-- Tipo: snapshot acumulado. A linha nasce na repartição e é reescrita quando a
--       unidade é libertada e quando entra em stock, dias depois.
--
-- Construção: não lê das fontes. Une os seis factos de detalhe pelo cod_unidade,
--       e os três primeiros (envio, chegada, análise) pelo num_dadiva da unidade.
--       É uma tabela de factos consolidada, não uma agregada: mantém o grão mais
--       fino da cadeia, o da unidade.
--
-- Mudança de grão: os passos 1 a 3 acontecem ao nível da dádiva e os passos 4 a 6
--       ao nível da unidade. As medidas dos três primeiros são herdadas da dádiva
--       de origem. Nas plaquetas, que vêm de um pool de 4 dádivas, não há dádiva
--       de origem única: num_dadiva fica vazio, os marcos de envio, chegada e
--       análise apontam para a linha 0 da dim_data, "Não aplicável", e
--       dadivas_origem vale 4.
--
-- Corre depois de: 60 a 65, de 52 (linha 0 da dim_local) e de 26 (linha 0 da dim_data).

CREATE TABLE IF NOT EXISTS gold.fact_processamento_produto (
    -- os marcos da cadeia, todos papéis da mesma dim_data
    sk_data_colheita        INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_envio           INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_chegada         INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_analise         INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_producao        INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_liberacao       INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_entrada_stock   INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_validade        INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_producao        INT NOT NULL REFERENCES gold.dim_hora (sk_hora),

    sk_tipo_produto         INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo      INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_ponto_recolha        INT NOT NULL REFERENCES gold.dim_ponto_recolha (sk_ponto_recolha),
    sk_local                INT NOT NULL REFERENCES gold.dim_local (sk_local),  -- 0 se nunca entrou
    sk_conformidade         INT NOT NULL REFERENCES gold.dim_conformidade (sk_conformidade),
    sk_estado_unidade       INT NOT NULL REFERENCES gold.dim_estado_unidade (sk_estado_unidade),

    cod_unidade             VARCHAR(16) NOT NULL PRIMARY KEY,  -- degenerada
    num_dadiva              VARCHAR(12),                       -- degenerada; vazia nas plaquetas

    -- funil do produto: todas 0 ou 1, todas aditivas
    qtd_unidades            INT NOT NULL DEFAULT 1 CHECK (qtd_unidades = 1),
    chegou_conforme         INT NOT NULL CHECK (chegou_conforme   IN (0, 1)),
    analise_aprovada        INT NOT NULL CHECK (analise_aprovada  IN (0, 1)),
    foi_liberada            INT NOT NULL CHECK (foi_liberada      IN (0, 1)),
    entrou_em_stock         INT NOT NULL CHECK (entrou_em_stock   IN (0, 1)),

    volume_ml               SMALLINT NOT NULL,
    dadivas_origem          SMALLINT NOT NULL,   -- 1 no GV e plasma, 4 nas plaquetas
    dias_validade           SMALLINT NOT NULL,

    -- tempos entre marcos; vazios quando o marco não se aplica
    horas_colheita_chegada  NUMERIC(6,1),
    horas_chegada_analise   NUMERIC(6,1),
    horas_analise_producao  NUMERIC(6,1),
    horas_producao_liberacao NUMERIC(6,1),
    horas_liberacao_stock   NUMERIC(6,1),
    horas_colheita_stock    NUMERIC(8,1)         -- tempo total da cadeia
);

CREATE INDEX IF NOT EXISTS ix_proc_produto_producao ON gold.fact_processamento_produto (sk_data_producao);
CREATE INDEX IF NOT EXISTS ix_proc_produto_dadiva   ON gold.fact_processamento_produto (num_dadiva);
