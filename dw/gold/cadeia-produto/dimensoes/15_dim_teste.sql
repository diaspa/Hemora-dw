-- Gold: dimensão junk dim_teste.
-- Combinação de tipo de teste de despiste e resultado.
-- Origem: sil.analises (tipo_teste, resultado).

CREATE TABLE IF NOT EXISTS gold.dim_teste (
    sk_teste    INT PRIMARY KEY,
    tipo_teste  VARCHAR(8)  NOT NULL,   -- ABO_RH, VIH, VHB, VHC, SIFILIS
    resultado   VARCHAR(10) NOT NULL,   -- NEGATIVO, POSITIVO, ou o grupo no ABO_RH
    reprova     BOOLEAN     NOT NULL    -- TRUE quando o resultado inviabiliza a dádiva
);
