-- Gold: dimensão junk dim_conformidade.
-- Resultado da verificação do saco à chegada ao laboratório.

CREATE TABLE IF NOT EXISTS gold.dim_conformidade (
    sk_conformidade          INT PRIMARY KEY,
    conforme                 BOOLEAN NOT NULL,
    motivo_nao_conformidade  VARCHAR(120) NOT NULL  -- 'Não aplicável' quando conforme
);

-- Linha "não aplicável": a dádiva não chegou a existir, logo não houve receção.
INSERT INTO gold.dim_conformidade (sk_conformidade, conforme, motivo_nao_conformidade)
VALUES (0, FALSE, 'Sem receção')
ON CONFLICT (sk_conformidade) DO NOTHING;
