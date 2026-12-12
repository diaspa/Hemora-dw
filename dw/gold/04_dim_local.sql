-- Gold: dimensão partilhada dim_local (stock central do Hemora e hospitais).
-- Usada pelos stars Stock diário e Pedidos.
-- Enche-se mais tarde a partir da Silver.

CREATE TABLE IF NOT EXISTS gold.dim_local (
    sk_local    INT PRIMARY KEY,
    nome        VARCHAR(100) NOT NULL,
    tipo_local  VARCHAR(15) NOT NULL,   -- 'stock central' ou 'hospital'
    localidade  VARCHAR(100) NOT NULL
);
