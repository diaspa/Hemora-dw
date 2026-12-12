-- Gold: dimensão dim_profissional (uma linha por profissional de saúde da triagem).
-- Origem: triagens.cod_medico no Sistema de Gestão de Dadores e Dádivas.
-- SCD tipo 1: o código não muda; se a função for corrigida, substitui o valor antigo.

CREATE TABLE IF NOT EXISTS gold.dim_profissional (
    sk_profissional   INT PRIMARY KEY,
    cod_profissional  VARCHAR(6) NOT NULL UNIQUE,   -- chave de negócio (ex.: MED01)
    funcao            VARCHAR(30) NOT NULL          -- 'médico de triagem'
);

-- Membro desconhecido: triagens sem médico registado ligam aqui, em vez de FK vazia.
INSERT INTO gold.dim_profissional (sk_profissional, cod_profissional, funcao)
VALUES (0, 'N/D', 'Desconhecido')
ON CONFLICT (sk_profissional) DO NOTHING;
