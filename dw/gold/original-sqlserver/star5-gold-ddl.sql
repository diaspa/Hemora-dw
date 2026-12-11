-- Star 5: Cobertura mensal — tabelas Gold (SQL Server)
-- PROPOSTA
-- Corre depois de star1-gold-ddl.sql (dim_data, dim_grupo_sanguineo)
-- e star2-gold-ddl.sql (dim_tipo_produto). Não cria dimensões novas.

CREATE TABLE fact_cobertura_mensal (
  sk_data             INT NOT NULL REFERENCES dim_data(sk_data),   -- dia 1 do mês (ex.: 20250301)
  sk_tipo_produto     INT NOT NULL REFERENCES dim_tipo_produto(sk_tipo_produto),
  sk_grupo_sanguineo  INT NOT NULL REFERENCES dim_grupo_sanguineo(sk_grupo_sanguineo),
  sacos_aprovados     INT NOT NULL DEFAULT 0 CHECK (sacos_aprovados >= 0),
  sacos_rejeitados    INT NOT NULL DEFAULT 0 CHECK (sacos_rejeitados >= 0),
  qtd_pedida          INT NOT NULL DEFAULT 0 CHECK (qtd_pedida >= 0),
  PRIMARY KEY (sk_data, sk_tipo_produto, sk_grupo_sanguineo)   -- uma linha por mês, produto e grupo
);
