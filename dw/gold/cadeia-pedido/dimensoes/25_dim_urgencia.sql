-- Gold: dimensão dim_urgencia.
-- Origem: sgph.pedidos.urgencia, que vem como 1, 2 ou 3.
-- Transforma um código sem significado num atributo legível.

CREATE TABLE IF NOT EXISTS gold.dim_urgencia (
    sk_urgencia  INT PRIMARY KEY,
    nivel        SMALLINT NOT NULL,
    descricao    VARCHAR(12) NOT NULL,
    prioritario  BOOLEAN NOT NULL
);

INSERT INTO gold.dim_urgencia (sk_urgencia, nivel, descricao, prioritario) VALUES
    (1, 1, 'rotina',    FALSE),
    (2, 2, 'urgente',   TRUE),
    (3, 3, 'emergente', TRUE)
ON CONFLICT (sk_urgencia) DO NOTHING;
