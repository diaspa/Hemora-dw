-- Gold: dimensão junk dim_estado_unidade.
-- Estado da unidade no fim do processamento laboratorial e motivo de rejeição.

CREATE TABLE IF NOT EXISTS gold.dim_estado_unidade (
    sk_estado_unidade  INT PRIMARY KEY,
    estado             VARCHAR(10) NOT NULL,  -- QUARENTENA, LIBERADA, REJEITADA
    motivo_rejeicao    VARCHAR(60) NOT NULL   -- 'Não aplicável' quando não foi rejeitada
);
