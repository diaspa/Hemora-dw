-- Star 4: Pedidos — tabelas Gold (SQL Server)
-- PROPOSTA
-- Corre depois de star1-gold-ddl.sql (dim_data, dim_grupo_sanguineo),
-- star2-gold-ddl.sql (dim_tipo_produto) e star3-gold-ddl.sql (dim_local)

CREATE TABLE dim_estado_entrega (
  sk_estado_entrega  INT PRIMARY KEY,
  estado             VARCHAR(15) NOT NULL   -- 'por entregar', 'entregue' ou 'cancelada'
);

CREATE TABLE fact_pedido (
  sk_data_pedido      INT NOT NULL REFERENCES dim_data(sk_data),
  sk_data_entrega     INT NOT NULL REFERENCES dim_data(sk_data),   -- -1 = Ainda não entregue
  sk_tipo_produto     INT NOT NULL REFERENCES dim_tipo_produto(sk_tipo_produto),
  sk_grupo_sanguineo  INT NOT NULL REFERENCES dim_grupo_sanguineo(sk_grupo_sanguineo),
  sk_local            INT NOT NULL REFERENCES dim_local(sk_local),
  sk_estado_entrega   INT NOT NULL REFERENCES dim_estado_entrega(sk_estado_entrega),
  num_pedido          VARCHAR(20) NOT NULL,
  num_entrega         INT NOT NULL,
  qtd_pedida          INT NOT NULL CHECK (qtd_pedida >= 0),       -- só na 1.ª entrega; 0 nas seguintes
  qtd_a_entregar      INT NOT NULL CHECK (qtd_a_entregar >= 0),
  qtd_entregue        INT NOT NULL DEFAULT 0 CHECK (qtd_entregue >= 0),
  PRIMARY KEY (num_pedido, sk_tipo_produto, sk_grupo_sanguineo, num_entrega)  -- uma linha por entrega, evita duplicados
);

-- Linha "Ainda não entregue" da dim_data
INSERT INTO dim_data (sk_data, data, dia, dia_semana, mes, ano, fim_semana)
VALUES (-1, '9999-12-31', 0, 'Ainda não entregue', 'Ainda não entregue', 9999, 0);
