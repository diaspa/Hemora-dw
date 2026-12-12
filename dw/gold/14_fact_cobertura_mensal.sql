-- Gold: tabela de factos fact_cobertura_mensal (star 5: Cobertura mensal).
-- Agregado: uma linha por mês, tipo de produto e grupo sanguíneo.
-- Corre depois de 01, 02 e 03. Não cria dimensões novas.
-- A carga (a partir de fact_produto e fact_pedido) está em consultas/star5-consultas.sql.

CREATE TABLE IF NOT EXISTS gold.fact_cobertura_mensal (
    sk_data             INT NOT NULL REFERENCES gold.dim_data (sk_data),              -- dia 1 do mês (ex.: 20250301)
    sk_tipo_produto     INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sacos_aprovados     INT NOT NULL DEFAULT 0 CHECK (sacos_aprovados >= 0),
    sacos_rejeitados    INT NOT NULL DEFAULT 0 CHECK (sacos_rejeitados >= 0),
    qtd_pedida          INT NOT NULL DEFAULT 0 CHECK (qtd_pedida >= 0),
    -- uma linha por mês, produto e grupo
    PRIMARY KEY (sk_data, sk_tipo_produto, sk_grupo_sanguineo)
);
