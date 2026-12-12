-- Gold: dimensão dim_ponto_recolha (uma linha por posto fixo ou sessão móvel).
-- Usada só pelo star Atendimentos.
-- Enche-se mais tarde a partir da Silver.

CREATE TABLE IF NOT EXISTS gold.dim_ponto_recolha (
    sk_ponto_recolha  INT PRIMARY KEY,
    nome              VARCHAR(100) NOT NULL,
    tipo              VARCHAR(10) NOT NULL,   -- 'fixo' ou 'móvel'
    localidade        VARCHAR(100) NOT NULL
);
