-- Gold: dimensão junk dim_resultado_atendimento.
-- Como terminou a visita do dador. Usada pelo facto de check-out.

CREATE TABLE IF NOT EXISTS gold.dim_resultado_atendimento (
    sk_resultado_atendimento  INT PRIMARY KEY,
    resultado                 VARCHAR(10) NOT NULL,  -- COMPLETA, INCOMPLETA, SUSPENSA
    deu_sangue                BOOLEAN NOT NULL,
    descricao                 VARCHAR(80) NOT NULL
);

INSERT INTO gold.dim_resultado_atendimento
    (sk_resultado_atendimento, resultado, deu_sangue, descricao) VALUES
    (1, 'COMPLETA',   TRUE,  'Dador deu sangue e a colheita foi até ao fim'),
    (2, 'INCOMPLETA', TRUE,  'Colheita começou mas foi interrompida'),
    (3, 'SUSPENSA',   FALSE, 'Dador saiu sem dar sangue, reprovado na triagem')
ON CONFLICT (sk_resultado_atendimento) DO NOTHING;
