-- Enche as tabelas do SGDD com os CSV do gerador.
-- Corre no primeiro arranque do contentor, logo a seguir ao 01_schema.sql.
-- Os CSV estão em /dados porque o docker-compose.yml monta lá a pasta dados/fontes/dadores.
-- A ordem conta: uma tabela só é carregada depois das tabelas para onde aponta.

COPY concelhos        FROM '/dados/concelhos.csv'        WITH (FORMAT csv, HEADER true);
COPY postos_colheita  FROM '/dados/postos_colheita.csv'  WITH (FORMAT csv, HEADER true);
COPY dadores          FROM '/dados/dadores.csv'          WITH (FORMAT csv, HEADER true);
COPY sessoes_colheita FROM '/dados/sessoes_colheita.csv' WITH (FORMAT csv, HEADER true);
COPY atendimentos     FROM '/dados/atendimentos.csv'     WITH (FORMAT csv, HEADER true);
COPY triagens         FROM '/dados/triagens.csv'         WITH (FORMAT csv, HEADER true);
COPY suspensoes       FROM '/dados/suspensoes.csv'       WITH (FORMAT csv, HEADER true);
COPY dadivas          FROM '/dados/dadivas.csv'          WITH (FORMAT csv, HEADER true);

-- Os CSV já trazem os ids, por isso o contador automático de cada tabela ficou parado no 1.
-- Estas linhas põem cada contador a seguir ao maior id carregado,
-- para que as linhas novas (por exemplo do simular_dia) não repitam ids.
SELECT setval(pg_get_serial_sequence('postos_colheita',  'id_posto'),       (SELECT MAX(id_posto)       FROM postos_colheita));
SELECT setval(pg_get_serial_sequence('dadores',          'id_dador'),       (SELECT MAX(id_dador)       FROM dadores));
SELECT setval(pg_get_serial_sequence('sessoes_colheita', 'id_sessao'),      (SELECT MAX(id_sessao)      FROM sessoes_colheita));
SELECT setval(pg_get_serial_sequence('atendimentos',     'id_atendimento'), (SELECT MAX(id_atendimento) FROM atendimentos));
SELECT setval(pg_get_serial_sequence('triagens',         'id_triagem'),     (SELECT MAX(id_triagem)     FROM triagens));
SELECT setval(pg_get_serial_sequence('suspensoes',       'id_suspensao'),   (SELECT MAX(id_suspensao)   FROM suspensoes));
SELECT setval(pg_get_serial_sequence('dadivas',          'id_dadiva'),      (SELECT MAX(id_dadiva)      FROM dadivas));
