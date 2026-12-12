-- Gold: dimensão junk dim_resultado_triagem.
-- Junta num só sítio duas bandeiras de baixa cardinalidade que não têm
-- dimensão própria: o resultado da triagem e o motivo da inaptidão.

CREATE TABLE IF NOT EXISTS gold.dim_resultado_triagem (
    sk_resultado_triagem  INT PRIMARY KEY,
    apto                  BOOLEAN NOT NULL,
    motivo_inaptidao      VARCHAR(60) NOT NULL   -- 'Não aplicável' quando apto
);

-- Linha "não aplicável": o dador saiu antes de ser triado.
INSERT INTO gold.dim_resultado_triagem (sk_resultado_triagem, apto, motivo_inaptidao)
VALUES (0, FALSE, 'Não triado')
ON CONFLICT (sk_resultado_triagem) DO NOTHING;
