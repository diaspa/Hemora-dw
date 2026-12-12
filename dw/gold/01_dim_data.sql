-- Gold: dimensão partilhada dim_data (uma linha por dia do calendário).


CREATE TABLE IF NOT EXISTS gold.dim_data (
    sk_data     INT PRIMARY KEY,
    data        DATE NOT NULL,
    dia         INT NOT NULL,
    dia_semana  VARCHAR(20) NOT NULL,
    mes_num     INT NOT NULL,
    mes         VARCHAR(20) NOT NULL,
    ano         INT NOT NULL,
    fim_semana  BOOLEAN NOT NULL
);


-- Encher com todos os dias de 2024-01-01 a 2027-12-31.

INSERT INTO gold.dim_data (sk_data, data, dia, dia_semana, mes_num, mes, ano, fim_semana)
SELECT
    to_char(d, 'YYYYMMDD')::int,
    d,
    extract(day from d)::int,
    (array['domingo','segunda','terça','quarta','quinta','sexta','sábado'])[extract(dow from d)::int + 1],
    extract(month from d)::int,
    (array['janeiro','fevereiro','março','abril','maio','junho','julho','agosto','setembro','outubro','novembro','dezembro'])[extract(month from d)::int],
    extract(year from d)::int,
    extract(dow from d) IN (0, 6)
FROM (SELECT generate_series('2024-01-01'::date, '2027-12-31'::date, interval '1 day')::date AS d) AS dias
ON CONFLICT (sk_data) DO NOTHING;

-- Linha especial usada pelo star Pedidos: "Ainda não entregue".

INSERT INTO gold.dim_data (sk_data, data, dia, dia_semana, mes_num, mes, ano, fim_semana)
VALUES (-1, '9999-12-31', 0, 'Ainda não entregue', 0, 'Ainda não entregue', 9999, FALSE)
ON CONFLICT (sk_data) DO NOTHING;



