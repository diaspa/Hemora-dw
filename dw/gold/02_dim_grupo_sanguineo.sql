-- Gold: dimensão partilhada dim_grupo_sanguineo (uma linha por grupo).
-- Usa o hífen normal (O-), igual ao que a Silver vai produzir.

CREATE TABLE IF NOT EXISTS gold.dim_grupo_sanguineo (
    sk_grupo_sanguineo  INT PRIMARY KEY,
    grupo               VARCHAR(3) NOT NULL UNIQUE
);

INSERT INTO gold.dim_grupo_sanguineo (sk_grupo_sanguineo, grupo)
VALUES
    (1, 'O+'),
    (2, 'O-'),
    (3, 'A+'),
    (4, 'A-'),
    (5, 'B+'),
    (6, 'B-'),
    (7, 'AB+'),
    (8, 'AB-')
ON CONFLICT (sk_grupo_sanguineo) DO NOTHING;