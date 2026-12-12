-- Gold: dimensão junk dim_triagem (uma linha por combinação de resultado, motivo e tipo).
-- Usada só pelo star Atendimentos.
-- Enche-se mais tarde a partir da Silver.

CREATE TABLE IF NOT EXISTS gold.dim_triagem (
    sk_triagem       INT PRIMARY KEY,
    resultado        VARCHAR(10) NOT NULL,   -- 'apto' ou 'não apto'
    motivo_nao_apto  VARCHAR(100),           -- vazio quando é 'apto'
    tipo             VARCHAR(15) NOT NULL    -- 'agendado' ou 'espontâneo'
);
