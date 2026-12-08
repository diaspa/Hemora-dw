-- Enche as tabelas do SGI com os CSV do gerador.
-- Corre no primeiro arranque do contentor, logo a seguir ao 01_schema.sql.
-- Os CSV estão em /dados porque o docker-compose.yml monta lá a pasta dados/fontes/inventario.
-- A ordem conta: uma tabela só é carregada depois das tabelas para onde aponta.
--   centros            -> (nenhuma)
--   unidades           -> centros
--   expedicoes         -> centros
--   expedicao_unidades -> expedicoes, unidades
--   movimentos         -> unidades, centros, expedicoes

COPY centros            FROM '/dados/centros.csv'            WITH (FORMAT csv, HEADER true);
COPY unidades           FROM '/dados/unidades.csv'           WITH (FORMAT csv, HEADER true);
COPY expedicoes         FROM '/dados/expedicoes.csv'         WITH (FORMAT csv, HEADER true);
COPY expedicao_unidades FROM '/dados/expedicao_unidades.csv' WITH (FORMAT csv, HEADER true);
COPY movimentos         FROM '/dados/movimentos.csv'         WITH (FORMAT csv, HEADER true);

-- Os CSV já trazem os ids, por isso o contador automático de cada tabela ficou parado no 1.
-- Estas linhas põem cada contador a seguir ao maior id carregado,
-- para que as linhas novas (por exemplo do simular_dia) não repitam ids.
-- Só as tabelas com IDENTITY têm contador: unidades usa o código do laboratório
-- e expedicao_unidades identifica-se pelo par (id_expedicao, cod_unidade).
SELECT setval(pg_get_serial_sequence('centros',    'id_centro'),    (SELECT MAX(id_centro)    FROM centros));
SELECT setval(pg_get_serial_sequence('expedicoes', 'id_expedicao'), (SELECT MAX(id_expedicao) FROM expedicoes));
SELECT setval(pg_get_serial_sequence('movimentos', 'id_movimento'), (SELECT MAX(id_movimento) FROM movimentos));
