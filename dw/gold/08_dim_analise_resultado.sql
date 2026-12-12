-- Gold: dimensão dim_analise_resultado (uma linha por resultado e motivo de rejeição).
-- Usada só pelo star Produtos.
-- Enche-se mais tarde a partir da Silver.

CREATE TABLE IF NOT EXISTS gold.dim_analise_resultado (
    sk_analise_resultado  INT PRIMARY KEY,
    resultado             VARCHAR(10) NOT NULL,   -- 'aprovado' ou 'rejeitado'
    motivo_rejeicao       VARCHAR(100)            -- vazio quando é 'aprovado'
);
