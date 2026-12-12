-- Gold: dimensão partilhada dim_tipo_produto (uma linha por tipo de produto).
-- Usada pelos stars Produtos, Stock diário, Pedidos e Cobertura mensal.
-- Enche-se mais tarde a partir da Silver.

CREATE TABLE IF NOT EXISTS gold.dim_tipo_produto (
    sk_tipo_produto  INT PRIMARY KEY,
    tipo_produto     VARCHAR(30) NOT NULL,
    categoria        VARCHAR(15) NOT NULL   -- 'sangue total' ou 'componente'
);
