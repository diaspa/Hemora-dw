-- Gold: tabela de factos fact_pedido (star 4: Pedidos).
-- Snapshot acumulado: uma linha por entrega de uma linha de pedido.
-- Corre depois de 01, 02, 03, 04 e 09 (dimensões a que aponta).
-- A linha -1 "Ainda não entregue" da dim_data é criada em 01_dim_data.sql.

CREATE TABLE IF NOT EXISTS gold.fact_pedido (
    sk_data_pedido      INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_entrega     INT NOT NULL REFERENCES gold.dim_data (sk_data),              -- -1 = Ainda não entregue
    sk_tipo_produto     INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_local            INT NOT NULL REFERENCES gold.dim_local (sk_local),
    sk_estado_entrega   INT NOT NULL REFERENCES gold.dim_estado_entrega (sk_estado_entrega),
    num_pedido          VARCHAR(20) NOT NULL,
    num_entrega         INT NOT NULL,
    qtd_pedida          INT NOT NULL CHECK (qtd_pedida >= 0),                         -- só na 1.ª entrega; 0 nas seguintes
    qtd_a_entregar      INT NOT NULL CHECK (qtd_a_entregar >= 0),
    qtd_entregue        INT NOT NULL DEFAULT 0 CHECK (qtd_entregue >= 0),
    -- uma linha por entrega, evita duplicados
    PRIMARY KEY (num_pedido, sk_tipo_produto, sk_grupo_sanguineo, num_entrega)
);
