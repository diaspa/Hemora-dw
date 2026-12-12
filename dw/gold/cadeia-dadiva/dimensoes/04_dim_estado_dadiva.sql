-- Gold: dimensão junk dim_estado_dadiva.
-- Guarda se a colheita foi até ao fim ou foi interrompida a meio.

CREATE TABLE IF NOT EXISTS gold.dim_estado_dadiva (
    sk_estado_dadiva  INT PRIMARY KEY,
    completa          BOOLEAN NOT NULL,
    classificacao     VARCHAR(20) NOT NULL   -- 'Completa' ou 'Interrompida'
);

INSERT INTO gold.dim_estado_dadiva (sk_estado_dadiva, completa, classificacao) VALUES
    (1, TRUE,  'Completa'),
    (2, FALSE, 'Interrompida')
ON CONFLICT (sk_estado_dadiva) DO NOTHING;

-- Linha "não aplicável", para o snapshot acumulado: atendimentos em que não
-- houve colheita nenhuma. Evita FK vazia.
INSERT INTO gold.dim_estado_dadiva (sk_estado_dadiva, completa, classificacao)
VALUES (0, FALSE, 'Sem colheita')
ON CONFLICT (sk_estado_dadiva) DO NOTHING;
