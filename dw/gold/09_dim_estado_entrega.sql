-- Gold: dimensão dim_estado_entrega (uma linha por estado de uma entrega).
-- Usada só pelo star Pedidos.
-- Os 3 estados são fixos e conhecidos, por isso entram já aqui.

CREATE TABLE IF NOT EXISTS gold.dim_estado_entrega (
    sk_estado_entrega  INT PRIMARY KEY,
    estado             VARCHAR(15) NOT NULL   -- 'por entregar', 'entregue' ou 'cancelada'
);

INSERT INTO gold.dim_estado_entrega (sk_estado_entrega, estado)
VALUES
    (1, 'por entregar'),
    (2, 'entregue'),
    (3, 'cancelada')
ON CONFLICT (sk_estado_entrega) DO NOTHING;
