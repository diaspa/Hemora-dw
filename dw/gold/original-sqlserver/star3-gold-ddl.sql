-- Star 3: Stock diário — tabelas Gold (SQL Server)
-- PROPOSTA
-- Corre depois de star1-gold-ddl.sql (dim_data, dim_grupo_sanguineo)
-- e de star2-gold-ddl.sql (dim_tipo_produto)

CREATE TABLE dim_local (
  sk_local    INT PRIMARY KEY,
  nome        VARCHAR(100) NOT NULL,
  tipo_local  VARCHAR(15) NOT NULL,   -- 'stock central' ou 'hospital'
  localidade  VARCHAR(100) NOT NULL
);

CREATE TABLE fact_stock_diario (
  sk_data             INT NOT NULL REFERENCES dim_data(sk_data),
  sk_data_validade    INT NOT NULL REFERENCES dim_data(sk_data),
  sk_tipo_produto     INT NOT NULL REFERENCES dim_tipo_produto(sk_tipo_produto),
  sk_grupo_sanguineo  INT NOT NULL REFERENCES dim_grupo_sanguineo(sk_grupo_sanguineo),
  sk_local            INT NOT NULL REFERENCES dim_local(sk_local),
  qtd_sacos_stock     INT NOT NULL CHECK (qtd_sacos_stock >= 0),
  sacos_expedidos     INT NOT NULL DEFAULT 0,
  sacos_expirados     INT NOT NULL DEFAULT 0,
  PRIMARY KEY (sk_data, sk_data_validade, sk_tipo_produto, sk_grupo_sanguineo, sk_local)  -- uma linha por combinação, evita duplicados
);
