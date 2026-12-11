-- Star 2: Produtos — tabelas Gold (SQL Server)
-- PROPOSTA
-- dim_data e dim_grupo_sanguineo já são criadas em star1-gold-ddl.sql (partilhadas)

CREATE TABLE dim_tipo_produto (
  sk_tipo_produto  INT PRIMARY KEY,
  tipo_produto     VARCHAR(30) NOT NULL,
  categoria        VARCHAR(15) NOT NULL   -- 'sangue total' ou 'componente'
);

CREATE TABLE dim_analise_resultado (
  sk_analise_resultado  INT PRIMARY KEY,
  resultado             VARCHAR(10) NOT NULL,   -- 'aprovado' ou 'rejeitado'
  motivo_rejeicao       VARCHAR(100)            -- vazio quando aprovado
);

CREATE TABLE fact_produto (
  sk_data               INT NOT NULL REFERENCES dim_data(sk_data),
  sk_data_validade      INT NOT NULL REFERENCES dim_data(sk_data),
  sk_tipo_produto       INT NOT NULL REFERENCES dim_tipo_produto(sk_tipo_produto),
  sk_grupo_sanguineo    INT NOT NULL REFERENCES dim_grupo_sanguineo(sk_grupo_sanguineo),
  sk_analise_resultado  INT NOT NULL REFERENCES dim_analise_resultado(sk_analise_resultado),
  cod_saco              VARCHAR(20) NOT NULL UNIQUE,  -- evita duplicados
  cod_dadiva            VARCHAR(20) NOT NULL,
  qtd_sacos             INT NOT NULL DEFAULT 1,
  saco_rejeitado        INT NOT NULL CHECK (saco_rejeitado IN (0, 1))
);
