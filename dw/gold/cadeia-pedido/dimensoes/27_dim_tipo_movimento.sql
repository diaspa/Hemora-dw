-- Gold: dimensão junk dim_tipo_movimento.
-- Tipo de movimento de stock e motivo. Origem: sgi.movimentos.

CREATE TABLE IF NOT EXISTS gold.dim_tipo_movimento (
    sk_tipo_movimento  INT PRIMARY KEY,
    tipo_movimento     VARCHAR(15) NOT NULL,  -- ENTRADA, EXPEDICAO, ENVIO_INDUSTRIA, EXPIRACAO, DESCARTE
    sentido            VARCHAR(7)  NOT NULL,  -- entrada ou saida
    motivo             VARCHAR(60) NOT NULL,  -- 'Não aplicável' quando não há
    desperdicio        BOOLEAN     NOT NULL   -- TRUE em EXPIRACAO e DESCARTE
);
