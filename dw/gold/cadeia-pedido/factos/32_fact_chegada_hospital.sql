-- Gold: fact_chegada_hospital (passo 4c da cadeia do pedido: Chegada).
-- Grão: uma linha é a chegada de uma expedição a um hospital. 7 902 linhas.
-- Tipo: transacional.
--
-- PRESSUPOSTO: nenhuma fonte regista a chegada ao hospital. O sistema de
-- inventário fica-se pela expedição e o dos pedidos só muda o estado da linha.
-- Assume-se o prazo de transporte combinado: no próprio dia nas urgentes e
-- emergentes, no dia seguinte nas de rotina. Se o gerador vier a produzir uma
-- confirmação de entrega, a medida passa a ser lida e deixa de ser derivada.
-- Esta é a maior fragilidade da cadeia do pedido e tem de ser dita na defesa.
--
-- Corre depois de: dim_data, dim_hora, dim_local, dim_urgencia.

CREATE TABLE IF NOT EXISTS gold.fact_chegada_hospital (
    sk_data_chegada     INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_chegada     INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_data_expedicao   INT NOT NULL REFERENCES gold.dim_data (sk_data),   -- papel 2
    sk_local_origem     INT NOT NULL REFERENCES gold.dim_local (sk_local),
    sk_local_destino    INT NOT NULL REFERENCES gold.dim_local (sk_local),
    sk_urgencia         INT NOT NULL REFERENCES gold.dim_urgencia (sk_urgencia),

    num_expedicao       INT NOT NULL UNIQUE,  -- degenerada
    num_pedido          INT NOT NULL,         -- degenerada

    qtd_chegadas        INT NOT NULL DEFAULT 1 CHECK (qtd_chegadas = 1),
    unidades_entregues  SMALLINT NOT NULL,
    horas_em_transito   NUMERIC(6,1) NOT NULL  -- expedição -> chegada (derivada, ver pressuposto)
);
