-- Gold: fact_gestao_pedidos, a tabela principal da cadeia do pedido.
--
-- Grão: uma linha é uma linha de pedido de um hospital, do momento em que o
--       pedido entra até à chegada ao hospital. 45 549 linhas.
--
-- Tipo: snapshot acumulado. A linha nasce quando o hospital faz o pedido, com os
--       marcos por preencher, e é reescrita a cada expedição até a linha fechar.
--
-- Construção: não lê das fontes. Une pelo id_linha o fact_pedido_hospital, o
--       fact_distribuicao_envio (agregado ao nível da linha, porque uma linha é
--       satisfeita por várias unidades) e o fact_chegada_hospital. Os dois
--       snapshots periódicos, de stock e de pedidos, não entram nesta linha:
--       cruzam-se com ela por drill-across pelas dimensões conformes, porque
--       têm grão diferente, o dia.
--
-- Mudança de grão: a distribuição acontece ao nível da unidade e a linha de
--       pedido pede vários sacos. As medidas da distribuição entram aqui
--       somadas ao nível da linha, e é por isso que unidades_entregues pode ser
--       menor do que qtd_pedida numa entrega parcial.
--
-- Corre depois de: 80 a 84, de 52 (linha 0 da dim_local) e de 26 (linha 0 da dim_data).

CREATE TABLE IF NOT EXISTS gold.fact_gestao_pedidos (
    -- marcos, todos papéis da mesma dim_data
    sk_data_pedido          INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_primeira_expedicao INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_ultima_expedicao   INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_chegada         INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_pedido          INT NOT NULL REFERENCES gold.dim_hora (sk_hora),

    sk_local                INT NOT NULL REFERENCES gold.dim_local (sk_local),  -- hospital
    sk_local_origem         INT NOT NULL REFERENCES gold.dim_local (sk_local),  -- centro; 0 se nada saiu
    sk_tipo_produto         INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo      INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_urgencia             INT NOT NULL REFERENCES gold.dim_urgencia (sk_urgencia),
    sk_estado_linha         INT NOT NULL REFERENCES gold.dim_estado_linha (sk_estado_linha),

    num_pedido              INT      NOT NULL,          -- degenerada
    num_linha               SMALLINT NOT NULL,          -- degenerada
    id_linha                INT      NOT NULL PRIMARY KEY,

    -- funil do pedido: 0 ou 1, aditivas
    qtd_linhas_pedido       INT NOT NULL DEFAULT 1 CHECK (qtd_linhas_pedido = 1),
    foi_expedida            INT NOT NULL CHECK (foi_expedida   IN (0, 1)),
    foi_satisfeita          INT NOT NULL CHECK (foi_satisfeita IN (0, 1)),
    foi_cancelada           INT NOT NULL CHECK (foi_cancelada  IN (0, 1)),

    -- quantidades, aditivas
    qtd_pedida              SMALLINT NOT NULL,
    unidades_entregues      SMALLINT NOT NULL,
    qtd_em_falta            SMALLINT NOT NULL,   -- pedida - entregues, nunca negativa
    num_expedicoes          SMALLINT NOT NULL,   -- quantas entregas parciais foram precisas

    -- tempos; vazios quando o marco não aconteceu
    horas_pedido_expedicao  NUMERIC(8,1),
    horas_pedido_chegada    NUMERIC(8,1),
    horas_em_transito       NUMERIC(6,1)
);

CREATE INDEX IF NOT EXISTS ix_gestao_pedidos_data ON gold.fact_gestao_pedidos (sk_data_pedido);
CREATE INDEX IF NOT EXISTS ix_gestao_pedidos_local ON gold.fact_gestao_pedidos (sk_local);
