-- Gold: dimensão conforme dim_hora (uma linha por hora do dia).
-- Separada da dim_data de propósito: a data cresce todos os dias, a hora do dia
-- tem sempre 24 linhas. Juntá-las daria uma dimensão com 24 x 1461 linhas.

CREATE TABLE IF NOT EXISTS gold.dim_hora (
    sk_hora      INT PRIMARY KEY,              -- 0 a 23
    hora_label   VARCHAR(13) NOT NULL,         -- '09:00-09:59'
    periodo_dia  VARCHAR(10) NOT NULL          -- madrugada, manhã, tarde, noite
);

INSERT INTO gold.dim_hora (sk_hora, hora_label, periodo_dia)
SELECT
    h,
    lpad(h::text, 2, '0') || ':00-' || lpad(h::text, 2, '0') || ':59',
    CASE
        WHEN h BETWEEN 0  AND 6  THEN 'madrugada'
        WHEN h BETWEEN 7  AND 12 THEN 'manhã'
        WHEN h BETWEEN 13 AND 19 THEN 'tarde'
        ELSE 'noite'
    END
FROM generate_series(0, 23) AS h
ON CONFLICT (sk_hora) DO NOTHING;
