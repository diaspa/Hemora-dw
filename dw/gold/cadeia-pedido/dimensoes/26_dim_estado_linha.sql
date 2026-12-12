-- Gold: dimensão junk dim_estado_linha.
-- Estado de uma linha de pedido hospitalar.

CREATE TABLE IF NOT EXISTS gold.dim_estado_linha (
    sk_estado_linha  INT PRIMARY KEY,
    estado           VARCHAR(14) NOT NULL,  -- PENDENTE, SATISFEITA, PARCIAL, NAO_SATISFEITA, CANCELADA
    fechada          BOOLEAN NOT NULL,      -- FALSE em PENDENTE e PARCIAL
    satisfeita       BOOLEAN NOT NULL
);

INSERT INTO gold.dim_estado_linha (sk_estado_linha, estado, fechada, satisfeita) VALUES
    (1, 'PENDENTE',       FALSE, FALSE),
    (2, 'SATISFEITA',     TRUE,  TRUE),
    (3, 'PARCIAL',        FALSE, FALSE),
    (4, 'NAO_SATISFEITA', TRUE,  FALSE),
    (5, 'CANCELADA',      TRUE,  FALSE)
ON CONFLICT (sk_estado_linha) DO NOTHING;
