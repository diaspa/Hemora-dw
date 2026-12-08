COPY componentes FROM '/dados/componentes.csv' WITH (FORMAT csv, HEADER true);
COPY rececoes FROM '/dados/rececoes.csv' WITH (FORMAT csv, HEADER true);
COPY unidades FROM '/dados/unidades.csv' WITH (FORMAT csv, HEADER true);
COPY pool_plaquetas FROM '/dados/pool_plaquetas.csv' WITH (FORMAT csv, HEADER true);
COPY analises FROM '/dados/analises.csv' WITH (FORMAT csv, HEADER true);

select setval(pg_get_serial_sequence('rececoes', 'id_rececao'), (SELECT MAX(id_rececao) FROM rececoes));
select setval(pg_get_serial_sequence('analises', 'id_analise'), (SELECT MAX(id_analise) FROM analises));
select setval(pg_get_serial_sequence('unidades', 'id_unidade'), (SELECT MAX(id_unidade) FROM unidades));

