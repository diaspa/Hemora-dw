-- ============================================================
-- Camada GOLD: tres cadeias de valor
-- ============================================================
-- Correr com:
--   docker compose exec dw psql -U shut -d dw -f /docker-entrypoint-initdb.d/04_gold.sql
--
-- Corre-se sempre, tantas vezes quantas forem precisas. Na primeira vez cria
-- as tabelas e enche-as. Nas seguintes so escreve o que mudou desde a ultima.
-- Duas execucoes seguidas sem mexer na origem nao escrevem nada.
--
-- Cada tabela tem tres passos:
--   CREATE TABLE IF NOT EXISTS   a tabela, se ainda nao existir
--   CREATE OR REPLACE VIEW stg   a consulta que diz como ela devia estar
--   MERGE                        compara as duas e escreve so a diferenca
--
-- REGRA DAS REMOCOES NA ORIGEM
--   Factos:     a linha e apagada. Um facto e um acontecimento; se a origem
--               diz que nao aconteceu, nao fica no armazem.
--   Dimensoes:  o membro fica, e os membros especiais (chave 0 ou negativa)
--               nunca saem, porque nao vem da origem.
--               Ha factos antigos a apontar para eles e a historia nao se apaga.
--
-- A Gold e construida a partir da Silver, por ordem:
--   1. dimensoes conformes, partilhadas pelas tres cadeias
--   2. cadeia 1, a dadiva:  check-in, triagem, colheita, check-out, suspensao
--   3. cadeia 2, o produto: envio, chegada, analise, reparticao, embalagem, stock
--   4. cadeia 3, o pedido:  pedido, snapshot, expedicao, movimentos, chegada
--   5. stock diario e cobertura mensal
-- Cada cadeia acaba na sua tabela principal, construida a partir dos
-- factos de detalhe dessa cadeia.

-- As vistas sao recriadas a cada execucao. Sao so metadados, nao tocam nos dados.
DROP SCHEMA IF EXISTS stg CASCADE;
CREATE SCHEMA stg;

-- As chaves da dim_dador vem desta sequencia, nao de row_number().
CREATE SEQUENCE IF NOT EXISTS gold.seq_dim_dador;


-- tabelas principais e factos de detalhe

-- modelo antigo, substituido por estas cadeias

-- dimensoes


-- ============================================================
-- 1. Dimensoes conformes
-- ============================================================

-- Calendario. Nao vem da Silver: e gerado.
-- Linha 0: o marco nao aconteceu. Linha -1: ainda nao foi entregue.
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

CREATE OR REPLACE VIEW stg.dim_data (sk_data, data, dia, dia_semana, mes_num, mes, ano, fim_semana) AS
SELECT c.sk_data::integer AS sk_data,
       c.data::date AS data,
       c.dia::integer AS dia,
       c.dia_semana::character varying(20) AS dia_semana,
       c.mes_num::integer AS mes_num,
       c.mes::character varying(20) AS mes,
       c.ano::integer AS ano,
       c.fim_semana::boolean AS fim_semana
FROM (
SELECT to_char(d, 'YYYYMMDD')::int,
       d,
       extract(day from d)::int,
       (array['domingo','segunda','terça','quarta','quinta','sexta','sábado'])[extract(dow from d)::int + 1],
       extract(month from d)::int,
       (array['janeiro','fevereiro','março','abril','maio','junho','julho','agosto','setembro','outubro','novembro','dezembro'])[extract(month from d)::int],
       extract(year from d)::int,
       extract(dow from d) IN (0, 6)
FROM generate_series('2024-01-01'::date, '2027-12-31'::date, interval '1 day') AS d
) AS c (sk_data, data, dia, dia_semana, mes_num, mes, ano, fim_semana);

MERGE INTO gold.dim_data t
USING stg.dim_data s
    ON t.sk_data = s.sk_data
WHEN MATCHED AND (t.data IS DISTINCT FROM s.data
                OR t.dia IS DISTINCT FROM s.dia
                OR t.dia_semana IS DISTINCT FROM s.dia_semana
                OR t.mes_num IS DISTINCT FROM s.mes_num
                OR t.mes IS DISTINCT FROM s.mes
                OR t.ano IS DISTINCT FROM s.ano
                OR t.fim_semana IS DISTINCT FROM s.fim_semana) THEN
    UPDATE SET data = s.data,
               dia = s.dia,
               dia_semana = s.dia_semana,
               mes_num = s.mes_num,
               mes = s.mes,
               ano = s.ano,
               fim_semana = s.fim_semana
WHEN NOT MATCHED THEN
    INSERT (sk_data, data, dia, dia_semana, mes_num, mes, ano, fim_semana)
    VALUES (s.sk_data, s.data, s.dia, s.dia_semana, s.mes_num, s.mes, s.ano, s.fim_semana)
WHEN NOT MATCHED BY SOURCE AND t.sk_data > 0 THEN
    DELETE;

INSERT INTO gold.dim_data VALUES
    ( 0, '9999-12-30', 0, 'Não aplicável',      0, 'Não aplicável',      9999, FALSE),
    (-1, '9999-12-31', 0, 'Ainda não entregue', 0, 'Ainda não entregue', 9999, FALSE)
ON CONFLICT DO NOTHING;


-- Hora do dia. Tambem e gerada: 24 linhas, uma por hora.
CREATE TABLE IF NOT EXISTS gold.dim_hora (
    sk_hora      INT PRIMARY KEY,
    hora_label   VARCHAR(13) NOT NULL,
    periodo_dia  VARCHAR(10) NOT NULL
);

CREATE OR REPLACE VIEW stg.dim_hora (sk_hora, hora_label, periodo_dia) AS
SELECT c.sk_hora::integer AS sk_hora,
       c.hora_label::character varying(13) AS hora_label,
       c.periodo_dia::character varying(10) AS periodo_dia
FROM (
SELECT h,
       lpad(h::text, 2, '0') || ':00-' || lpad(h::text, 2, '0') || ':59',
       CASE WHEN h BETWEEN 0  AND 6  THEN 'madrugada'
            WHEN h BETWEEN 7  AND 12 THEN 'manhã'
            WHEN h BETWEEN 13 AND 19 THEN 'tarde'
            ELSE 'noite' END
FROM generate_series(0, 23) AS h
) AS c (sk_hora, hora_label, periodo_dia);

MERGE INTO gold.dim_hora t
USING stg.dim_hora s
    ON t.sk_hora = s.sk_hora
WHEN MATCHED AND (t.hora_label IS DISTINCT FROM s.hora_label
                OR t.periodo_dia IS DISTINCT FROM s.periodo_dia) THEN
    UPDATE SET hora_label = s.hora_label,
               periodo_dia = s.periodo_dia
WHEN NOT MATCHED THEN
    INSERT (sk_hora, hora_label, periodo_dia)
    VALUES (s.sk_hora, s.hora_label, s.periodo_dia)
WHEN NOT MATCHED BY SOURCE AND t.sk_hora > 0 THEN
    DELETE;


-- Grupo sanguineo. Fixa. A Silver ja usa este formato nas quatro fontes.
CREATE TABLE IF NOT EXISTS gold.dim_grupo_sanguineo (
    sk_grupo_sanguineo  INT PRIMARY KEY,
    grupo               VARCHAR(3) NOT NULL UNIQUE,
    grupo_abo           VARCHAR(2) NOT NULL,
    fator_rh            CHAR(1) NOT NULL
);

INSERT INTO gold.dim_grupo_sanguineo VALUES
    (1,'O+','O','+'), (2,'O-','O','-'), (3,'A+','A','+'), (4,'A-','A','-'),
    (5,'B+','B','+'), (6,'B-','B','-'), (7,'AB+','AB','+'), (8,'AB-','AB','-')
ON CONFLICT DO NOTHING;


-- Tipo de produto. Vem dos componentes do laboratorio.
CREATE TABLE IF NOT EXISTS gold.dim_tipo_produto (
    sk_tipo_produto  INT PRIMARY KEY,
    cod_componente   VARCHAR(4) NOT NULL UNIQUE,
    tipo_produto     VARCHAR(30) NOT NULL,
    categoria        VARCHAR(15) NOT NULL
);

INSERT INTO gold.dim_tipo_produto VALUES
    (1, 'GV',   'Glóbulos vermelhos', 'componente'),
    (2, 'PLAS', 'Plasma',             'componente'),
    (3, 'PLQ',  'Plaquetas',          'componente')
ON CONFLICT DO NOTHING;


-- Local. Junta os centros de armazenamento e os hospitais.
-- Linha 0: a unidade nunca chegou a entrar em stock nenhum.
CREATE TABLE IF NOT EXISTS gold.dim_local (
    sk_local    INT PRIMARY KEY,
    nome        VARCHAR(100) NOT NULL UNIQUE,
    tipo_local  VARCHAR(15) NOT NULL,
    localidade  VARCHAR(100) NOT NULL,
    data_inicio DATE NOT NULL,
    data_fim    DATE,
    is_current  INT NOT NULL CHECK (is_current IN (0, 1))
);

INSERT INTO gold.dim_local VALUES
    (0, 'Não aplicável', 'não aplicável', 'Não aplicável', '1900-01-01', NULL, 1)
ON CONFLICT DO NOTHING;

CREATE OR REPLACE VIEW stg.dim_local (sk_local, nome, tipo_local, localidade, data_inicio, data_fim, is_current) AS
SELECT c.sk_local::integer AS sk_local,
       c.nome::character varying(100) AS nome,
       c.tipo_local::character varying(15) AS tipo_local,
       c.localidade::character varying(100) AS localidade,
       c.data_inicio::date AS data_inicio,
       c.data_fim::date AS data_fim,
       c.is_current::integer AS is_current
FROM (
SELECT row_number() OVER (ORDER BY tipo_local, nome), nome, tipo_local, localidade,
       DATE '2024-01-01', NULL, 1
FROM (
    SELECT c.nome, 'stock central' AS tipo_local, c.concelho AS localidade
    FROM silver.sgi_centros c
    UNION ALL
    SELECT h.nome, 'hospital', l.concelho_chave
    FROM silver.sgph_hospitais h
    JOIN silver.sgph_localidades l ON l.id_localidade = h.id_localidade
) AS locais
) AS c (sk_local, nome, tipo_local, localidade, data_inicio, data_fim, is_current);

MERGE INTO gold.dim_local t
USING stg.dim_local s
    ON t.sk_local = s.sk_local
WHEN MATCHED AND (t.nome IS DISTINCT FROM s.nome
                OR t.tipo_local IS DISTINCT FROM s.tipo_local
                OR t.localidade IS DISTINCT FROM s.localidade
                OR t.data_inicio IS DISTINCT FROM s.data_inicio
                OR t.data_fim IS DISTINCT FROM s.data_fim
                OR t.is_current IS DISTINCT FROM s.is_current) THEN
    UPDATE SET nome = s.nome,
               tipo_local = s.tipo_local,
               localidade = s.localidade,
               data_inicio = s.data_inicio,
               data_fim = s.data_fim,
               is_current = s.is_current
WHEN NOT MATCHED THEN
    INSERT (sk_local, nome, tipo_local, localidade, data_inicio, data_fim, is_current)
    VALUES (s.sk_local, s.nome, s.tipo_local, s.localidade, s.data_inicio, s.data_fim, s.is_current)
WHEN NOT MATCHED BY SOURCE AND t.sk_local > 0 THEN
    DELETE;


-- Ponto de recolha. A chave e o proprio id_posto do sistema de origem.
CREATE TABLE IF NOT EXISTS gold.dim_ponto_recolha (
    sk_ponto_recolha  INT PRIMARY KEY,
    nome              VARCHAR(100) NOT NULL,
    tipo              VARCHAR(10) NOT NULL,
    concelho          VARCHAR(60) NOT NULL,
    distrito          VARCHAR(30) NOT NULL,
    regiao            VARCHAR(40) NOT NULL,
    data_inicio       DATE NOT NULL,
    data_fim          DATE,
    is_current        INT NOT NULL CHECK (is_current IN (0, 1))
);

-- Linha 0: a unidade nao vem de um posto so (as pools de plaquetas).
INSERT INTO gold.dim_ponto_recolha VALUES
    (0, 'Não aplicável', 'n/a', 'Não aplicável', 'Não aplicável', 'Não aplicável',
     '1900-01-01', NULL, 1)
ON CONFLICT DO NOTHING;

CREATE OR REPLACE VIEW stg.dim_ponto_recolha (sk_ponto_recolha, nome, tipo, concelho, distrito, regiao, data_inicio, data_fim, is_current) AS
SELECT c.sk_ponto_recolha::integer AS sk_ponto_recolha,
       c.nome::character varying(100) AS nome,
       c.tipo::character varying(10) AS tipo,
       c.concelho::character varying(60) AS concelho,
       c.distrito::character varying(30) AS distrito,
       c.regiao::character varying(40) AS regiao,
       c.data_inicio::date AS data_inicio,
       c.data_fim::date AS data_fim,
       c.is_current::integer AS is_current
FROM (
SELECT p.id_posto,
       p.nome,
       CASE p.tipo WHEN 'FIXO' THEN 'fixo' ELSE 'móvel' END,
       c.nome,
       c.distrito,
       c.regiao,
       p.created_at::date,
       NULL,
       1
FROM silver.sgdd_postos_colheita p
JOIN silver.sgdd_concelhos c ON c.cod_concelho = p.cod_concelho
) AS c (sk_ponto_recolha, nome, tipo, concelho, distrito, regiao, data_inicio, data_fim, is_current);

MERGE INTO gold.dim_ponto_recolha t
USING stg.dim_ponto_recolha s
    ON t.sk_ponto_recolha = s.sk_ponto_recolha
WHEN MATCHED AND (t.nome IS DISTINCT FROM s.nome
                OR t.tipo IS DISTINCT FROM s.tipo
                OR t.concelho IS DISTINCT FROM s.concelho
                OR t.distrito IS DISTINCT FROM s.distrito
                OR t.regiao IS DISTINCT FROM s.regiao
                OR t.data_inicio IS DISTINCT FROM s.data_inicio
                OR t.data_fim IS DISTINCT FROM s.data_fim
                OR t.is_current IS DISTINCT FROM s.is_current) THEN
    UPDATE SET nome = s.nome,
               tipo = s.tipo,
               concelho = s.concelho,
               distrito = s.distrito,
               regiao = s.regiao,
               data_inicio = s.data_inicio,
               data_fim = s.data_fim,
               is_current = s.is_current
WHEN NOT MATCHED THEN
    INSERT (sk_ponto_recolha, nome, tipo, concelho, distrito, regiao, data_inicio, data_fim, is_current)
    VALUES (s.sk_ponto_recolha, s.nome, s.tipo, s.concelho, s.distrito, s.regiao, s.data_inicio, s.data_fim, s.is_current)
WHEN NOT MATCHED BY SOURCE AND t.sk_ponto_recolha > 0 THEN
    DELETE;


-- Dador: SCD tipo 2. Uma linha por VERSAO do dador, nao uma por pessoa.
-- Quando um atributo tipo 2 muda, a versao antiga fecha com data_fim e
-- is_current = 0, e abre-se uma nova com is_current = 1.
--   tipo 2 (guarda historico): concelho, distrito, regiao, estado_elegibilidade
--   tipo 1 (sobrepoe-se):      tudo o resto, como o telefone, que nem entra na Gold
-- A validade e ao dia. Uma mudanca a meio do dia vale para o dia inteiro:
-- um dador suspenso as 12:12 ja aparece suspenso no check-in das 10:00
-- desse mesmo dia. Para distinguir isso era preciso guardar a hora.
-- A chave nao pode ser o id_dador, que agora se repete: e um numero novo por
-- versao, e o id_dador fica ao lado, no cod_dador, como chave de negocio.
CREATE TABLE IF NOT EXISTS gold.dim_dador (
    sk_dador              INT PRIMARY KEY,
    cod_dador             VARCHAR(20) NOT NULL,
    data_nascimento       DATE,
    sexo                  CHAR(1),
    grupo_sanguineo       VARCHAR(3),
    grupo_abo             VARCHAR(2),
    fator_rh              CHAR(1),
    concelho              VARCHAR(60),
    distrito              VARCHAR(30),
    regiao                VARCHAR(40),
    estado_elegibilidade  VARCHAR(20),
    data_inicio           DATE NOT NULL,
    data_fim              DATE,
    is_current            INT NOT NULL CHECK (is_current IN (0, 1))
);

INSERT INTO gold.dim_dador VALUES
    (0, 'DESCONHECIDO', NULL, NULL, NULL, NULL, NULL,
     'Desconhecido', 'Desconhecido', 'Desconhecido', 'Desconhecido',
     '1900-01-01', NULL, 1)
ON CONFLICT DO NOTHING;

CREATE OR REPLACE VIEW stg.dim_dador (sk_dador, cod_dador, data_nascimento, sexo, grupo_sanguineo, grupo_abo, fator_rh, concelho, distrito, regiao, estado_elegibilidade, data_inicio, data_fim, is_current) AS
SELECT c.sk_dador::integer AS sk_dador,
       c.cod_dador::character varying(20) AS cod_dador,
       c.data_nascimento::date AS data_nascimento,
       c.sexo::character(1) AS sexo,
       c.grupo_sanguineo::character varying(3) AS grupo_sanguineo,
       c.grupo_abo::character varying(2) AS grupo_abo,
       c.fator_rh::character(1) AS fator_rh,
       c.concelho::character varying(60) AS concelho,
       c.distrito::character varying(30) AS distrito,
       c.regiao::character varying(40) AS regiao,
       c.estado_elegibilidade::character varying(20) AS estado_elegibilidade,
       c.data_inicio::date AS data_inicio,
       c.data_fim::date AS data_fim,
       c.is_current::integer AS is_current
FROM (
WITH versoes AS (
    SELECT d.id_dador, d.data_nascimento, d.sexo, d.grupo_sanguineo,
           c.nome AS concelho, c.distrito, c.regiao,
           d.estado_elegibilidade, d.data_registo, d._valido_de, d.updated_at,
           coalesce(c.nome, '?') || '|' || coalesce(d.estado_elegibilidade, '?') AS atual,
           lag(coalesce(c.nome, '?') || '|' || coalesce(d.estado_elegibilidade, '?'))
               OVER (PARTITION BY d.id_dador ORDER BY d._valido_de) AS anterior
    FROM silver.sgdd_dadores d
    LEFT JOIN silver.sgdd_concelhos c ON c.cod_concelho = d.cod_concelho
),
mudancas AS (
    -- a Silver guarda todas as mudancas; aqui ficam so as que mexem
    -- num atributo tipo 2. As outras sobrepoem-se e nao criam versao.
    SELECT * FROM versoes WHERE anterior IS NULL OR anterior <> atual
),
fechadas AS (
    SELECT m.*,
           -- a versao seguinte comeca no dia em que a mudanca aconteceu na
           -- fonte (updated_at), nao no dia em que a extracao a descobriu
           lead(m.updated_at) OVER (PARTITION BY m.id_dador ORDER BY m._valido_de) AS proxima
    FROM mudancas m
)
SELECT row_number() OVER (ORDER BY id_dador, _valido_de),
       id_dador::text,
       data_nascimento,
       sexo,
       grupo_sanguineo,
       left(grupo_sanguineo, length(grupo_sanguineo) - 1),
       right(grupo_sanguineo, 1),
       concelho,
       distrito,
       regiao,
       estado_elegibilidade,
       -- a primeira versao vale desde que o dador se registou, senao os
       -- factos antigos nao encontravam versao nenhuma
       CASE WHEN anterior IS NULL THEN data_registo ELSE updated_at::date END,
       (proxima - interval '1 day')::date,
       CASE WHEN proxima IS NULL THEN 1 ELSE 0 END
FROM fechadas
) AS c (sk_dador, cod_dador, data_nascimento, sexo, grupo_sanguineo, grupo_abo, fator_rh, concelho, distrito, regiao, estado_elegibilidade, data_inicio, data_fim, is_current);

-- A sequencia arranca acima do maior numero ja usado.
SELECT setval('gold.seq_dim_dador',
              coalesce((SELECT max(sk_dador) FROM gold.dim_dador), 0) + 1,
              false);

-- Merge SCD tipo 2. Compara pela versao: o dador mais a data em que comeca.
--   nao existe      -> insere, com chave nova da sequencia
--   existe e mudou  -> fecha a versao (data_fim, is_current) e corrige o tipo 1
--   existe e igual  -> nao toca
MERGE INTO gold.dim_dador d
USING stg.dim_dador s
    ON d.cod_dador = s.cod_dador
   AND d.data_inicio = s.data_inicio
WHEN MATCHED AND (d.data_fim IS DISTINCT FROM s.data_fim
               OR d.is_current IS DISTINCT FROM s.is_current
               OR d.data_nascimento IS DISTINCT FROM s.data_nascimento
               OR d.sexo IS DISTINCT FROM s.sexo
               OR d.grupo_sanguineo IS DISTINCT FROM s.grupo_sanguineo) THEN
    UPDATE SET data_fim        = s.data_fim,
               is_current      = s.is_current,
               data_nascimento = s.data_nascimento,
               sexo            = s.sexo,
               grupo_sanguineo = s.grupo_sanguineo,
               grupo_abo       = s.grupo_abo,
               fator_rh        = s.fator_rh
WHEN NOT MATCHED THEN
    INSERT (sk_dador, cod_dador, data_nascimento, sexo, grupo_sanguineo,
            grupo_abo, fator_rh, concelho, distrito, regiao,
            estado_elegibilidade, data_inicio, data_fim, is_current)
    VALUES (nextval('gold.seq_dim_dador'), s.cod_dador, s.data_nascimento, s.sexo,
            s.grupo_sanguineo, s.grupo_abo, s.fator_rh, s.concelho, s.distrito,
            s.regiao, s.estado_elegibilidade, s.data_inicio, s.data_fim, s.is_current);


-- ============================================================
-- 2. Cadeia 1: a dadiva
-- ============================================================
-- Do check-in ao check-out. Cinco factos de detalhe, um por acontecimento,
-- e a tabela principal fact_dadiva, ao grao da visita.

-- Profissional: os medicos da triagem e os tecnicos do laboratorio.
CREATE TABLE IF NOT EXISTS gold.dim_profissional (
    sk_profissional   INT PRIMARY KEY,
    cod_profissional  VARCHAR(6) NOT NULL UNIQUE,
    funcao            VARCHAR(30) NOT NULL
);

INSERT INTO gold.dim_profissional VALUES (0, 'N/D', 'Desconhecido')
ON CONFLICT DO NOTHING;

CREATE OR REPLACE VIEW stg.dim_profissional (sk_profissional, cod_profissional, funcao) AS
SELECT c.sk_profissional::integer AS sk_profissional,
       c.cod_profissional::character varying(6) AS cod_profissional,
       c.funcao::character varying(30) AS funcao
FROM (
SELECT row_number() OVER (ORDER BY cod, funcao), cod, funcao
FROM (
    SELECT DISTINCT cod_medico  AS cod, 'médico de triagem'     AS funcao FROM silver.sgdd_triagens
    UNION
    SELECT DISTINCT cod_tecnico AS cod, 'técnico de laboratório' AS funcao FROM silver.sil_analises
) AS profissionais
) AS c (sk_profissional, cod_profissional, funcao);

MERGE INTO gold.dim_profissional t
USING stg.dim_profissional s
    ON t.sk_profissional = s.sk_profissional
WHEN MATCHED AND (t.cod_profissional IS DISTINCT FROM s.cod_profissional
                OR t.funcao IS DISTINCT FROM s.funcao) THEN
    UPDATE SET cod_profissional = s.cod_profissional,
               funcao = s.funcao
WHEN NOT MATCHED THEN
    INSERT (sk_profissional, cod_profissional, funcao)
    VALUES (s.sk_profissional, s.cod_profissional, s.funcao)
WHEN NOT MATCHED BY SOURCE AND t.sk_profissional > 0 THEN
    DELETE;


-- Resultado da triagem (junk): apto, ou nao apto com o motivo.
-- Linha 0: o dador nao chegou a ser triado.
CREATE TABLE IF NOT EXISTS gold.dim_resultado_triagem (
    sk_resultado_triagem  INT PRIMARY KEY,
    apto                  BOOLEAN NOT NULL,
    motivo_inaptidao      VARCHAR(60) NOT NULL
);

INSERT INTO gold.dim_resultado_triagem VALUES (0, FALSE, 'Não triado')
ON CONFLICT DO NOTHING;

CREATE OR REPLACE VIEW stg.dim_resultado_triagem (sk_resultado_triagem, apto, motivo_inaptidao) AS
SELECT c.sk_resultado_triagem::integer AS sk_resultado_triagem,
       c.apto::boolean AS apto,
       c.motivo_inaptidao::character varying(60) AS motivo_inaptidao
FROM (
SELECT row_number() OVER (ORDER BY apto, motivo), apto, motivo
FROM (
    SELECT DISTINCT apto, coalesce(motivo_inaptidao, 'Não aplicável') AS motivo
    FROM silver.sgdd_triagens
) AS combinacoes
) AS c (sk_resultado_triagem, apto, motivo_inaptidao);

MERGE INTO gold.dim_resultado_triagem t
USING stg.dim_resultado_triagem s
    ON t.sk_resultado_triagem = s.sk_resultado_triagem
WHEN MATCHED AND (t.apto IS DISTINCT FROM s.apto
                OR t.motivo_inaptidao IS DISTINCT FROM s.motivo_inaptidao) THEN
    UPDATE SET apto = s.apto,
               motivo_inaptidao = s.motivo_inaptidao
WHEN NOT MATCHED THEN
    INSERT (sk_resultado_triagem, apto, motivo_inaptidao)
    VALUES (s.sk_resultado_triagem, s.apto, s.motivo_inaptidao)
WHEN NOT MATCHED BY SOURCE AND t.sk_resultado_triagem > 0 THEN
    DELETE;


-- Estado da dadiva (junk). Linha 0: nao houve colheita nenhuma.
CREATE TABLE IF NOT EXISTS gold.dim_estado_dadiva (
    sk_estado_dadiva  INT PRIMARY KEY,
    completa          BOOLEAN NOT NULL,
    classificacao     VARCHAR(20) NOT NULL
);

INSERT INTO gold.dim_estado_dadiva VALUES
    (0, FALSE, 'Sem colheita'),
    (1, TRUE,  'Completa'),
    (2, FALSE, 'Interrompida')
ON CONFLICT DO NOTHING;


-- Conformidade do saco a chegada ao laboratorio (junk).
-- Linha 0: o saco nunca chegou a dar entrada.
CREATE TABLE IF NOT EXISTS gold.dim_conformidade (
    sk_conformidade          INT PRIMARY KEY,
    conforme                 BOOLEAN NOT NULL,
    motivo_nao_conformidade  VARCHAR(120) NOT NULL
);

INSERT INTO gold.dim_conformidade VALUES (0, FALSE, 'Sem receção')
ON CONFLICT DO NOTHING;

CREATE OR REPLACE VIEW stg.dim_conformidade (sk_conformidade, conforme, motivo_nao_conformidade) AS
SELECT c.sk_conformidade::integer AS sk_conformidade,
       c.conforme::boolean AS conforme,
       c.motivo_nao_conformidade::character varying(120) AS motivo_nao_conformidade
FROM (
SELECT row_number() OVER (ORDER BY conforme, motivo), conforme, motivo
FROM (
    SELECT DISTINCT conforme, coalesce(observacoes, 'Não aplicável') AS motivo
    FROM silver.sil_rececoes
) AS combinacoes
) AS c (sk_conformidade, conforme, motivo_nao_conformidade);

MERGE INTO gold.dim_conformidade t
USING stg.dim_conformidade s
    ON t.sk_conformidade = s.sk_conformidade
WHEN MATCHED AND (t.conforme IS DISTINCT FROM s.conforme
                OR t.motivo_nao_conformidade IS DISTINCT FROM s.motivo_nao_conformidade) THEN
    UPDATE SET conforme = s.conforme,
               motivo_nao_conformidade = s.motivo_nao_conformidade
WHEN NOT MATCHED THEN
    INSERT (sk_conformidade, conforme, motivo_nao_conformidade)
    VALUES (s.sk_conformidade, s.conforme, s.motivo_nao_conformidade)
WHEN NOT MATCHED BY SOURCE AND t.sk_conformidade > 0 THEN
    DELETE;


-- Como acabou a visita. Fixa.
CREATE TABLE IF NOT EXISTS gold.dim_resultado_atendimento (
    sk_resultado_atendimento  INT PRIMARY KEY,
    resultado                 VARCHAR(10) NOT NULL,
    deu_sangue                BOOLEAN NOT NULL,
    descricao                 VARCHAR(80) NOT NULL
);

INSERT INTO gold.dim_resultado_atendimento VALUES
    (1, 'COMPLETA',   TRUE,  'Dador deu sangue e a colheita foi até ao fim'),
    (2, 'INCOMPLETA', TRUE,  'Colheita começou mas foi interrompida'),
    (3, 'SUSPENSA',   FALSE, 'Dador saiu sem dar sangue, reprovado na triagem')
ON CONFLICT DO NOTHING;


-- Motivo da suspensao (junk).
CREATE TABLE IF NOT EXISTS gold.dim_motivo_suspensao (
    sk_motivo_suspensao  INT PRIMARY KEY,
    tipo                 VARCHAR(10) NOT NULL,
    motivo               VARCHAR(60) NOT NULL
);

CREATE OR REPLACE VIEW stg.dim_motivo_suspensao (sk_motivo_suspensao, tipo, motivo) AS
SELECT c.sk_motivo_suspensao::integer AS sk_motivo_suspensao,
       c.tipo::character varying(10) AS tipo,
       c.motivo::character varying(60) AS motivo
FROM (
SELECT row_number() OVER (ORDER BY tipo, motivo), tipo, motivo
FROM (
    SELECT DISTINCT tipo, coalesce(motivo, 'Não indicado') AS motivo
    FROM silver.sgdd_suspensoes
) AS combinacoes
) AS c (sk_motivo_suspensao, tipo, motivo);

MERGE INTO gold.dim_motivo_suspensao t
USING stg.dim_motivo_suspensao s
    ON t.sk_motivo_suspensao = s.sk_motivo_suspensao
WHEN MATCHED AND (t.tipo IS DISTINCT FROM s.tipo
                OR t.motivo IS DISTINCT FROM s.motivo) THEN
    UPDATE SET tipo = s.tipo,
               motivo = s.motivo
WHEN NOT MATCHED THEN
    INSERT (sk_motivo_suspensao, tipo, motivo)
    VALUES (s.sk_motivo_suspensao, s.tipo, s.motivo)
WHEN NOT MATCHED BY SOURCE AND t.sk_motivo_suspensao > 0 THEN
    DELETE;


-- Detalhe 1: check-in. Grao: a chegada de um dador a uma sessao.
-- Tabela de factos sem factos: so a contagem.
CREATE TABLE IF NOT EXISTS gold.fact_check_in (
    sk_data_chegada   INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_chegada   INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_dador          INT NOT NULL REFERENCES gold.dim_dador (sk_dador),
    sk_ponto_recolha  INT NOT NULL REFERENCES gold.dim_ponto_recolha (sk_ponto_recolha),
    num_atendimento   BIGINT NOT NULL UNIQUE,
    num_sessao        INT NOT NULL,
    qtd_check_ins     INT NOT NULL DEFAULT 1
);

CREATE OR REPLACE VIEW stg.fact_check_in (sk_data_chegada, sk_hora_chegada, sk_dador, sk_ponto_recolha, num_atendimento, num_sessao, qtd_check_ins) AS
SELECT c.sk_data_chegada::integer AS sk_data_chegada,
       c.sk_hora_chegada::integer AS sk_hora_chegada,
       c.sk_dador::integer AS sk_dador,
       c.sk_ponto_recolha::integer AS sk_ponto_recolha,
       c.num_atendimento::bigint AS num_atendimento,
       c.num_sessao::integer AS num_sessao,
       c.qtd_check_ins::integer AS qtd_check_ins
FROM (
SELECT to_char(a.data_hora_chegada, 'YYYYMMDD')::int,
       extract(hour from a.data_hora_chegada)::int,
       coalesce(dd.sk_dador, 0),
       s.id_posto,
       a.id_atendimento,
       a.id_sessao,
       1
FROM silver.sgdd_atendimentos a
JOIN silver.sgdd_sessoes_colheita s ON s.id_sessao = a.id_sessao
-- a versao do dador que estava em vigor no dia em que o facto aconteceu
LEFT JOIN gold.dim_dador dd ON dd.cod_dador = a.id_dador::text
                           AND a.data_hora_chegada::date BETWEEN dd.data_inicio
                                        AND coalesce(dd.data_fim, DATE '9999-12-31')
) AS c (sk_data_chegada, sk_hora_chegada, sk_dador, sk_ponto_recolha, num_atendimento, num_sessao, qtd_check_ins);

MERGE INTO gold.fact_check_in t
USING stg.fact_check_in s
    ON t.num_atendimento = s.num_atendimento
WHEN MATCHED AND (t.sk_data_chegada IS DISTINCT FROM s.sk_data_chegada
                OR t.sk_hora_chegada IS DISTINCT FROM s.sk_hora_chegada
                OR t.sk_dador IS DISTINCT FROM s.sk_dador
                OR t.sk_ponto_recolha IS DISTINCT FROM s.sk_ponto_recolha
                OR t.num_sessao IS DISTINCT FROM s.num_sessao
                OR t.qtd_check_ins IS DISTINCT FROM s.qtd_check_ins) THEN
    UPDATE SET sk_data_chegada = s.sk_data_chegada,
               sk_hora_chegada = s.sk_hora_chegada,
               sk_dador = s.sk_dador,
               sk_ponto_recolha = s.sk_ponto_recolha,
               num_sessao = s.num_sessao,
               qtd_check_ins = s.qtd_check_ins
WHEN NOT MATCHED THEN
    INSERT (sk_data_chegada, sk_hora_chegada, sk_dador, sk_ponto_recolha, num_atendimento, num_sessao, qtd_check_ins)
    VALUES (s.sk_data_chegada, s.sk_hora_chegada, s.sk_dador, s.sk_ponto_recolha, s.num_atendimento, s.num_sessao, s.qtd_check_ins)
WHEN NOT MATCHED BY SOURCE THEN
    DELETE;


-- Detalhe 2: triagem. Grao: a avaliacao clinica de um atendimento.
-- As quatro ultimas medidas sao nao aditivas: faz-se media, nunca soma.
CREATE TABLE IF NOT EXISTS gold.fact_triagem (
    sk_data_triagem       INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_triagem       INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_dador              INT NOT NULL REFERENCES gold.dim_dador (sk_dador),
    sk_ponto_recolha      INT NOT NULL REFERENCES gold.dim_ponto_recolha (sk_ponto_recolha),
    sk_profissional       INT NOT NULL REFERENCES gold.dim_profissional (sk_profissional),
    sk_resultado_triagem  INT NOT NULL REFERENCES gold.dim_resultado_triagem (sk_resultado_triagem),
    num_atendimento       BIGINT NOT NULL UNIQUE,
    qtd_triagens          INT NOT NULL DEFAULT 1,
    apto                  INT NOT NULL CHECK (apto IN (0, 1)),
    tempo_espera_min      NUMERIC(6,1) NOT NULL,
    peso_kg               NUMERIC(5,1),
    hemoglobina_g_dl      NUMERIC(4,1) NOT NULL,
    tensao_sistolica      SMALLINT NOT NULL,
    tensao_diastolica     SMALLINT NOT NULL
);

CREATE OR REPLACE VIEW stg.fact_triagem (sk_data_triagem, sk_hora_triagem, sk_dador, sk_ponto_recolha, sk_profissional, sk_resultado_triagem, num_atendimento, qtd_triagens, apto, tempo_espera_min, peso_kg, hemoglobina_g_dl, tensao_sistolica, tensao_diastolica) AS
SELECT c.sk_data_triagem::integer AS sk_data_triagem,
       c.sk_hora_triagem::integer AS sk_hora_triagem,
       c.sk_dador::integer AS sk_dador,
       c.sk_ponto_recolha::integer AS sk_ponto_recolha,
       c.sk_profissional::integer AS sk_profissional,
       c.sk_resultado_triagem::integer AS sk_resultado_triagem,
       c.num_atendimento::bigint AS num_atendimento,
       c.qtd_triagens::integer AS qtd_triagens,
       c.apto::integer AS apto,
       c.tempo_espera_min::numeric(6,1) AS tempo_espera_min,
       c.peso_kg::numeric(5,1) AS peso_kg,
       c.hemoglobina_g_dl::numeric(4,1) AS hemoglobina_g_dl,
       c.tensao_sistolica::smallint AS tensao_sistolica,
       c.tensao_diastolica::smallint AS tensao_diastolica
FROM (
SELECT to_char(t.data_hora_triagem, 'YYYYMMDD')::int,
       extract(hour from t.data_hora_triagem)::int,
       coalesce(dd.sk_dador, 0),
       s.id_posto,
       pr.sk_profissional,
       rt.sk_resultado_triagem,
       a.id_atendimento,
       1,
       CASE WHEN t.apto THEN 1 ELSE 0 END,
       round(extract(epoch from (t.data_hora_triagem - a.data_hora_chegada)) / 60.0, 1),
       t.peso_kg,
       t.hemoglobina_g_dl,
       t.tensao_sistolica,
       t.tensao_diastolica
FROM silver.sgdd_triagens t
JOIN silver.sgdd_atendimentos a      ON a.id_atendimento = t.id_atendimento
JOIN silver.sgdd_sessoes_colheita s  ON s.id_sessao = a.id_sessao
JOIN gold.dim_profissional pr        ON pr.cod_profissional = t.cod_medico
JOIN gold.dim_resultado_triagem rt   ON rt.apto = t.apto
                                    AND rt.motivo_inaptidao = coalesce(t.motivo_inaptidao, 'Não aplicável')
LEFT JOIN gold.dim_dador dd ON dd.cod_dador = a.id_dador::text
                           AND t.data_hora_triagem::date BETWEEN dd.data_inicio
                                        AND coalesce(dd.data_fim, DATE '9999-12-31')
) AS c (sk_data_triagem, sk_hora_triagem, sk_dador, sk_ponto_recolha, sk_profissional, sk_resultado_triagem, num_atendimento, qtd_triagens, apto, tempo_espera_min, peso_kg, hemoglobina_g_dl, tensao_sistolica, tensao_diastolica);

MERGE INTO gold.fact_triagem t
USING stg.fact_triagem s
    ON t.num_atendimento = s.num_atendimento
WHEN MATCHED AND (t.sk_data_triagem IS DISTINCT FROM s.sk_data_triagem
                OR t.sk_hora_triagem IS DISTINCT FROM s.sk_hora_triagem
                OR t.sk_dador IS DISTINCT FROM s.sk_dador
                OR t.sk_ponto_recolha IS DISTINCT FROM s.sk_ponto_recolha
                OR t.sk_profissional IS DISTINCT FROM s.sk_profissional
                OR t.sk_resultado_triagem IS DISTINCT FROM s.sk_resultado_triagem
                OR t.qtd_triagens IS DISTINCT FROM s.qtd_triagens
                OR t.apto IS DISTINCT FROM s.apto
                OR t.tempo_espera_min IS DISTINCT FROM s.tempo_espera_min
                OR t.peso_kg IS DISTINCT FROM s.peso_kg
                OR t.hemoglobina_g_dl IS DISTINCT FROM s.hemoglobina_g_dl
                OR t.tensao_sistolica IS DISTINCT FROM s.tensao_sistolica
                OR t.tensao_diastolica IS DISTINCT FROM s.tensao_diastolica) THEN
    UPDATE SET sk_data_triagem = s.sk_data_triagem,
               sk_hora_triagem = s.sk_hora_triagem,
               sk_dador = s.sk_dador,
               sk_ponto_recolha = s.sk_ponto_recolha,
               sk_profissional = s.sk_profissional,
               sk_resultado_triagem = s.sk_resultado_triagem,
               qtd_triagens = s.qtd_triagens,
               apto = s.apto,
               tempo_espera_min = s.tempo_espera_min,
               peso_kg = s.peso_kg,
               hemoglobina_g_dl = s.hemoglobina_g_dl,
               tensao_sistolica = s.tensao_sistolica,
               tensao_diastolica = s.tensao_diastolica
WHEN NOT MATCHED THEN
    INSERT (sk_data_triagem, sk_hora_triagem, sk_dador, sk_ponto_recolha, sk_profissional, sk_resultado_triagem, num_atendimento, qtd_triagens, apto, tempo_espera_min, peso_kg, hemoglobina_g_dl, tensao_sistolica, tensao_diastolica)
    VALUES (s.sk_data_triagem, s.sk_hora_triagem, s.sk_dador, s.sk_ponto_recolha, s.sk_profissional, s.sk_resultado_triagem, s.num_atendimento, s.qtd_triagens, s.apto, s.tempo_espera_min, s.peso_kg, s.hemoglobina_g_dl, s.tensao_sistolica, s.tensao_diastolica)
WHEN NOT MATCHED BY SOURCE THEN
    DELETE;


-- Detalhe 3: colheita. Grao: uma dadiva. So existe linha se houve colheita.
CREATE TABLE IF NOT EXISTS gold.fact_colheita (
    sk_data_colheita    INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_inicio      INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_dador            INT NOT NULL REFERENCES gold.dim_dador (sk_dador),
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_ponto_recolha    INT NOT NULL REFERENCES gold.dim_ponto_recolha (sk_ponto_recolha),
    sk_estado_dadiva    INT NOT NULL REFERENCES gold.dim_estado_dadiva (sk_estado_dadiva),
    num_dadiva          VARCHAR(12) NOT NULL UNIQUE,
    num_atendimento     BIGINT NOT NULL UNIQUE,
    qtd_colheitas       INT NOT NULL DEFAULT 1,
    volume_ml           SMALLINT NOT NULL,
    duracao_min         NUMERIC(4,1) NOT NULL,
    dadiva_completa     INT NOT NULL CHECK (dadiva_completa IN (0, 1)),
    volume_em_falta_ml  SMALLINT NOT NULL
);

CREATE OR REPLACE VIEW stg.fact_colheita (sk_data_colheita, sk_hora_inicio, sk_dador, sk_grupo_sanguineo, sk_ponto_recolha, sk_estado_dadiva, num_dadiva, num_atendimento, qtd_colheitas, volume_ml, duracao_min, dadiva_completa, volume_em_falta_ml) AS
SELECT c.sk_data_colheita::integer AS sk_data_colheita,
       c.sk_hora_inicio::integer AS sk_hora_inicio,
       c.sk_dador::integer AS sk_dador,
       c.sk_grupo_sanguineo::integer AS sk_grupo_sanguineo,
       c.sk_ponto_recolha::integer AS sk_ponto_recolha,
       c.sk_estado_dadiva::integer AS sk_estado_dadiva,
       c.num_dadiva::character varying(12) AS num_dadiva,
       c.num_atendimento::bigint AS num_atendimento,
       c.qtd_colheitas::integer AS qtd_colheitas,
       c.volume_ml::smallint AS volume_ml,
       c.duracao_min::numeric(4,1) AS duracao_min,
       c.dadiva_completa::integer AS dadiva_completa,
       c.volume_em_falta_ml::smallint AS volume_em_falta_ml
FROM (
SELECT to_char(v.data_hora_inicio, 'YYYYMMDD')::int,
       extract(hour from v.data_hora_inicio)::int,
       coalesce(dd.sk_dador, 0),
       g.sk_grupo_sanguineo,
       s.id_posto,
       CASE WHEN v.completa THEN 1 ELSE 2 END,
       v.num_dadiva,
       a.id_atendimento,
       1,
       v.volume_ml,
       v.duracao_min,
       CASE WHEN v.completa THEN 1 ELSE 0 END,
       greatest(450 - v.volume_ml, 0)
FROM silver.sgdd_dadivas v
JOIN silver.sgdd_atendimentos a     ON a.id_atendimento = v.id_atendimento
JOIN silver.sgdd_sessoes_colheita s ON s.id_sessao = a.id_sessao
JOIN silver.sgdd_dadores d          ON d.id_dador = a.id_dador AND d._valido_ate IS NULL
JOIN gold.dim_grupo_sanguineo g     ON g.grupo = d.grupo_sanguineo
LEFT JOIN gold.dim_dador dd ON dd.cod_dador = a.id_dador::text
                           AND v.data_hora_inicio::date BETWEEN dd.data_inicio
                                        AND coalesce(dd.data_fim, DATE '9999-12-31')
) AS c (sk_data_colheita, sk_hora_inicio, sk_dador, sk_grupo_sanguineo, sk_ponto_recolha, sk_estado_dadiva, num_dadiva, num_atendimento, qtd_colheitas, volume_ml, duracao_min, dadiva_completa, volume_em_falta_ml);

MERGE INTO gold.fact_colheita t
USING stg.fact_colheita s
    ON t.num_dadiva = s.num_dadiva
WHEN MATCHED AND (t.sk_data_colheita IS DISTINCT FROM s.sk_data_colheita
                OR t.sk_hora_inicio IS DISTINCT FROM s.sk_hora_inicio
                OR t.sk_dador IS DISTINCT FROM s.sk_dador
                OR t.sk_grupo_sanguineo IS DISTINCT FROM s.sk_grupo_sanguineo
                OR t.sk_ponto_recolha IS DISTINCT FROM s.sk_ponto_recolha
                OR t.sk_estado_dadiva IS DISTINCT FROM s.sk_estado_dadiva
                OR t.num_atendimento IS DISTINCT FROM s.num_atendimento
                OR t.qtd_colheitas IS DISTINCT FROM s.qtd_colheitas
                OR t.volume_ml IS DISTINCT FROM s.volume_ml
                OR t.duracao_min IS DISTINCT FROM s.duracao_min
                OR t.dadiva_completa IS DISTINCT FROM s.dadiva_completa
                OR t.volume_em_falta_ml IS DISTINCT FROM s.volume_em_falta_ml) THEN
    UPDATE SET sk_data_colheita = s.sk_data_colheita,
               sk_hora_inicio = s.sk_hora_inicio,
               sk_dador = s.sk_dador,
               sk_grupo_sanguineo = s.sk_grupo_sanguineo,
               sk_ponto_recolha = s.sk_ponto_recolha,
               sk_estado_dadiva = s.sk_estado_dadiva,
               num_atendimento = s.num_atendimento,
               qtd_colheitas = s.qtd_colheitas,
               volume_ml = s.volume_ml,
               duracao_min = s.duracao_min,
               dadiva_completa = s.dadiva_completa,
               volume_em_falta_ml = s.volume_em_falta_ml
WHEN NOT MATCHED THEN
    INSERT (sk_data_colheita, sk_hora_inicio, sk_dador, sk_grupo_sanguineo, sk_ponto_recolha, sk_estado_dadiva, num_dadiva, num_atendimento, qtd_colheitas, volume_ml, duracao_min, dadiva_completa, volume_em_falta_ml)
    VALUES (s.sk_data_colheita, s.sk_hora_inicio, s.sk_dador, s.sk_grupo_sanguineo, s.sk_ponto_recolha, s.sk_estado_dadiva, s.num_dadiva, s.num_atendimento, s.qtd_colheitas, s.volume_ml, s.duracao_min, s.dadiva_completa, s.volume_em_falta_ml)
WHEN NOT MATCHED BY SOURCE THEN
    DELETE;


-- Detalhe 4: check-out. Grao: a saida do dador.
-- PRESSUPOSTO: nenhuma fonte regista a saida. Deriva-se do fim da colheita
-- mais 15 minutos de recobro; sem colheita, da triagem mais 5 minutos.
CREATE TABLE IF NOT EXISTS gold.fact_check_out (
    sk_data_saida             INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_saida             INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_dador                  INT NOT NULL REFERENCES gold.dim_dador (sk_dador),
    sk_ponto_recolha          INT NOT NULL REFERENCES gold.dim_ponto_recolha (sk_ponto_recolha),
    sk_resultado_atendimento  INT NOT NULL REFERENCES gold.dim_resultado_atendimento (sk_resultado_atendimento),
    num_atendimento           BIGINT NOT NULL UNIQUE,
    qtd_check_outs            INT NOT NULL DEFAULT 1,
    duracao_visita_min        NUMERIC(6,1) NOT NULL
);

CREATE OR REPLACE VIEW stg.fact_check_out (sk_data_saida, sk_hora_saida, sk_dador, sk_ponto_recolha, sk_resultado_atendimento, num_atendimento, qtd_check_outs, duracao_visita_min) AS
SELECT c.sk_data_saida::integer AS sk_data_saida,
       c.sk_hora_saida::integer AS sk_hora_saida,
       c.sk_dador::integer AS sk_dador,
       c.sk_ponto_recolha::integer AS sk_ponto_recolha,
       c.sk_resultado_atendimento::integer AS sk_resultado_atendimento,
       c.num_atendimento::bigint AS num_atendimento,
       c.qtd_check_outs::integer AS qtd_check_outs,
       c.duracao_visita_min::numeric(6,1) AS duracao_visita_min
FROM (
SELECT to_char(saida, 'YYYYMMDD')::int,
       extract(hour from saida)::int,
       coalesce(dd.sk_dador, 0),
       id_posto,
       CASE resultado WHEN 'COMPLETA' THEN 1 WHEN 'INCOMPLETA' THEN 2 ELSE 3 END,
       id_atendimento,
       1,
       round(extract(epoch from (saida - data_hora_chegada)) / 60.0, 1)
FROM (
    SELECT a.id_atendimento, a.id_dador, a.data_hora_chegada, a.resultado, s.id_posto,
           CASE WHEN v.id_dadiva IS NOT NULL
                THEN v.data_hora_inicio + (v.duracao_min || ' minutes')::interval + interval '15 minutes'
                ELSE t.data_hora_triagem + interval '5 minutes'
           END AS saida
    FROM silver.sgdd_atendimentos a
    JOIN silver.sgdd_sessoes_colheita s ON s.id_sessao = a.id_sessao
    JOIN silver.sgdd_triagens t         ON t.id_atendimento = a.id_atendimento
    LEFT JOIN silver.sgdd_dadivas v     ON v.id_atendimento = a.id_atendimento
) AS visitas
LEFT JOIN gold.dim_dador dd ON dd.cod_dador = visitas.id_dador::text
                           AND visitas.data_hora_chegada::date BETWEEN dd.data_inicio
                                        AND coalesce(dd.data_fim, DATE '9999-12-31')
) AS c (sk_data_saida, sk_hora_saida, sk_dador, sk_ponto_recolha, sk_resultado_atendimento, num_atendimento, qtd_check_outs, duracao_visita_min);

MERGE INTO gold.fact_check_out t
USING stg.fact_check_out s
    ON t.num_atendimento = s.num_atendimento
WHEN MATCHED AND (t.sk_data_saida IS DISTINCT FROM s.sk_data_saida
                OR t.sk_hora_saida IS DISTINCT FROM s.sk_hora_saida
                OR t.sk_dador IS DISTINCT FROM s.sk_dador
                OR t.sk_ponto_recolha IS DISTINCT FROM s.sk_ponto_recolha
                OR t.sk_resultado_atendimento IS DISTINCT FROM s.sk_resultado_atendimento
                OR t.qtd_check_outs IS DISTINCT FROM s.qtd_check_outs
                OR t.duracao_visita_min IS DISTINCT FROM s.duracao_visita_min) THEN
    UPDATE SET sk_data_saida = s.sk_data_saida,
               sk_hora_saida = s.sk_hora_saida,
               sk_dador = s.sk_dador,
               sk_ponto_recolha = s.sk_ponto_recolha,
               sk_resultado_atendimento = s.sk_resultado_atendimento,
               qtd_check_outs = s.qtd_check_outs,
               duracao_visita_min = s.duracao_visita_min
WHEN NOT MATCHED THEN
    INSERT (sk_data_saida, sk_hora_saida, sk_dador, sk_ponto_recolha, sk_resultado_atendimento, num_atendimento, qtd_check_outs, duracao_visita_min)
    VALUES (s.sk_data_saida, s.sk_hora_saida, s.sk_dador, s.sk_ponto_recolha, s.sk_resultado_atendimento, s.num_atendimento, s.qtd_check_outs, s.duracao_visita_min)
WHEN NOT MATCHED BY SOURCE THEN
    DELETE;


-- Detalhe 5: suspensao do dador. Grao: uma suspensao.
-- Nas definitivas a data de fim aponta para a linha 0, "Nao aplicavel".
CREATE TABLE IF NOT EXISTS gold.fact_suspensao (
    sk_data_inicio       INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_fim          INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_dador             INT NOT NULL REFERENCES gold.dim_dador (sk_dador),
    sk_motivo_suspensao  INT NOT NULL REFERENCES gold.dim_motivo_suspensao (sk_motivo_suspensao),
    num_suspensao        INT NOT NULL UNIQUE,
    num_atendimento      BIGINT,
    qtd_suspensoes       INT NOT NULL DEFAULT 1,
    definitiva           INT NOT NULL CHECK (definitiva IN (0, 1)),
    dias_suspensao       INT
);

CREATE OR REPLACE VIEW stg.fact_suspensao (sk_data_inicio, sk_data_fim, sk_dador, sk_motivo_suspensao, num_suspensao, num_atendimento, qtd_suspensoes, definitiva, dias_suspensao) AS
SELECT c.sk_data_inicio::integer AS sk_data_inicio,
       c.sk_data_fim::integer AS sk_data_fim,
       c.sk_dador::integer AS sk_dador,
       c.sk_motivo_suspensao::integer AS sk_motivo_suspensao,
       c.num_suspensao::integer AS num_suspensao,
       c.num_atendimento::bigint AS num_atendimento,
       c.qtd_suspensoes::integer AS qtd_suspensoes,
       c.definitiva::integer AS definitiva,
       c.dias_suspensao::integer AS dias_suspensao
FROM (
SELECT to_char(x.data_inicio, 'YYYYMMDD')::int,
       coalesce(to_char(x.data_fim, 'YYYYMMDD')::int, 0),
       coalesce(dd.sk_dador, 0),
       ms.sk_motivo_suspensao,
       x.id_suspensao,
       x.id_atendimento,
       1,
       CASE WHEN x.tipo = 'DEFINITIVA' THEN 1 ELSE 0 END,
       x.data_fim - x.data_inicio
FROM silver.sgdd_suspensoes x
JOIN gold.dim_motivo_suspensao ms ON ms.tipo = x.tipo
                                 AND ms.motivo = coalesce(x.motivo, 'Não indicado')
LEFT JOIN gold.dim_dador dd ON dd.cod_dador = x.id_dador::text
                           AND x.data_inicio BETWEEN dd.data_inicio
                                        AND coalesce(dd.data_fim, DATE '9999-12-31')
) AS c (sk_data_inicio, sk_data_fim, sk_dador, sk_motivo_suspensao, num_suspensao, num_atendimento, qtd_suspensoes, definitiva, dias_suspensao);

MERGE INTO gold.fact_suspensao t
USING stg.fact_suspensao s
    ON t.num_suspensao = s.num_suspensao
WHEN MATCHED AND (t.sk_data_inicio IS DISTINCT FROM s.sk_data_inicio
                OR t.sk_data_fim IS DISTINCT FROM s.sk_data_fim
                OR t.sk_dador IS DISTINCT FROM s.sk_dador
                OR t.sk_motivo_suspensao IS DISTINCT FROM s.sk_motivo_suspensao
                OR t.num_atendimento IS DISTINCT FROM s.num_atendimento
                OR t.qtd_suspensoes IS DISTINCT FROM s.qtd_suspensoes
                OR t.definitiva IS DISTINCT FROM s.definitiva
                OR t.dias_suspensao IS DISTINCT FROM s.dias_suspensao) THEN
    UPDATE SET sk_data_inicio = s.sk_data_inicio,
               sk_data_fim = s.sk_data_fim,
               sk_dador = s.sk_dador,
               sk_motivo_suspensao = s.sk_motivo_suspensao,
               num_atendimento = s.num_atendimento,
               qtd_suspensoes = s.qtd_suspensoes,
               definitiva = s.definitiva,
               dias_suspensao = s.dias_suspensao
WHEN NOT MATCHED THEN
    INSERT (sk_data_inicio, sk_data_fim, sk_dador, sk_motivo_suspensao, num_suspensao, num_atendimento, qtd_suspensoes, definitiva, dias_suspensao)
    VALUES (s.sk_data_inicio, s.sk_data_fim, s.sk_dador, s.sk_motivo_suspensao, s.num_suspensao, s.num_atendimento, s.qtd_suspensoes, s.definitiva, s.dias_suspensao)
WHEN NOT MATCHED BY SOURCE THEN
    DELETE;


-- Tabela principal da cadeia 1. Grao: a visita completa de um dador.
-- Snapshot acumulado: uma linha por atendimento, com os cinco marcos lado a
-- lado. Nao le a Silver para as dimensoes nem para o funil: junta os cinco
-- factos de detalhe pelo num_atendimento, que e a dimensao degenerada que os
-- liga. So vai a Silver buscar os instantes necessarios aos tempos de ciclo.
-- Marco que nao aconteceu aponta para a linha 0 da dim_data, "Nao aplicavel".
CREATE TABLE IF NOT EXISTS gold.fact_dadiva (
    sk_data_chegada           INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_chegada           INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_data_triagem           INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_colheita          INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_saida             INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_rececao           INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_dador                  INT NOT NULL REFERENCES gold.dim_dador (sk_dador),
    sk_ponto_recolha          INT NOT NULL REFERENCES gold.dim_ponto_recolha (sk_ponto_recolha),
    sk_grupo_sanguineo        INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_resultado_triagem      INT NOT NULL REFERENCES gold.dim_resultado_triagem (sk_resultado_triagem),
    sk_estado_dadiva          INT NOT NULL REFERENCES gold.dim_estado_dadiva (sk_estado_dadiva),
    sk_conformidade           INT NOT NULL REFERENCES gold.dim_conformidade (sk_conformidade),
    sk_resultado_atendimento  INT NOT NULL REFERENCES gold.dim_resultado_atendimento (sk_resultado_atendimento),
    num_atendimento           BIGINT NOT NULL PRIMARY KEY,
    num_sessao                INT NOT NULL,
    num_dadiva                VARCHAR(12),
    -- funil: cada medida e 0 ou 1 e soma-se em qualquer dimensao
    qtd_atendimentos          INT NOT NULL DEFAULT 1,
    passou_triagem            INT NOT NULL CHECK (passou_triagem  IN (0, 1)),
    deu_sangue                INT NOT NULL CHECK (deu_sangue      IN (0, 1)),
    dadiva_completa           INT NOT NULL CHECK (dadiva_completa IN (0, 1)),
    saco_conforme             INT NOT NULL CHECK (saco_conforme   IN (0, 1)),
    volume_ml                 SMALLINT NOT NULL,
    -- tempos entre marcos; vazios quando o marco nao aconteceu
    min_chegada_triagem       NUMERIC(6,1),
    min_triagem_colheita      NUMERIC(6,1),
    min_colheita_saida        NUMERIC(6,1),
    min_visita_total          NUMERIC(6,1) NOT NULL,
    horas_colheita_rececao    NUMERIC(6,1)
);

CREATE OR REPLACE VIEW stg.fact_dadiva (sk_data_chegada, sk_hora_chegada, sk_data_triagem, sk_data_colheita, sk_data_saida, sk_data_rececao, sk_dador, sk_ponto_recolha, sk_grupo_sanguineo, sk_resultado_triagem, sk_estado_dadiva, sk_conformidade, sk_resultado_atendimento, num_atendimento, num_sessao, num_dadiva, qtd_atendimentos, passou_triagem, deu_sangue, dadiva_completa, saco_conforme, volume_ml, min_chegada_triagem, min_triagem_colheita, min_colheita_saida, min_visita_total, horas_colheita_rececao) AS
SELECT c.sk_data_chegada::integer AS sk_data_chegada,
       c.sk_hora_chegada::integer AS sk_hora_chegada,
       c.sk_data_triagem::integer AS sk_data_triagem,
       c.sk_data_colheita::integer AS sk_data_colheita,
       c.sk_data_saida::integer AS sk_data_saida,
       c.sk_data_rececao::integer AS sk_data_rececao,
       c.sk_dador::integer AS sk_dador,
       c.sk_ponto_recolha::integer AS sk_ponto_recolha,
       c.sk_grupo_sanguineo::integer AS sk_grupo_sanguineo,
       c.sk_resultado_triagem::integer AS sk_resultado_triagem,
       c.sk_estado_dadiva::integer AS sk_estado_dadiva,
       c.sk_conformidade::integer AS sk_conformidade,
       c.sk_resultado_atendimento::integer AS sk_resultado_atendimento,
       c.num_atendimento::bigint AS num_atendimento,
       c.num_sessao::integer AS num_sessao,
       c.num_dadiva::character varying(12) AS num_dadiva,
       c.qtd_atendimentos::integer AS qtd_atendimentos,
       c.passou_triagem::integer AS passou_triagem,
       c.deu_sangue::integer AS deu_sangue,
       c.dadiva_completa::integer AS dadiva_completa,
       c.saco_conforme::integer AS saco_conforme,
       c.volume_ml::smallint AS volume_ml,
       c.min_chegada_triagem::numeric(6,1) AS min_chegada_triagem,
       c.min_triagem_colheita::numeric(6,1) AS min_triagem_colheita,
       c.min_colheita_saida::numeric(6,1) AS min_colheita_saida,
       c.min_visita_total::numeric(6,1) AS min_visita_total,
       c.horas_colheita_rececao::numeric(6,1) AS horas_colheita_rececao
FROM (
SELECT ci.sk_data_chegada,
       ci.sk_hora_chegada,
       coalesce(tr.sk_data_triagem, 0),
       coalesce(co.sk_data_colheita, 0),
       coalesce(cs.sk_data_saida, 0),
       coalesce(to_char(r.data_hora_rececao, 'YYYYMMDD')::int, 0),
       ci.sk_dador,
       ci.sk_ponto_recolha,
       g.sk_grupo_sanguineo,
       coalesce(tr.sk_resultado_triagem, 0),
       coalesce(co.sk_estado_dadiva, 0),
       coalesce(cf.sk_conformidade, 0),
       coalesce(cs.sk_resultado_atendimento, 3),
       ci.num_atendimento,
       ci.num_sessao,
       co.num_dadiva,
       1,
       coalesce(tr.apto, 0),
       CASE WHEN co.num_atendimento IS NOT NULL THEN 1 ELSE 0 END,
       coalesce(co.dadiva_completa, 0),
       CASE WHEN r.conforme THEN 1 ELSE 0 END,
       coalesce(co.volume_ml, 0),
       tr.tempo_espera_min,
       round(extract(epoch from (v.data_hora_inicio - t.data_hora_triagem)) / 60.0, 1),
       co.duracao_min + 15,
       coalesce(cs.duracao_visita_min, 0),
       round(extract(epoch from (r.data_hora_rececao - v.data_hora_inicio)) / 3600.0, 1)
FROM gold.fact_check_in ci
LEFT JOIN gold.fact_triagem   tr ON tr.num_atendimento = ci.num_atendimento
LEFT JOIN gold.fact_colheita  co ON co.num_atendimento = ci.num_atendimento
LEFT JOIN gold.fact_check_out cs ON cs.num_atendimento = ci.num_atendimento
JOIN gold.dim_dador dd           ON dd.sk_dador = ci.sk_dador
JOIN gold.dim_grupo_sanguineo g  ON g.grupo = dd.grupo_sanguineo
-- a Silver entra so para os instantes que os factos de detalhe nao guardam
LEFT JOIN silver.sgdd_triagens t ON t.id_atendimento = ci.num_atendimento
LEFT JOIN silver.sgdd_dadivas  v ON v.id_atendimento = ci.num_atendimento
LEFT JOIN silver.sil_rececoes  r ON r.num_dadiva = co.num_dadiva
LEFT JOIN gold.dim_conformidade cf ON cf.conforme = r.conforme
                                  AND cf.motivo_nao_conformidade = coalesce(r.observacoes, 'Não aplicável')
) AS c (sk_data_chegada, sk_hora_chegada, sk_data_triagem, sk_data_colheita, sk_data_saida, sk_data_rececao, sk_dador, sk_ponto_recolha, sk_grupo_sanguineo, sk_resultado_triagem, sk_estado_dadiva, sk_conformidade, sk_resultado_atendimento, num_atendimento, num_sessao, num_dadiva, qtd_atendimentos, passou_triagem, deu_sangue, dadiva_completa, saco_conforme, volume_ml, min_chegada_triagem, min_triagem_colheita, min_colheita_saida, min_visita_total, horas_colheita_rececao);

MERGE INTO gold.fact_dadiva t
USING stg.fact_dadiva s
    ON t.num_atendimento = s.num_atendimento
WHEN MATCHED AND (t.sk_data_chegada IS DISTINCT FROM s.sk_data_chegada
                OR t.sk_hora_chegada IS DISTINCT FROM s.sk_hora_chegada
                OR t.sk_data_triagem IS DISTINCT FROM s.sk_data_triagem
                OR t.sk_data_colheita IS DISTINCT FROM s.sk_data_colheita
                OR t.sk_data_saida IS DISTINCT FROM s.sk_data_saida
                OR t.sk_data_rececao IS DISTINCT FROM s.sk_data_rececao
                OR t.sk_dador IS DISTINCT FROM s.sk_dador
                OR t.sk_ponto_recolha IS DISTINCT FROM s.sk_ponto_recolha
                OR t.sk_grupo_sanguineo IS DISTINCT FROM s.sk_grupo_sanguineo
                OR t.sk_resultado_triagem IS DISTINCT FROM s.sk_resultado_triagem
                OR t.sk_estado_dadiva IS DISTINCT FROM s.sk_estado_dadiva
                OR t.sk_conformidade IS DISTINCT FROM s.sk_conformidade
                OR t.sk_resultado_atendimento IS DISTINCT FROM s.sk_resultado_atendimento
                OR t.num_sessao IS DISTINCT FROM s.num_sessao
                OR t.num_dadiva IS DISTINCT FROM s.num_dadiva
                OR t.qtd_atendimentos IS DISTINCT FROM s.qtd_atendimentos
                OR t.passou_triagem IS DISTINCT FROM s.passou_triagem
                OR t.deu_sangue IS DISTINCT FROM s.deu_sangue
                OR t.dadiva_completa IS DISTINCT FROM s.dadiva_completa
                OR t.saco_conforme IS DISTINCT FROM s.saco_conforme
                OR t.volume_ml IS DISTINCT FROM s.volume_ml
                OR t.min_chegada_triagem IS DISTINCT FROM s.min_chegada_triagem
                OR t.min_triagem_colheita IS DISTINCT FROM s.min_triagem_colheita
                OR t.min_colheita_saida IS DISTINCT FROM s.min_colheita_saida
                OR t.min_visita_total IS DISTINCT FROM s.min_visita_total
                OR t.horas_colheita_rececao IS DISTINCT FROM s.horas_colheita_rececao) THEN
    UPDATE SET sk_data_chegada = s.sk_data_chegada,
               sk_hora_chegada = s.sk_hora_chegada,
               sk_data_triagem = s.sk_data_triagem,
               sk_data_colheita = s.sk_data_colheita,
               sk_data_saida = s.sk_data_saida,
               sk_data_rececao = s.sk_data_rececao,
               sk_dador = s.sk_dador,
               sk_ponto_recolha = s.sk_ponto_recolha,
               sk_grupo_sanguineo = s.sk_grupo_sanguineo,
               sk_resultado_triagem = s.sk_resultado_triagem,
               sk_estado_dadiva = s.sk_estado_dadiva,
               sk_conformidade = s.sk_conformidade,
               sk_resultado_atendimento = s.sk_resultado_atendimento,
               num_sessao = s.num_sessao,
               num_dadiva = s.num_dadiva,
               qtd_atendimentos = s.qtd_atendimentos,
               passou_triagem = s.passou_triagem,
               deu_sangue = s.deu_sangue,
               dadiva_completa = s.dadiva_completa,
               saco_conforme = s.saco_conforme,
               volume_ml = s.volume_ml,
               min_chegada_triagem = s.min_chegada_triagem,
               min_triagem_colheita = s.min_triagem_colheita,
               min_colheita_saida = s.min_colheita_saida,
               min_visita_total = s.min_visita_total,
               horas_colheita_rececao = s.horas_colheita_rececao
WHEN NOT MATCHED THEN
    INSERT (sk_data_chegada, sk_hora_chegada, sk_data_triagem, sk_data_colheita, sk_data_saida, sk_data_rececao, sk_dador, sk_ponto_recolha, sk_grupo_sanguineo, sk_resultado_triagem, sk_estado_dadiva, sk_conformidade, sk_resultado_atendimento, num_atendimento, num_sessao, num_dadiva, qtd_atendimentos, passou_triagem, deu_sangue, dadiva_completa, saco_conforme, volume_ml, min_chegada_triagem, min_triagem_colheita, min_colheita_saida, min_visita_total, horas_colheita_rececao)
    VALUES (s.sk_data_chegada, s.sk_hora_chegada, s.sk_data_triagem, s.sk_data_colheita, s.sk_data_saida, s.sk_data_rececao, s.sk_dador, s.sk_ponto_recolha, s.sk_grupo_sanguineo, s.sk_resultado_triagem, s.sk_estado_dadiva, s.sk_conformidade, s.sk_resultado_atendimento, s.num_atendimento, s.num_sessao, s.num_dadiva, s.qtd_atendimentos, s.passou_triagem, s.deu_sangue, s.dadiva_completa, s.saco_conforme, s.volume_ml, s.min_chegada_triagem, s.min_triagem_colheita, s.min_colheita_saida, s.min_visita_total, s.horas_colheita_rececao)
WHEN NOT MATCHED BY SOURCE THEN
    DELETE;


-- ============================================================
-- 3. Cadeia 2: o produto
-- ============================================================
-- Do saco que sai do posto ate a unidade de componente registada em stock.
-- ATENCAO: no passo da reparticao muda o grao. Ate la conta-se por dadiva,
-- a partir dali conta-se por unidade de componente.

-- Teste de despiste (junk). O ABO_RH nao reprova: so confirma o grupo.
CREATE TABLE IF NOT EXISTS gold.dim_teste (
    sk_teste    INT PRIMARY KEY,
    tipo_teste  VARCHAR(8) NOT NULL,
    resultado   VARCHAR(10) NOT NULL,
    reprova     BOOLEAN NOT NULL
);

CREATE OR REPLACE VIEW stg.dim_teste (sk_teste, tipo_teste, resultado, reprova) AS
SELECT c.sk_teste::integer AS sk_teste,
       c.tipo_teste::character varying(8) AS tipo_teste,
       c.resultado::character varying(10) AS resultado,
       c.reprova::boolean AS reprova
FROM (
SELECT row_number() OVER (ORDER BY tipo_teste, resultado),
       tipo_teste, resultado,
       (tipo_teste <> 'ABO_RH' AND resultado = 'POSITIVO')
FROM (SELECT DISTINCT tipo_teste, resultado FROM silver.sil_analises) AS testes
) AS c (sk_teste, tipo_teste, resultado, reprova);

MERGE INTO gold.dim_teste t
USING stg.dim_teste s
    ON t.sk_teste = s.sk_teste
WHEN MATCHED AND (t.tipo_teste IS DISTINCT FROM s.tipo_teste
                OR t.resultado IS DISTINCT FROM s.resultado
                OR t.reprova IS DISTINCT FROM s.reprova) THEN
    UPDATE SET tipo_teste = s.tipo_teste,
               resultado = s.resultado,
               reprova = s.reprova
WHEN NOT MATCHED THEN
    INSERT (sk_teste, tipo_teste, resultado, reprova)
    VALUES (s.sk_teste, s.tipo_teste, s.resultado, s.reprova)
WHEN NOT MATCHED BY SOURCE AND t.sk_teste > 0 THEN
    DELETE;


-- Estado da unidade no laboratorio (junk).
CREATE TABLE IF NOT EXISTS gold.dim_estado_unidade (
    sk_estado_unidade  INT PRIMARY KEY,
    estado             VARCHAR(10) NOT NULL,
    motivo_rejeicao    VARCHAR(60) NOT NULL
);

CREATE OR REPLACE VIEW stg.dim_estado_unidade (sk_estado_unidade, estado, motivo_rejeicao) AS
SELECT c.sk_estado_unidade::integer AS sk_estado_unidade,
       c.estado::character varying(10) AS estado,
       c.motivo_rejeicao::character varying(60) AS motivo_rejeicao
FROM (
SELECT row_number() OVER (ORDER BY estado, motivo), estado, motivo
FROM (
    SELECT DISTINCT estado, coalesce(motivo_rejeicao, 'Não aplicável') AS motivo
    FROM silver.sil_unidades
) AS combinacoes
) AS c (sk_estado_unidade, estado, motivo_rejeicao);

MERGE INTO gold.dim_estado_unidade t
USING stg.dim_estado_unidade s
    ON t.sk_estado_unidade = s.sk_estado_unidade
WHEN MATCHED AND (t.estado IS DISTINCT FROM s.estado
                OR t.motivo_rejeicao IS DISTINCT FROM s.motivo_rejeicao) THEN
    UPDATE SET estado = s.estado,
               motivo_rejeicao = s.motivo_rejeicao
WHEN NOT MATCHED THEN
    INSERT (sk_estado_unidade, estado, motivo_rejeicao)
    VALUES (s.sk_estado_unidade, s.estado, s.motivo_rejeicao)
WHEN NOT MATCHED BY SOURCE AND t.sk_estado_unidade > 0 THEN
    DELETE;


-- Detalhe 1: envio do saco para o laboratorio. Grao: uma dadiva.
-- PRESSUPOSTO: nao ha guia de transporte em fonte nenhuma. O instante do
-- envio deriva-se da hora de fim da sessao de colheita.
CREATE TABLE IF NOT EXISTS gold.fact_envio (
    sk_data_envio         INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_envio         INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_data_colheita      INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_grupo_sanguineo    INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_ponto_recolha      INT NOT NULL REFERENCES gold.dim_ponto_recolha (sk_ponto_recolha),
    num_dadiva            VARCHAR(12) NOT NULL UNIQUE,
    num_sessao            INT NOT NULL,
    qtd_envios            INT NOT NULL DEFAULT 1,
    volume_ml             SMALLINT NOT NULL,
    horas_desde_colheita  NUMERIC(6,1) NOT NULL
);

CREATE OR REPLACE VIEW stg.fact_envio (sk_data_envio, sk_hora_envio, sk_data_colheita, sk_grupo_sanguineo, sk_ponto_recolha, num_dadiva, num_sessao, qtd_envios, volume_ml, horas_desde_colheita) AS
SELECT c.sk_data_envio::integer AS sk_data_envio,
       c.sk_hora_envio::integer AS sk_hora_envio,
       c.sk_data_colheita::integer AS sk_data_colheita,
       c.sk_grupo_sanguineo::integer AS sk_grupo_sanguineo,
       c.sk_ponto_recolha::integer AS sk_ponto_recolha,
       c.num_dadiva::character varying(12) AS num_dadiva,
       c.num_sessao::integer AS num_sessao,
       c.qtd_envios::integer AS qtd_envios,
       c.volume_ml::smallint AS volume_ml,
       c.horas_desde_colheita::numeric(6,1) AS horas_desde_colheita
FROM (
SELECT to_char(s.data_sessao + s.hora_fim, 'YYYYMMDD')::int,
       extract(hour from s.hora_fim)::int,
       to_char(v.data_hora_inicio, 'YYYYMMDD')::int,
       g.sk_grupo_sanguineo,
       s.id_posto,
       v.num_dadiva,
       s.id_sessao,
       1,
       v.volume_ml,
       greatest(round(extract(epoch from ((s.data_sessao + s.hora_fim) - v.data_hora_inicio)) / 3600.0, 1), 0)
FROM silver.sgdd_dadivas v
JOIN silver.sgdd_atendimentos a     ON a.id_atendimento = v.id_atendimento
JOIN silver.sgdd_sessoes_colheita s ON s.id_sessao = a.id_sessao
JOIN silver.sgdd_dadores d          ON d.id_dador = a.id_dador AND d._valido_ate IS NULL
JOIN gold.dim_grupo_sanguineo g     ON g.grupo = d.grupo_sanguineo
) AS c (sk_data_envio, sk_hora_envio, sk_data_colheita, sk_grupo_sanguineo, sk_ponto_recolha, num_dadiva, num_sessao, qtd_envios, volume_ml, horas_desde_colheita);

MERGE INTO gold.fact_envio t
USING stg.fact_envio s
    ON t.num_dadiva = s.num_dadiva
WHEN MATCHED AND (t.sk_data_envio IS DISTINCT FROM s.sk_data_envio
                OR t.sk_hora_envio IS DISTINCT FROM s.sk_hora_envio
                OR t.sk_data_colheita IS DISTINCT FROM s.sk_data_colheita
                OR t.sk_grupo_sanguineo IS DISTINCT FROM s.sk_grupo_sanguineo
                OR t.sk_ponto_recolha IS DISTINCT FROM s.sk_ponto_recolha
                OR t.num_sessao IS DISTINCT FROM s.num_sessao
                OR t.qtd_envios IS DISTINCT FROM s.qtd_envios
                OR t.volume_ml IS DISTINCT FROM s.volume_ml
                OR t.horas_desde_colheita IS DISTINCT FROM s.horas_desde_colheita) THEN
    UPDATE SET sk_data_envio = s.sk_data_envio,
               sk_hora_envio = s.sk_hora_envio,
               sk_data_colheita = s.sk_data_colheita,
               sk_grupo_sanguineo = s.sk_grupo_sanguineo,
               sk_ponto_recolha = s.sk_ponto_recolha,
               num_sessao = s.num_sessao,
               qtd_envios = s.qtd_envios,
               volume_ml = s.volume_ml,
               horas_desde_colheita = s.horas_desde_colheita
WHEN NOT MATCHED THEN
    INSERT (sk_data_envio, sk_hora_envio, sk_data_colheita, sk_grupo_sanguineo, sk_ponto_recolha, num_dadiva, num_sessao, qtd_envios, volume_ml, horas_desde_colheita)
    VALUES (s.sk_data_envio, s.sk_hora_envio, s.sk_data_colheita, s.sk_grupo_sanguineo, s.sk_ponto_recolha, s.num_dadiva, s.num_sessao, s.qtd_envios, s.volume_ml, s.horas_desde_colheita)
WHEN NOT MATCHED BY SOURCE THEN
    DELETE;


-- Detalhe 2: chegada ao laboratorio. Grao: uma dadiva recebida.
-- Nao tem dim_dador de proposito: a partir daqui o saco e anonimo.
CREATE TABLE IF NOT EXISTS gold.fact_chegada (
    sk_data_chegada     INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_chegada     INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_data_colheita    INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_ponto_recolha    INT NOT NULL REFERENCES gold.dim_ponto_recolha (sk_ponto_recolha),
    sk_conformidade     INT NOT NULL REFERENCES gold.dim_conformidade (sk_conformidade),
    num_dadiva          VARCHAR(12) NOT NULL UNIQUE,
    qtd_chegadas        INT NOT NULL DEFAULT 1,
    volume_colhido_ml   SMALLINT NOT NULL,
    volume_recebido_ml  SMALLINT NOT NULL,
    volume_perdido_ml   SMALLINT NOT NULL,
    conforme            INT NOT NULL CHECK (conforme IN (0, 1)),
    horas_transporte    NUMERIC(6,1) NOT NULL
);

CREATE OR REPLACE VIEW stg.fact_chegada (sk_data_chegada, sk_hora_chegada, sk_data_colheita, sk_grupo_sanguineo, sk_ponto_recolha, sk_conformidade, num_dadiva, qtd_chegadas, volume_colhido_ml, volume_recebido_ml, volume_perdido_ml, conforme, horas_transporte) AS
SELECT c.sk_data_chegada::integer AS sk_data_chegada,
       c.sk_hora_chegada::integer AS sk_hora_chegada,
       c.sk_data_colheita::integer AS sk_data_colheita,
       c.sk_grupo_sanguineo::integer AS sk_grupo_sanguineo,
       c.sk_ponto_recolha::integer AS sk_ponto_recolha,
       c.sk_conformidade::integer AS sk_conformidade,
       c.num_dadiva::character varying(12) AS num_dadiva,
       c.qtd_chegadas::integer AS qtd_chegadas,
       c.volume_colhido_ml::smallint AS volume_colhido_ml,
       c.volume_recebido_ml::smallint AS volume_recebido_ml,
       c.volume_perdido_ml::smallint AS volume_perdido_ml,
       c.conforme::integer AS conforme,
       c.horas_transporte::numeric(6,1) AS horas_transporte
FROM (
SELECT to_char(r.data_hora_rececao, 'YYYYMMDD')::int,
       extract(hour from r.data_hora_rececao)::int,
       to_char(v.data_hora_inicio, 'YYYYMMDD')::int,
       g.sk_grupo_sanguineo,
       s.id_posto,
       cf.sk_conformidade,
       r.num_dadiva,
       1,
       v.volume_ml,
       r.volume_ml,
       greatest(v.volume_ml - r.volume_ml, 0),
       CASE WHEN r.conforme THEN 1 ELSE 0 END,
       greatest(round(extract(epoch from (r.data_hora_rececao - (s.data_sessao + s.hora_fim))) / 3600.0, 1), 0)
FROM silver.sil_rececoes r
JOIN silver.sgdd_dadivas v          ON v.num_dadiva = r.num_dadiva
JOIN silver.sgdd_atendimentos a     ON a.id_atendimento = v.id_atendimento
JOIN silver.sgdd_sessoes_colheita s ON s.id_sessao = a.id_sessao
JOIN silver.sgdd_dadores d          ON d.id_dador = a.id_dador AND d._valido_ate IS NULL
JOIN gold.dim_grupo_sanguineo g     ON g.grupo = d.grupo_sanguineo
JOIN gold.dim_conformidade cf       ON cf.conforme = r.conforme
                                   AND cf.motivo_nao_conformidade = coalesce(r.observacoes, 'Não aplicável')
) AS c (sk_data_chegada, sk_hora_chegada, sk_data_colheita, sk_grupo_sanguineo, sk_ponto_recolha, sk_conformidade, num_dadiva, qtd_chegadas, volume_colhido_ml, volume_recebido_ml, volume_perdido_ml, conforme, horas_transporte);

MERGE INTO gold.fact_chegada t
USING stg.fact_chegada s
    ON t.num_dadiva = s.num_dadiva
WHEN MATCHED AND (t.sk_data_chegada IS DISTINCT FROM s.sk_data_chegada
                OR t.sk_hora_chegada IS DISTINCT FROM s.sk_hora_chegada
                OR t.sk_data_colheita IS DISTINCT FROM s.sk_data_colheita
                OR t.sk_grupo_sanguineo IS DISTINCT FROM s.sk_grupo_sanguineo
                OR t.sk_ponto_recolha IS DISTINCT FROM s.sk_ponto_recolha
                OR t.sk_conformidade IS DISTINCT FROM s.sk_conformidade
                OR t.qtd_chegadas IS DISTINCT FROM s.qtd_chegadas
                OR t.volume_colhido_ml IS DISTINCT FROM s.volume_colhido_ml
                OR t.volume_recebido_ml IS DISTINCT FROM s.volume_recebido_ml
                OR t.volume_perdido_ml IS DISTINCT FROM s.volume_perdido_ml
                OR t.conforme IS DISTINCT FROM s.conforme
                OR t.horas_transporte IS DISTINCT FROM s.horas_transporte) THEN
    UPDATE SET sk_data_chegada = s.sk_data_chegada,
               sk_hora_chegada = s.sk_hora_chegada,
               sk_data_colheita = s.sk_data_colheita,
               sk_grupo_sanguineo = s.sk_grupo_sanguineo,
               sk_ponto_recolha = s.sk_ponto_recolha,
               sk_conformidade = s.sk_conformidade,
               qtd_chegadas = s.qtd_chegadas,
               volume_colhido_ml = s.volume_colhido_ml,
               volume_recebido_ml = s.volume_recebido_ml,
               volume_perdido_ml = s.volume_perdido_ml,
               conforme = s.conforme,
               horas_transporte = s.horas_transporte
WHEN NOT MATCHED THEN
    INSERT (sk_data_chegada, sk_hora_chegada, sk_data_colheita, sk_grupo_sanguineo, sk_ponto_recolha, sk_conformidade, num_dadiva, qtd_chegadas, volume_colhido_ml, volume_recebido_ml, volume_perdido_ml, conforme, horas_transporte)
    VALUES (s.sk_data_chegada, s.sk_hora_chegada, s.sk_data_colheita, s.sk_grupo_sanguineo, s.sk_ponto_recolha, s.sk_conformidade, s.num_dadiva, s.qtd_chegadas, s.volume_colhido_ml, s.volume_recebido_ml, s.volume_perdido_ml, s.conforme, s.horas_transporte)
WHEN NOT MATCHED BY SOURCE THEN
    DELETE;


-- Detalhe 3: analise de despiste. Grao: um teste a uma dadiva.
-- Cinco linhas por dadiva, uma por teste.
CREATE TABLE IF NOT EXISTS gold.fact_analise (
    sk_data_resultado    INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_resultado    INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_teste             INT NOT NULL REFERENCES gold.dim_teste (sk_teste),
    sk_profissional      INT NOT NULL REFERENCES gold.dim_profissional (sk_profissional),
    sk_grupo_sanguineo   INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    num_analise          BIGINT NOT NULL UNIQUE,
    num_dadiva           VARCHAR(12) NOT NULL,
    qtd_analises         INT NOT NULL DEFAULT 1,
    reprovou             INT NOT NULL CHECK (reprovou IN (0, 1)),
    horas_desde_chegada  NUMERIC(6,1) NOT NULL
);

CREATE OR REPLACE VIEW stg.fact_analise (sk_data_resultado, sk_hora_resultado, sk_teste, sk_profissional, sk_grupo_sanguineo, num_analise, num_dadiva, qtd_analises, reprovou, horas_desde_chegada) AS
SELECT c.sk_data_resultado::integer AS sk_data_resultado,
       c.sk_hora_resultado::integer AS sk_hora_resultado,
       c.sk_teste::integer AS sk_teste,
       c.sk_profissional::integer AS sk_profissional,
       c.sk_grupo_sanguineo::integer AS sk_grupo_sanguineo,
       c.num_analise::bigint AS num_analise,
       c.num_dadiva::character varying(12) AS num_dadiva,
       c.qtd_analises::integer AS qtd_analises,
       c.reprovou::integer AS reprovou,
       c.horas_desde_chegada::numeric(6,1) AS horas_desde_chegada
FROM (
SELECT to_char(an.data_hora_resultado, 'YYYYMMDD')::int,
       extract(hour from an.data_hora_resultado)::int,
       te.sk_teste,
       pr.sk_profissional,
       g.sk_grupo_sanguineo,
       an.id_analise,
       an.num_dadiva,
       1,
       CASE WHEN te.reprova THEN 1 ELSE 0 END,
       greatest(round(extract(epoch from (an.data_hora_resultado - r.data_hora_rececao)) / 3600.0, 1), 0)
FROM silver.sil_analises an
JOIN silver.sil_rececoes r      ON r.num_dadiva = an.num_dadiva
JOIN silver.sgdd_dadivas v      ON v.num_dadiva = an.num_dadiva
JOIN silver.sgdd_atendimentos a ON a.id_atendimento = v.id_atendimento
JOIN silver.sgdd_dadores d      ON d.id_dador = a.id_dador AND d._valido_ate IS NULL
JOIN gold.dim_grupo_sanguineo g ON g.grupo = d.grupo_sanguineo
JOIN gold.dim_teste te          ON te.tipo_teste = an.tipo_teste AND te.resultado = an.resultado
JOIN gold.dim_profissional pr   ON pr.cod_profissional = an.cod_tecnico
) AS c (sk_data_resultado, sk_hora_resultado, sk_teste, sk_profissional, sk_grupo_sanguineo, num_analise, num_dadiva, qtd_analises, reprovou, horas_desde_chegada);

MERGE INTO gold.fact_analise t
USING stg.fact_analise s
    ON t.num_analise = s.num_analise
WHEN MATCHED AND (t.sk_data_resultado IS DISTINCT FROM s.sk_data_resultado
                OR t.sk_hora_resultado IS DISTINCT FROM s.sk_hora_resultado
                OR t.sk_teste IS DISTINCT FROM s.sk_teste
                OR t.sk_profissional IS DISTINCT FROM s.sk_profissional
                OR t.sk_grupo_sanguineo IS DISTINCT FROM s.sk_grupo_sanguineo
                OR t.num_dadiva IS DISTINCT FROM s.num_dadiva
                OR t.qtd_analises IS DISTINCT FROM s.qtd_analises
                OR t.reprovou IS DISTINCT FROM s.reprovou
                OR t.horas_desde_chegada IS DISTINCT FROM s.horas_desde_chegada) THEN
    UPDATE SET sk_data_resultado = s.sk_data_resultado,
               sk_hora_resultado = s.sk_hora_resultado,
               sk_teste = s.sk_teste,
               sk_profissional = s.sk_profissional,
               sk_grupo_sanguineo = s.sk_grupo_sanguineo,
               num_dadiva = s.num_dadiva,
               qtd_analises = s.qtd_analises,
               reprovou = s.reprovou,
               horas_desde_chegada = s.horas_desde_chegada
WHEN NOT MATCHED THEN
    INSERT (sk_data_resultado, sk_hora_resultado, sk_teste, sk_profissional, sk_grupo_sanguineo, num_analise, num_dadiva, qtd_analises, reprovou, horas_desde_chegada)
    VALUES (s.sk_data_resultado, s.sk_hora_resultado, s.sk_teste, s.sk_profissional, s.sk_grupo_sanguineo, s.num_analise, s.num_dadiva, s.qtd_analises, s.reprovou, s.horas_desde_chegada)
WHEN NOT MATCHED BY SOURCE THEN
    DELETE;


-- Detalhe 4: reparticao em componentes. AQUI MUDA O GRAO.
-- Grao: uma unidade de componente. Uma dadiva da globulos e plasma;
-- quatro dadivas dao uma pool de plaquetas, que fica sem dadiva de origem.
CREATE TABLE IF NOT EXISTS gold.fact_reparticao (
    sk_data_producao     INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_producao     INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_data_colheita     INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_validade     INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_tipo_produto      INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo   INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    cod_unidade          VARCHAR(16) NOT NULL UNIQUE,
    num_dadiva           VARCHAR(12),
    qtd_unidades         INT NOT NULL DEFAULT 1,
    volume_ml            SMALLINT NOT NULL,
    dadivas_origem       SMALLINT NOT NULL,
    dias_validade        SMALLINT NOT NULL,
    horas_desde_chegada  NUMERIC(6,1)
);

CREATE OR REPLACE VIEW stg.fact_reparticao (sk_data_producao, sk_hora_producao, sk_data_colheita, sk_data_validade, sk_tipo_produto, sk_grupo_sanguineo, cod_unidade, num_dadiva, qtd_unidades, volume_ml, dadivas_origem, dias_validade, horas_desde_chegada) AS
SELECT c.sk_data_producao::integer AS sk_data_producao,
       c.sk_hora_producao::integer AS sk_hora_producao,
       c.sk_data_colheita::integer AS sk_data_colheita,
       c.sk_data_validade::integer AS sk_data_validade,
       c.sk_tipo_produto::integer AS sk_tipo_produto,
       c.sk_grupo_sanguineo::integer AS sk_grupo_sanguineo,
       c.cod_unidade::character varying(16) AS cod_unidade,
       c.num_dadiva::character varying(12) AS num_dadiva,
       c.qtd_unidades::integer AS qtd_unidades,
       c.volume_ml::smallint AS volume_ml,
       c.dadivas_origem::smallint AS dadivas_origem,
       c.dias_validade::smallint AS dias_validade,
       c.horas_desde_chegada::numeric(6,1) AS horas_desde_chegada
FROM (
SELECT to_char(u.data_producao, 'YYYYMMDD')::int,
       extract(hour from u.data_producao)::int,
       to_char(u.data_colheita, 'YYYYMMDD')::int,
       to_char(u.data_validade, 'YYYYMMDD')::int,
       tp.sk_tipo_produto,
       g.sk_grupo_sanguineo,
       u.cod_unidade,
       u.num_dadiva,
       1,
       u.volume_ml,
       CASE WHEN u.num_dadiva IS NULL THEN 4 ELSE 1 END,
       u.data_validade - u.data_producao::date,
       round(extract(epoch from (u.data_producao - r.data_hora_rececao)) / 3600.0, 1)
FROM silver.sil_unidades u
JOIN gold.dim_tipo_produto tp   ON tp.cod_componente = u.cod_componente
JOIN gold.dim_grupo_sanguineo g ON g.grupo = u.grupo_sanguineo
LEFT JOIN silver.sil_rececoes r ON r.num_dadiva = u.num_dadiva
WHERE u._valido_ate IS NULL
) AS c (sk_data_producao, sk_hora_producao, sk_data_colheita, sk_data_validade, sk_tipo_produto, sk_grupo_sanguineo, cod_unidade, num_dadiva, qtd_unidades, volume_ml, dadivas_origem, dias_validade, horas_desde_chegada);

MERGE INTO gold.fact_reparticao t
USING stg.fact_reparticao s
    ON t.cod_unidade = s.cod_unidade
WHEN MATCHED AND (t.sk_data_producao IS DISTINCT FROM s.sk_data_producao
                OR t.sk_hora_producao IS DISTINCT FROM s.sk_hora_producao
                OR t.sk_data_colheita IS DISTINCT FROM s.sk_data_colheita
                OR t.sk_data_validade IS DISTINCT FROM s.sk_data_validade
                OR t.sk_tipo_produto IS DISTINCT FROM s.sk_tipo_produto
                OR t.sk_grupo_sanguineo IS DISTINCT FROM s.sk_grupo_sanguineo
                OR t.num_dadiva IS DISTINCT FROM s.num_dadiva
                OR t.qtd_unidades IS DISTINCT FROM s.qtd_unidades
                OR t.volume_ml IS DISTINCT FROM s.volume_ml
                OR t.dadivas_origem IS DISTINCT FROM s.dadivas_origem
                OR t.dias_validade IS DISTINCT FROM s.dias_validade
                OR t.horas_desde_chegada IS DISTINCT FROM s.horas_desde_chegada) THEN
    UPDATE SET sk_data_producao = s.sk_data_producao,
               sk_hora_producao = s.sk_hora_producao,
               sk_data_colheita = s.sk_data_colheita,
               sk_data_validade = s.sk_data_validade,
               sk_tipo_produto = s.sk_tipo_produto,
               sk_grupo_sanguineo = s.sk_grupo_sanguineo,
               num_dadiva = s.num_dadiva,
               qtd_unidades = s.qtd_unidades,
               volume_ml = s.volume_ml,
               dadivas_origem = s.dadivas_origem,
               dias_validade = s.dias_validade,
               horas_desde_chegada = s.horas_desde_chegada
WHEN NOT MATCHED THEN
    INSERT (sk_data_producao, sk_hora_producao, sk_data_colheita, sk_data_validade, sk_tipo_produto, sk_grupo_sanguineo, cod_unidade, num_dadiva, qtd_unidades, volume_ml, dadivas_origem, dias_validade, horas_desde_chegada)
    VALUES (s.sk_data_producao, s.sk_hora_producao, s.sk_data_colheita, s.sk_data_validade, s.sk_tipo_produto, s.sk_grupo_sanguineo, s.cod_unidade, s.num_dadiva, s.qtd_unidades, s.volume_ml, s.dadivas_origem, s.dias_validade, s.horas_desde_chegada)
WHEN NOT MATCHED BY SOURCE THEN
    DELETE;


-- Detalhe 5: embalagem e libertacao. Grao: uma unidade libertada.
-- PRESSUPOSTO: nao ha registo da embalagem. Usa-se a data de libertacao.
CREATE TABLE IF NOT EXISTS gold.fact_embalagem (
    sk_data_liberacao    INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_liberacao    INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_data_producao     INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_tipo_produto      INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo   INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_estado_unidade    INT NOT NULL REFERENCES gold.dim_estado_unidade (sk_estado_unidade),
    cod_unidade          VARCHAR(16) NOT NULL UNIQUE,
    qtd_embalagens       INT NOT NULL DEFAULT 1,
    horas_em_quarentena  NUMERIC(6,1) NOT NULL
);

CREATE OR REPLACE VIEW stg.fact_embalagem (sk_data_liberacao, sk_hora_liberacao, sk_data_producao, sk_tipo_produto, sk_grupo_sanguineo, sk_estado_unidade, cod_unidade, qtd_embalagens, horas_em_quarentena) AS
SELECT c.sk_data_liberacao::integer AS sk_data_liberacao,
       c.sk_hora_liberacao::integer AS sk_hora_liberacao,
       c.sk_data_producao::integer AS sk_data_producao,
       c.sk_tipo_produto::integer AS sk_tipo_produto,
       c.sk_grupo_sanguineo::integer AS sk_grupo_sanguineo,
       c.sk_estado_unidade::integer AS sk_estado_unidade,
       c.cod_unidade::character varying(16) AS cod_unidade,
       c.qtd_embalagens::integer AS qtd_embalagens,
       c.horas_em_quarentena::numeric(6,1) AS horas_em_quarentena
FROM (
SELECT to_char(u.data_liberacao, 'YYYYMMDD')::int,
       extract(hour from u.data_liberacao)::int,
       to_char(u.data_producao, 'YYYYMMDD')::int,
       tp.sk_tipo_produto,
       g.sk_grupo_sanguineo,
       eu.sk_estado_unidade,
       u.cod_unidade,
       1,
       greatest(round(extract(epoch from (u.data_liberacao - u.data_producao)) / 3600.0, 1), 0)
FROM silver.sil_unidades u
JOIN gold.dim_tipo_produto tp    ON tp.cod_componente = u.cod_componente
JOIN gold.dim_grupo_sanguineo g  ON g.grupo = u.grupo_sanguineo
JOIN gold.dim_estado_unidade eu  ON eu.estado = u.estado
                                AND eu.motivo_rejeicao = coalesce(u.motivo_rejeicao, 'Não aplicável')
WHERE u._valido_ate IS NULL
  AND u.data_liberacao IS NOT NULL
) AS c (sk_data_liberacao, sk_hora_liberacao, sk_data_producao, sk_tipo_produto, sk_grupo_sanguineo, sk_estado_unidade, cod_unidade, qtd_embalagens, horas_em_quarentena);

MERGE INTO gold.fact_embalagem t
USING stg.fact_embalagem s
    ON t.cod_unidade = s.cod_unidade
WHEN MATCHED AND (t.sk_data_liberacao IS DISTINCT FROM s.sk_data_liberacao
                OR t.sk_hora_liberacao IS DISTINCT FROM s.sk_hora_liberacao
                OR t.sk_data_producao IS DISTINCT FROM s.sk_data_producao
                OR t.sk_tipo_produto IS DISTINCT FROM s.sk_tipo_produto
                OR t.sk_grupo_sanguineo IS DISTINCT FROM s.sk_grupo_sanguineo
                OR t.sk_estado_unidade IS DISTINCT FROM s.sk_estado_unidade
                OR t.qtd_embalagens IS DISTINCT FROM s.qtd_embalagens
                OR t.horas_em_quarentena IS DISTINCT FROM s.horas_em_quarentena) THEN
    UPDATE SET sk_data_liberacao = s.sk_data_liberacao,
               sk_hora_liberacao = s.sk_hora_liberacao,
               sk_data_producao = s.sk_data_producao,
               sk_tipo_produto = s.sk_tipo_produto,
               sk_grupo_sanguineo = s.sk_grupo_sanguineo,
               sk_estado_unidade = s.sk_estado_unidade,
               qtd_embalagens = s.qtd_embalagens,
               horas_em_quarentena = s.horas_em_quarentena
WHEN NOT MATCHED THEN
    INSERT (sk_data_liberacao, sk_hora_liberacao, sk_data_producao, sk_tipo_produto, sk_grupo_sanguineo, sk_estado_unidade, cod_unidade, qtd_embalagens, horas_em_quarentena)
    VALUES (s.sk_data_liberacao, s.sk_hora_liberacao, s.sk_data_producao, s.sk_tipo_produto, s.sk_grupo_sanguineo, s.sk_estado_unidade, s.cod_unidade, s.qtd_embalagens, s.horas_em_quarentena)
WHEN NOT MATCHED BY SOURCE THEN
    DELETE;


-- Detalhe 6: registo em stock. Grao: uma unidade dada como entrada num centro.
CREATE TABLE IF NOT EXISTS gold.fact_registo_stock (
    sk_data_entrada       INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_entrada       INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_data_validade      INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_tipo_produto       INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo    INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_local              INT NOT NULL REFERENCES gold.dim_local (sk_local),
    cod_unidade           VARCHAR(16) NOT NULL UNIQUE,
    qtd_entradas          INT NOT NULL DEFAULT 1,
    dias_ate_expirar      SMALLINT NOT NULL,
    horas_desde_producao  NUMERIC(6,1) NOT NULL
);

CREATE OR REPLACE VIEW stg.fact_registo_stock (sk_data_entrada, sk_hora_entrada, sk_data_validade, sk_tipo_produto, sk_grupo_sanguineo, sk_local, cod_unidade, qtd_entradas, dias_ate_expirar, horas_desde_producao) AS
SELECT c.sk_data_entrada::integer AS sk_data_entrada,
       c.sk_hora_entrada::integer AS sk_hora_entrada,
       c.sk_data_validade::integer AS sk_data_validade,
       c.sk_tipo_produto::integer AS sk_tipo_produto,
       c.sk_grupo_sanguineo::integer AS sk_grupo_sanguineo,
       c.sk_local::integer AS sk_local,
       c.cod_unidade::character varying(16) AS cod_unidade,
       c.qtd_entradas::integer AS qtd_entradas,
       c.dias_ate_expirar::smallint AS dias_ate_expirar,
       c.horas_desde_producao::numeric(6,1) AS horas_desde_producao
FROM (
SELECT to_char(gu.data_entrada, 'YYYYMMDD')::int,
       extract(hour from gu.data_entrada)::int,
       to_char(gu.data_validade, 'YYYYMMDD')::int,
       tp.sk_tipo_produto,
       g.sk_grupo_sanguineo,
       l.sk_local,
       gu.cod_unidade,
       1,
       gu.data_validade - gu.data_entrada::date,
       coalesce(greatest(round(extract(epoch from (gu.data_entrada - su.data_producao)) / 3600.0, 1), 0), 0)
FROM silver.sgi_unidades gu
JOIN silver.sgi_centros c       ON c.id_centro = gu.id_centro
JOIN gold.dim_local l           ON l.nome = c.nome
JOIN gold.dim_tipo_produto tp   ON tp.cod_componente = gu.cod_componente
JOIN gold.dim_grupo_sanguineo g ON g.grupo = gu.grupo_sanguineo
LEFT JOIN silver.sil_unidades su ON su.cod_unidade = gu.cod_unidade AND su._valido_ate IS NULL
WHERE gu._valido_ate IS NULL
) AS c (sk_data_entrada, sk_hora_entrada, sk_data_validade, sk_tipo_produto, sk_grupo_sanguineo, sk_local, cod_unidade, qtd_entradas, dias_ate_expirar, horas_desde_producao);

MERGE INTO gold.fact_registo_stock t
USING stg.fact_registo_stock s
    ON t.cod_unidade = s.cod_unidade
WHEN MATCHED AND (t.sk_data_entrada IS DISTINCT FROM s.sk_data_entrada
                OR t.sk_hora_entrada IS DISTINCT FROM s.sk_hora_entrada
                OR t.sk_data_validade IS DISTINCT FROM s.sk_data_validade
                OR t.sk_tipo_produto IS DISTINCT FROM s.sk_tipo_produto
                OR t.sk_grupo_sanguineo IS DISTINCT FROM s.sk_grupo_sanguineo
                OR t.sk_local IS DISTINCT FROM s.sk_local
                OR t.qtd_entradas IS DISTINCT FROM s.qtd_entradas
                OR t.dias_ate_expirar IS DISTINCT FROM s.dias_ate_expirar
                OR t.horas_desde_producao IS DISTINCT FROM s.horas_desde_producao) THEN
    UPDATE SET sk_data_entrada = s.sk_data_entrada,
               sk_hora_entrada = s.sk_hora_entrada,
               sk_data_validade = s.sk_data_validade,
               sk_tipo_produto = s.sk_tipo_produto,
               sk_grupo_sanguineo = s.sk_grupo_sanguineo,
               sk_local = s.sk_local,
               qtd_entradas = s.qtd_entradas,
               dias_ate_expirar = s.dias_ate_expirar,
               horas_desde_producao = s.horas_desde_producao
WHEN NOT MATCHED THEN
    INSERT (sk_data_entrada, sk_hora_entrada, sk_data_validade, sk_tipo_produto, sk_grupo_sanguineo, sk_local, cod_unidade, qtd_entradas, dias_ate_expirar, horas_desde_producao)
    VALUES (s.sk_data_entrada, s.sk_hora_entrada, s.sk_data_validade, s.sk_tipo_produto, s.sk_grupo_sanguineo, s.sk_local, s.cod_unidade, s.qtd_entradas, s.dias_ate_expirar, s.horas_desde_producao)
WHEN NOT MATCHED BY SOURCE THEN
    DELETE;


-- Tabela principal da cadeia 2. Grao: uma unidade de componente.
-- Construida a partir dos seis factos de detalhe. Os tempos saem das
-- medidas que ja la estao, somadas: nao e preciso voltar a Silver.
-- A unica excecao e o estado final da unidade, que so a Silver tem para
-- as unidades que nunca chegaram a ser libertadas.
CREATE TABLE IF NOT EXISTS gold.fact_processamento_produto (
    sk_data_colheita          INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_envio             INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_chegada           INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_analise           INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_producao          INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_liberacao         INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_entrada_stock     INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_validade          INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_producao          INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_tipo_produto           INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo        INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_ponto_recolha          INT NOT NULL REFERENCES gold.dim_ponto_recolha (sk_ponto_recolha),
    sk_local                  INT NOT NULL REFERENCES gold.dim_local (sk_local),
    sk_conformidade           INT NOT NULL REFERENCES gold.dim_conformidade (sk_conformidade),
    sk_estado_unidade         INT NOT NULL REFERENCES gold.dim_estado_unidade (sk_estado_unidade),
    cod_unidade               VARCHAR(16) NOT NULL PRIMARY KEY,
    num_dadiva                VARCHAR(12),
    -- funil do produto: todas 0 ou 1, todas aditivas
    qtd_unidades              INT NOT NULL DEFAULT 1,
    chegou_conforme           INT NOT NULL CHECK (chegou_conforme  IN (0, 1)),
    analise_aprovada          INT NOT NULL CHECK (analise_aprovada IN (0, 1)),
    foi_liberada              INT NOT NULL CHECK (foi_liberada     IN (0, 1)),
    entrou_em_stock           INT NOT NULL CHECK (entrou_em_stock  IN (0, 1)),
    volume_ml                 SMALLINT NOT NULL,
    dadivas_origem            SMALLINT NOT NULL,
    dias_validade             SMALLINT NOT NULL,
    -- tempos entre marcos; vazios nas pools, que tem quatro origens
    horas_colheita_chegada    NUMERIC(6,1),
    horas_chegada_producao    NUMERIC(6,1),
    horas_producao_analise    NUMERIC(6,1),
    horas_analise_liberacao   NUMERIC(6,1),
    horas_liberacao_stock     NUMERIC(6,1),
    horas_colheita_stock      NUMERIC(8,1)
);

CREATE OR REPLACE VIEW stg.fact_processamento_produto (sk_data_colheita, sk_data_envio, sk_data_chegada, sk_data_analise, sk_data_producao, sk_data_liberacao, sk_data_entrada_stock, sk_data_validade, sk_hora_producao, sk_tipo_produto, sk_grupo_sanguineo, sk_ponto_recolha, sk_local, sk_conformidade, sk_estado_unidade, cod_unidade, num_dadiva, qtd_unidades, chegou_conforme, analise_aprovada, foi_liberada, entrou_em_stock, volume_ml, dadivas_origem, dias_validade, horas_colheita_chegada, horas_chegada_producao, horas_producao_analise, horas_analise_liberacao, horas_liberacao_stock, horas_colheita_stock) AS
SELECT c.sk_data_colheita::integer AS sk_data_colheita,
       c.sk_data_envio::integer AS sk_data_envio,
       c.sk_data_chegada::integer AS sk_data_chegada,
       c.sk_data_analise::integer AS sk_data_analise,
       c.sk_data_producao::integer AS sk_data_producao,
       c.sk_data_liberacao::integer AS sk_data_liberacao,
       c.sk_data_entrada_stock::integer AS sk_data_entrada_stock,
       c.sk_data_validade::integer AS sk_data_validade,
       c.sk_hora_producao::integer AS sk_hora_producao,
       c.sk_tipo_produto::integer AS sk_tipo_produto,
       c.sk_grupo_sanguineo::integer AS sk_grupo_sanguineo,
       c.sk_ponto_recolha::integer AS sk_ponto_recolha,
       c.sk_local::integer AS sk_local,
       c.sk_conformidade::integer AS sk_conformidade,
       c.sk_estado_unidade::integer AS sk_estado_unidade,
       c.cod_unidade::character varying(16) AS cod_unidade,
       c.num_dadiva::character varying(12) AS num_dadiva,
       c.qtd_unidades::integer AS qtd_unidades,
       c.chegou_conforme::integer AS chegou_conforme,
       c.analise_aprovada::integer AS analise_aprovada,
       c.foi_liberada::integer AS foi_liberada,
       c.entrou_em_stock::integer AS entrou_em_stock,
       c.volume_ml::smallint AS volume_ml,
       c.dadivas_origem::smallint AS dadivas_origem,
       c.dias_validade::smallint AS dias_validade,
       c.horas_colheita_chegada::numeric(6,1) AS horas_colheita_chegada,
       c.horas_chegada_producao::numeric(6,1) AS horas_chegada_producao,
       c.horas_producao_analise::numeric(6,1) AS horas_producao_analise,
       c.horas_analise_liberacao::numeric(6,1) AS horas_analise_liberacao,
       c.horas_liberacao_stock::numeric(6,1) AS horas_liberacao_stock,
       c.horas_colheita_stock::numeric(8,1) AS horas_colheita_stock
FROM (
SELECT rp.sk_data_colheita,
       coalesce(en.sk_data_envio, 0),
       coalesce(ch.sk_data_chegada, 0),
       coalesce(an.sk_data_analise, 0),
       rp.sk_data_producao,
       coalesce(em.sk_data_liberacao, 0),
       coalesce(rs.sk_data_entrada, 0),
       rp.sk_data_validade,
       rp.sk_hora_producao,
       rp.sk_tipo_produto,
       rp.sk_grupo_sanguineo,
       coalesce(ch.sk_ponto_recolha, 0),
       coalesce(rs.sk_local, 0),
       coalesce(ch.sk_conformidade, 0),
       eu.sk_estado_unidade,
       rp.cod_unidade,
       rp.num_dadiva,
       1,
       coalesce(ch.conforme, 0),
       -- as pools nao tem analise propria: formam-se so com dadivas aprovadas
       CASE WHEN coalesce(an.reprovou, 0) = 0 THEN 1 ELSE 0 END,
       CASE WHEN em.cod_unidade IS NOT NULL THEN 1 ELSE 0 END,
       CASE WHEN rs.cod_unidade IS NOT NULL THEN 1 ELSE 0 END,
       rp.volume_ml,
       rp.dadivas_origem,
       rp.dias_validade,
       en.horas_desde_colheita + ch.horas_transporte,
       -- as etapas pela ordem real: o saco chega, e repartido em componentes,
       -- so depois sai o resultado da analise, e ai e liberado para stock
       rp.horas_desde_chegada,
       an.horas_desde_chegada - rp.horas_desde_chegada,
       rp.horas_desde_chegada + em.horas_em_quarentena - an.horas_desde_chegada,
       rs.horas_desde_producao - em.horas_em_quarentena,
       en.horas_desde_colheita + ch.horas_transporte + rp.horas_desde_chegada + rs.horas_desde_producao
FROM gold.fact_reparticao rp
LEFT JOIN gold.fact_envio          en ON en.num_dadiva  = rp.num_dadiva
LEFT JOIN gold.fact_chegada        ch ON ch.num_dadiva  = rp.num_dadiva
LEFT JOIN gold.fact_embalagem      em ON em.cod_unidade = rp.cod_unidade
LEFT JOIN gold.fact_registo_stock  rs ON rs.cod_unidade = rp.cod_unidade
LEFT JOIN (
    SELECT num_dadiva,
           max(sk_data_resultado)   AS sk_data_analise,
           max(horas_desde_chegada) AS horas_desde_chegada,
           max(reprovou)            AS reprovou
    FROM gold.fact_analise
    GROUP BY num_dadiva
) AS an ON an.num_dadiva = rp.num_dadiva
JOIN silver.sil_unidades u      ON u.cod_unidade = rp.cod_unidade AND u._valido_ate IS NULL
JOIN gold.dim_estado_unidade eu ON eu.estado = u.estado
                               AND eu.motivo_rejeicao = coalesce(u.motivo_rejeicao, 'Não aplicável')
) AS c (sk_data_colheita, sk_data_envio, sk_data_chegada, sk_data_analise, sk_data_producao, sk_data_liberacao, sk_data_entrada_stock, sk_data_validade, sk_hora_producao, sk_tipo_produto, sk_grupo_sanguineo, sk_ponto_recolha, sk_local, sk_conformidade, sk_estado_unidade, cod_unidade, num_dadiva, qtd_unidades, chegou_conforme, analise_aprovada, foi_liberada, entrou_em_stock, volume_ml, dadivas_origem, dias_validade, horas_colheita_chegada, horas_chegada_producao, horas_producao_analise, horas_analise_liberacao, horas_liberacao_stock, horas_colheita_stock);

MERGE INTO gold.fact_processamento_produto t
USING stg.fact_processamento_produto s
    ON t.cod_unidade = s.cod_unidade
WHEN MATCHED AND (t.sk_data_colheita IS DISTINCT FROM s.sk_data_colheita
                OR t.sk_data_envio IS DISTINCT FROM s.sk_data_envio
                OR t.sk_data_chegada IS DISTINCT FROM s.sk_data_chegada
                OR t.sk_data_analise IS DISTINCT FROM s.sk_data_analise
                OR t.sk_data_producao IS DISTINCT FROM s.sk_data_producao
                OR t.sk_data_liberacao IS DISTINCT FROM s.sk_data_liberacao
                OR t.sk_data_entrada_stock IS DISTINCT FROM s.sk_data_entrada_stock
                OR t.sk_data_validade IS DISTINCT FROM s.sk_data_validade
                OR t.sk_hora_producao IS DISTINCT FROM s.sk_hora_producao
                OR t.sk_tipo_produto IS DISTINCT FROM s.sk_tipo_produto
                OR t.sk_grupo_sanguineo IS DISTINCT FROM s.sk_grupo_sanguineo
                OR t.sk_ponto_recolha IS DISTINCT FROM s.sk_ponto_recolha
                OR t.sk_local IS DISTINCT FROM s.sk_local
                OR t.sk_conformidade IS DISTINCT FROM s.sk_conformidade
                OR t.sk_estado_unidade IS DISTINCT FROM s.sk_estado_unidade
                OR t.num_dadiva IS DISTINCT FROM s.num_dadiva
                OR t.qtd_unidades IS DISTINCT FROM s.qtd_unidades
                OR t.chegou_conforme IS DISTINCT FROM s.chegou_conforme
                OR t.analise_aprovada IS DISTINCT FROM s.analise_aprovada
                OR t.foi_liberada IS DISTINCT FROM s.foi_liberada
                OR t.entrou_em_stock IS DISTINCT FROM s.entrou_em_stock
                OR t.volume_ml IS DISTINCT FROM s.volume_ml
                OR t.dadivas_origem IS DISTINCT FROM s.dadivas_origem
                OR t.dias_validade IS DISTINCT FROM s.dias_validade
                OR t.horas_colheita_chegada IS DISTINCT FROM s.horas_colheita_chegada
                OR t.horas_chegada_producao IS DISTINCT FROM s.horas_chegada_producao
                OR t.horas_producao_analise IS DISTINCT FROM s.horas_producao_analise
                OR t.horas_analise_liberacao IS DISTINCT FROM s.horas_analise_liberacao
                OR t.horas_liberacao_stock IS DISTINCT FROM s.horas_liberacao_stock
                OR t.horas_colheita_stock IS DISTINCT FROM s.horas_colheita_stock) THEN
    UPDATE SET sk_data_colheita = s.sk_data_colheita,
               sk_data_envio = s.sk_data_envio,
               sk_data_chegada = s.sk_data_chegada,
               sk_data_analise = s.sk_data_analise,
               sk_data_producao = s.sk_data_producao,
               sk_data_liberacao = s.sk_data_liberacao,
               sk_data_entrada_stock = s.sk_data_entrada_stock,
               sk_data_validade = s.sk_data_validade,
               sk_hora_producao = s.sk_hora_producao,
               sk_tipo_produto = s.sk_tipo_produto,
               sk_grupo_sanguineo = s.sk_grupo_sanguineo,
               sk_ponto_recolha = s.sk_ponto_recolha,
               sk_local = s.sk_local,
               sk_conformidade = s.sk_conformidade,
               sk_estado_unidade = s.sk_estado_unidade,
               num_dadiva = s.num_dadiva,
               qtd_unidades = s.qtd_unidades,
               chegou_conforme = s.chegou_conforme,
               analise_aprovada = s.analise_aprovada,
               foi_liberada = s.foi_liberada,
               entrou_em_stock = s.entrou_em_stock,
               volume_ml = s.volume_ml,
               dadivas_origem = s.dadivas_origem,
               dias_validade = s.dias_validade,
               horas_colheita_chegada = s.horas_colheita_chegada,
               horas_chegada_producao = s.horas_chegada_producao,
               horas_producao_analise = s.horas_producao_analise,
               horas_analise_liberacao = s.horas_analise_liberacao,
               horas_liberacao_stock = s.horas_liberacao_stock,
               horas_colheita_stock = s.horas_colheita_stock
WHEN NOT MATCHED THEN
    INSERT (sk_data_colheita, sk_data_envio, sk_data_chegada, sk_data_analise, sk_data_producao, sk_data_liberacao, sk_data_entrada_stock, sk_data_validade, sk_hora_producao, sk_tipo_produto, sk_grupo_sanguineo, sk_ponto_recolha, sk_local, sk_conformidade, sk_estado_unidade, cod_unidade, num_dadiva, qtd_unidades, chegou_conforme, analise_aprovada, foi_liberada, entrou_em_stock, volume_ml, dadivas_origem, dias_validade, horas_colheita_chegada, horas_chegada_producao, horas_producao_analise, horas_analise_liberacao, horas_liberacao_stock, horas_colheita_stock)
    VALUES (s.sk_data_colheita, s.sk_data_envio, s.sk_data_chegada, s.sk_data_analise, s.sk_data_producao, s.sk_data_liberacao, s.sk_data_entrada_stock, s.sk_data_validade, s.sk_hora_producao, s.sk_tipo_produto, s.sk_grupo_sanguineo, s.sk_ponto_recolha, s.sk_local, s.sk_conformidade, s.sk_estado_unidade, s.cod_unidade, s.num_dadiva, s.qtd_unidades, s.chegou_conforme, s.analise_aprovada, s.foi_liberada, s.entrou_em_stock, s.volume_ml, s.dadivas_origem, s.dias_validade, s.horas_colheita_chegada, s.horas_chegada_producao, s.horas_producao_analise, s.horas_analise_liberacao, s.horas_liberacao_stock, s.horas_colheita_stock)
WHEN NOT MATCHED BY SOURCE THEN
    DELETE;


-- ============================================================
-- 4. Cadeia 3: o pedido
-- ============================================================
-- Do pedido do hospital ate a entrega. Inclui os dois snapshots diarios,
-- o de stock (mais abaixo) e o dos pedidos em aberto.

-- Urgencia do pedido. Fixa: a chave e o proprio nivel.
CREATE TABLE IF NOT EXISTS gold.dim_urgencia (
    sk_urgencia  INT PRIMARY KEY,
    nivel        SMALLINT NOT NULL,
    descricao    VARCHAR(12) NOT NULL,
    prioritario  BOOLEAN NOT NULL
);

INSERT INTO gold.dim_urgencia VALUES
    (1, 1, 'rotina',    FALSE),
    (2, 2, 'urgente',   TRUE),
    (3, 3, 'emergente', TRUE)
ON CONFLICT DO NOTHING;


-- Estado da linha de pedido. Fixa.
CREATE TABLE IF NOT EXISTS gold.dim_estado_linha (
    sk_estado_linha  INT PRIMARY KEY,
    estado           VARCHAR(14) NOT NULL UNIQUE,
    fechada          BOOLEAN NOT NULL,
    satisfeita       BOOLEAN NOT NULL
);

INSERT INTO gold.dim_estado_linha VALUES
    (1, 'PENDENTE',       FALSE, FALSE),
    (2, 'SATISFEITA',     TRUE,  TRUE),
    (3, 'PARCIAL',        FALSE, FALSE),
    (4, 'NAO_SATISFEITA', TRUE,  FALSE),
    (5, 'CANCELADA',      TRUE,  FALSE)
ON CONFLICT DO NOTHING;


-- Tipo de movimento de stock (junk).
CREATE TABLE IF NOT EXISTS gold.dim_tipo_movimento (
    sk_tipo_movimento  INT PRIMARY KEY,
    tipo_movimento     VARCHAR(15) NOT NULL,
    sentido            VARCHAR(7) NOT NULL,
    motivo             VARCHAR(60) NOT NULL,
    desperdicio        BOOLEAN NOT NULL
);

CREATE OR REPLACE VIEW stg.dim_tipo_movimento (sk_tipo_movimento, tipo_movimento, sentido, motivo, desperdicio) AS
SELECT c.sk_tipo_movimento::integer AS sk_tipo_movimento,
       c.tipo_movimento::character varying(15) AS tipo_movimento,
       c.sentido::character varying(7) AS sentido,
       c.motivo::character varying(60) AS motivo,
       c.desperdicio::boolean AS desperdicio
FROM (
SELECT row_number() OVER (ORDER BY tipo, motivo),
       tipo,
       CASE WHEN tipo = 'ENTRADA' THEN 'entrada' ELSE 'saida' END,
       motivo,
       tipo IN ('EXPIRACAO', 'DESCARTE')
FROM (
    SELECT DISTINCT tipo_movimento AS tipo, coalesce(motivo, 'Não aplicável') AS motivo
    FROM silver.sgi_movimentos
) AS combinacoes
) AS c (sk_tipo_movimento, tipo_movimento, sentido, motivo, desperdicio);

MERGE INTO gold.dim_tipo_movimento t
USING stg.dim_tipo_movimento s
    ON t.sk_tipo_movimento = s.sk_tipo_movimento
WHEN MATCHED AND (t.tipo_movimento IS DISTINCT FROM s.tipo_movimento
                OR t.sentido IS DISTINCT FROM s.sentido
                OR t.motivo IS DISTINCT FROM s.motivo
                OR t.desperdicio IS DISTINCT FROM s.desperdicio) THEN
    UPDATE SET tipo_movimento = s.tipo_movimento,
               sentido = s.sentido,
               motivo = s.motivo,
               desperdicio = s.desperdicio
WHEN NOT MATCHED THEN
    INSERT (sk_tipo_movimento, tipo_movimento, sentido, motivo, desperdicio)
    VALUES (s.sk_tipo_movimento, s.tipo_movimento, s.sentido, s.motivo, s.desperdicio)
WHEN NOT MATCHED BY SOURCE AND t.sk_tipo_movimento > 0 THEN
    DELETE;


-- Detalhe 1: pedido do hospital. Grao: uma linha de pedido.
CREATE TABLE IF NOT EXISTS gold.fact_pedido_hospital (
    sk_data_pedido      INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_pedido      INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_local            INT NOT NULL REFERENCES gold.dim_local (sk_local),
    sk_tipo_produto     INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_urgencia         INT NOT NULL REFERENCES gold.dim_urgencia (sk_urgencia),
    num_pedido          INT NOT NULL,
    num_linha           SMALLINT NOT NULL,
    id_linha            INT NOT NULL UNIQUE,
    qtd_linhas_pedido   INT NOT NULL DEFAULT 1,
    qtd_pedida          SMALLINT NOT NULL
);

CREATE OR REPLACE VIEW stg.fact_pedido_hospital (sk_data_pedido, sk_hora_pedido, sk_local, sk_tipo_produto, sk_grupo_sanguineo, sk_urgencia, num_pedido, num_linha, id_linha, qtd_linhas_pedido, qtd_pedida) AS
SELECT c.sk_data_pedido::integer AS sk_data_pedido,
       c.sk_hora_pedido::integer AS sk_hora_pedido,
       c.sk_local::integer AS sk_local,
       c.sk_tipo_produto::integer AS sk_tipo_produto,
       c.sk_grupo_sanguineo::integer AS sk_grupo_sanguineo,
       c.sk_urgencia::integer AS sk_urgencia,
       c.num_pedido::integer AS num_pedido,
       c.num_linha::smallint AS num_linha,
       c.id_linha::integer AS id_linha,
       c.qtd_linhas_pedido::integer AS qtd_linhas_pedido,
       c.qtd_pedida::smallint AS qtd_pedida
FROM (
SELECT to_char(p.data_hora_pedido, 'YYYYMMDD')::int,
       extract(hour from p.data_hora_pedido)::int,
       dl.sk_local,
       tp.sk_tipo_produto,
       g.sk_grupo_sanguineo,
       p.urgencia,
       lp.num_pedido,
       lp.num_linha,
       lp.id_linha,
       1,
       lp.quantidade
FROM silver.sgph_linhas_pedido lp
JOIN silver.sgph_pedidos p      ON p.num_pedido = lp.num_pedido AND p._valido_ate IS NULL
JOIN silver.sgph_hospitais h    ON h.cod_hospital = p.cod_hospital
JOIN gold.dim_local dl          ON dl.nome = h.nome
JOIN gold.dim_tipo_produto tp   ON tp.cod_componente = lp.cod_componente
JOIN gold.dim_grupo_sanguineo g ON g.grupo = lp.grupo_sanguineo
WHERE lp._valido_ate IS NULL
) AS c (sk_data_pedido, sk_hora_pedido, sk_local, sk_tipo_produto, sk_grupo_sanguineo, sk_urgencia, num_pedido, num_linha, id_linha, qtd_linhas_pedido, qtd_pedida);

MERGE INTO gold.fact_pedido_hospital t
USING stg.fact_pedido_hospital s
    ON t.id_linha = s.id_linha
WHEN MATCHED AND (t.sk_data_pedido IS DISTINCT FROM s.sk_data_pedido
                OR t.sk_hora_pedido IS DISTINCT FROM s.sk_hora_pedido
                OR t.sk_local IS DISTINCT FROM s.sk_local
                OR t.sk_tipo_produto IS DISTINCT FROM s.sk_tipo_produto
                OR t.sk_grupo_sanguineo IS DISTINCT FROM s.sk_grupo_sanguineo
                OR t.sk_urgencia IS DISTINCT FROM s.sk_urgencia
                OR t.num_pedido IS DISTINCT FROM s.num_pedido
                OR t.num_linha IS DISTINCT FROM s.num_linha
                OR t.qtd_linhas_pedido IS DISTINCT FROM s.qtd_linhas_pedido
                OR t.qtd_pedida IS DISTINCT FROM s.qtd_pedida) THEN
    UPDATE SET sk_data_pedido = s.sk_data_pedido,
               sk_hora_pedido = s.sk_hora_pedido,
               sk_local = s.sk_local,
               sk_tipo_produto = s.sk_tipo_produto,
               sk_grupo_sanguineo = s.sk_grupo_sanguineo,
               sk_urgencia = s.sk_urgencia,
               num_pedido = s.num_pedido,
               num_linha = s.num_linha,
               qtd_linhas_pedido = s.qtd_linhas_pedido,
               qtd_pedida = s.qtd_pedida
WHEN NOT MATCHED THEN
    INSERT (sk_data_pedido, sk_hora_pedido, sk_local, sk_tipo_produto, sk_grupo_sanguineo, sk_urgencia, num_pedido, num_linha, id_linha, qtd_linhas_pedido, qtd_pedida)
    VALUES (s.sk_data_pedido, s.sk_hora_pedido, s.sk_local, s.sk_tipo_produto, s.sk_grupo_sanguineo, s.sk_urgencia, s.num_pedido, s.num_linha, s.id_linha, s.qtd_linhas_pedido, s.qtd_pedida)
WHEN NOT MATCHED BY SOURCE THEN
    DELETE;


-- Detalhe 2: snapshot diario dos pedidos em aberto.
-- Grao: um dia, uma linha de pedido. Uma linha aparece todos os dias desde
-- o pedido ate ao dia em que foi servida. qtd_por_satisfazer e semi-aditiva:
-- soma-se por hospital ou por produto, nunca ao longo do tempo.
-- PRESSUPOSTO: as linhas canceladas e nao satisfeitas nao tem data de fecho
-- em fonte nenhuma; fecham no proprio dia do pedido.
CREATE TABLE IF NOT EXISTS gold.fact_snapshot_pedidos (
    sk_data             INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_pedido      INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_local            INT NOT NULL REFERENCES gold.dim_local (sk_local),
    sk_tipo_produto     INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_urgencia         INT NOT NULL REFERENCES gold.dim_urgencia (sk_urgencia),
    sk_estado_linha     INT NOT NULL REFERENCES gold.dim_estado_linha (sk_estado_linha),
    num_pedido          INT NOT NULL,
    id_linha            INT NOT NULL,
    qtd_pedida          SMALLINT NOT NULL,
    qtd_ja_entregue     SMALLINT NOT NULL,
    qtd_por_satisfazer  SMALLINT NOT NULL,
    dias_em_espera      SMALLINT NOT NULL,
    PRIMARY KEY (sk_data, id_linha)
);

CREATE OR REPLACE VIEW stg.fact_snapshot_pedidos (sk_data, sk_data_pedido, sk_local, sk_tipo_produto, sk_grupo_sanguineo, sk_urgencia, sk_estado_linha, num_pedido, id_linha, qtd_pedida, qtd_ja_entregue, qtd_por_satisfazer, dias_em_espera) AS
SELECT c.sk_data::integer AS sk_data,
       c.sk_data_pedido::integer AS sk_data_pedido,
       c.sk_local::integer AS sk_local,
       c.sk_tipo_produto::integer AS sk_tipo_produto,
       c.sk_grupo_sanguineo::integer AS sk_grupo_sanguineo,
       c.sk_urgencia::integer AS sk_urgencia,
       c.sk_estado_linha::integer AS sk_estado_linha,
       c.num_pedido::integer AS num_pedido,
       c.id_linha::integer AS id_linha,
       c.qtd_pedida::smallint AS qtd_pedida,
       c.qtd_ja_entregue::smallint AS qtd_ja_entregue,
       c.qtd_por_satisfazer::smallint AS qtd_por_satisfazer,
       c.dias_em_espera::smallint AS dias_em_espera
FROM (
WITH linhas AS (
    SELECT ph.id_linha, ph.num_pedido, ph.sk_data_pedido, ph.sk_local,
           ph.sk_tipo_produto, ph.sk_grupo_sanguineo, ph.sk_urgencia,
           ph.qtd_pedida, d.data AS dia_pedido
    FROM gold.fact_pedido_hospital ph
    JOIN gold.dim_data d ON d.sk_data = ph.sk_data_pedido
),
entregas AS (
    SELECT eu.id_linha_pedido AS id_linha,
           e.data_hora_expedicao::date AS dia,
           count(*) AS unidades
    FROM silver.sgi_expedicao_unidades eu
    JOIN silver.sgi_expedicoes e ON e.id_expedicao = eu.id_expedicao
    GROUP BY 1, 2
),
fecho AS (
    SELECT id_linha, max(dia) AS dia_fecho FROM entregas GROUP BY 1
),
dias AS (
    SELECT l.id_linha,
           generate_series(l.dia_pedido, coalesce(f.dia_fecho, l.dia_pedido), interval '1 day')::date AS dia
    FROM linhas l
    LEFT JOIN fecho f ON f.id_linha = l.id_linha
),
acumulado AS (
    SELECT d.id_linha, d.dia,
           coalesce(sum(e.unidades) FILTER (WHERE e.dia <= d.dia), 0) AS entregue
    FROM dias d
    LEFT JOIN entregas e ON e.id_linha = d.id_linha
    GROUP BY 1, 2
)
SELECT to_char(ac.dia, 'YYYYMMDD')::int,
       l.sk_data_pedido,
       l.sk_local,
       l.sk_tipo_produto,
       l.sk_grupo_sanguineo,
       l.sk_urgencia,
       CASE WHEN ac.entregue = 0            THEN 1    -- PENDENTE
            WHEN ac.entregue < l.qtd_pedida THEN 3    -- PARCIAL
            ELSE 2 END,                               -- SATISFEITA
       l.num_pedido,
       l.id_linha,
       l.qtd_pedida,
       ac.entregue,
       greatest(l.qtd_pedida - ac.entregue, 0),
       ac.dia - l.dia_pedido
FROM acumulado ac
JOIN linhas l ON l.id_linha = ac.id_linha
) AS c (sk_data, sk_data_pedido, sk_local, sk_tipo_produto, sk_grupo_sanguineo, sk_urgencia, sk_estado_linha, num_pedido, id_linha, qtd_pedida, qtd_ja_entregue, qtd_por_satisfazer, dias_em_espera);

MERGE INTO gold.fact_snapshot_pedidos t
USING stg.fact_snapshot_pedidos s
    ON t.sk_data = s.sk_data
   AND t.id_linha = s.id_linha
WHEN MATCHED AND (t.sk_data_pedido IS DISTINCT FROM s.sk_data_pedido
                OR t.sk_local IS DISTINCT FROM s.sk_local
                OR t.sk_tipo_produto IS DISTINCT FROM s.sk_tipo_produto
                OR t.sk_grupo_sanguineo IS DISTINCT FROM s.sk_grupo_sanguineo
                OR t.sk_urgencia IS DISTINCT FROM s.sk_urgencia
                OR t.sk_estado_linha IS DISTINCT FROM s.sk_estado_linha
                OR t.num_pedido IS DISTINCT FROM s.num_pedido
                OR t.qtd_pedida IS DISTINCT FROM s.qtd_pedida
                OR t.qtd_ja_entregue IS DISTINCT FROM s.qtd_ja_entregue
                OR t.qtd_por_satisfazer IS DISTINCT FROM s.qtd_por_satisfazer
                OR t.dias_em_espera IS DISTINCT FROM s.dias_em_espera) THEN
    UPDATE SET sk_data_pedido = s.sk_data_pedido,
               sk_local = s.sk_local,
               sk_tipo_produto = s.sk_tipo_produto,
               sk_grupo_sanguineo = s.sk_grupo_sanguineo,
               sk_urgencia = s.sk_urgencia,
               sk_estado_linha = s.sk_estado_linha,
               num_pedido = s.num_pedido,
               qtd_pedida = s.qtd_pedida,
               qtd_ja_entregue = s.qtd_ja_entregue,
               qtd_por_satisfazer = s.qtd_por_satisfazer,
               dias_em_espera = s.dias_em_espera
WHEN NOT MATCHED THEN
    INSERT (sk_data, sk_data_pedido, sk_local, sk_tipo_produto, sk_grupo_sanguineo, sk_urgencia, sk_estado_linha, num_pedido, id_linha, qtd_pedida, qtd_ja_entregue, qtd_por_satisfazer, dias_em_espera)
    VALUES (s.sk_data, s.sk_data_pedido, s.sk_local, s.sk_tipo_produto, s.sk_grupo_sanguineo, s.sk_urgencia, s.sk_estado_linha, s.num_pedido, s.id_linha, s.qtd_pedida, s.qtd_ja_entregue, s.qtd_por_satisfazer, s.dias_em_espera)
WHEN NOT MATCHED BY SOURCE THEN
    DELETE;


-- Detalhe 3: expedicao. Grao: uma unidade que sai de um centro.
CREATE TABLE IF NOT EXISTS gold.fact_distribuicao_envio (
    sk_data_expedicao   INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_expedicao   INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_data_validade    INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_local_origem     INT NOT NULL REFERENCES gold.dim_local (sk_local),
    sk_local_destino    INT NOT NULL REFERENCES gold.dim_local (sk_local),
    sk_tipo_produto     INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    cod_unidade         VARCHAR(16) NOT NULL UNIQUE,
    num_expedicao       INT NOT NULL,
    num_pedido          INT NOT NULL,
    id_linha            INT NOT NULL,
    qtd_unidades        INT NOT NULL DEFAULT 1,
    dias_ate_expirar    SMALLINT NOT NULL,
    horas_desde_pedido  NUMERIC(8,1) NOT NULL
);

CREATE OR REPLACE VIEW stg.fact_distribuicao_envio (sk_data_expedicao, sk_hora_expedicao, sk_data_validade, sk_local_origem, sk_local_destino, sk_tipo_produto, sk_grupo_sanguineo, cod_unidade, num_expedicao, num_pedido, id_linha, qtd_unidades, dias_ate_expirar, horas_desde_pedido) AS
SELECT c.sk_data_expedicao::integer AS sk_data_expedicao,
       c.sk_hora_expedicao::integer AS sk_hora_expedicao,
       c.sk_data_validade::integer AS sk_data_validade,
       c.sk_local_origem::integer AS sk_local_origem,
       c.sk_local_destino::integer AS sk_local_destino,
       c.sk_tipo_produto::integer AS sk_tipo_produto,
       c.sk_grupo_sanguineo::integer AS sk_grupo_sanguineo,
       c.cod_unidade::character varying(16) AS cod_unidade,
       c.num_expedicao::integer AS num_expedicao,
       c.num_pedido::integer AS num_pedido,
       c.id_linha::integer AS id_linha,
       c.qtd_unidades::integer AS qtd_unidades,
       c.dias_ate_expirar::smallint AS dias_ate_expirar,
       c.horas_desde_pedido::numeric(8,1) AS horas_desde_pedido
FROM (
SELECT to_char(e.data_hora_expedicao, 'YYYYMMDD')::int,
       extract(hour from e.data_hora_expedicao)::int,
       to_char(gu.data_validade, 'YYYYMMDD')::int,
       lo.sk_local,
       ld.sk_local,
       tp.sk_tipo_produto,
       g.sk_grupo_sanguineo,
       eu.cod_unidade,
       e.id_expedicao,
       e.num_pedido,
       eu.id_linha_pedido,
       1,
       gu.data_validade - e.data_hora_expedicao::date,
       greatest(round(extract(epoch from (e.data_hora_expedicao - p.data_hora_pedido)) / 3600.0, 1), 0)
FROM silver.sgi_expedicao_unidades eu
JOIN silver.sgi_expedicoes e    ON e.id_expedicao = eu.id_expedicao
JOIN silver.sgi_unidades gu     ON gu.cod_unidade = eu.cod_unidade AND gu._valido_ate IS NULL
JOIN silver.sgi_centros c       ON c.id_centro = e.id_centro
JOIN gold.dim_local lo          ON lo.nome = c.nome
JOIN silver.sgph_hospitais h    ON h.cod_hospital = e.cod_hospital
JOIN gold.dim_local ld          ON ld.nome = h.nome
JOIN silver.sgph_pedidos p      ON p.num_pedido = e.num_pedido AND p._valido_ate IS NULL
JOIN gold.dim_tipo_produto tp   ON tp.cod_componente = gu.cod_componente
JOIN gold.dim_grupo_sanguineo g ON g.grupo = gu.grupo_sanguineo
) AS c (sk_data_expedicao, sk_hora_expedicao, sk_data_validade, sk_local_origem, sk_local_destino, sk_tipo_produto, sk_grupo_sanguineo, cod_unidade, num_expedicao, num_pedido, id_linha, qtd_unidades, dias_ate_expirar, horas_desde_pedido);

MERGE INTO gold.fact_distribuicao_envio t
USING stg.fact_distribuicao_envio s
    ON t.cod_unidade = s.cod_unidade
   AND t.num_expedicao = s.num_expedicao
WHEN MATCHED AND (t.sk_data_expedicao IS DISTINCT FROM s.sk_data_expedicao
                OR t.sk_hora_expedicao IS DISTINCT FROM s.sk_hora_expedicao
                OR t.sk_data_validade IS DISTINCT FROM s.sk_data_validade
                OR t.sk_local_origem IS DISTINCT FROM s.sk_local_origem
                OR t.sk_local_destino IS DISTINCT FROM s.sk_local_destino
                OR t.sk_tipo_produto IS DISTINCT FROM s.sk_tipo_produto
                OR t.sk_grupo_sanguineo IS DISTINCT FROM s.sk_grupo_sanguineo
                OR t.num_pedido IS DISTINCT FROM s.num_pedido
                OR t.id_linha IS DISTINCT FROM s.id_linha
                OR t.qtd_unidades IS DISTINCT FROM s.qtd_unidades
                OR t.dias_ate_expirar IS DISTINCT FROM s.dias_ate_expirar
                OR t.horas_desde_pedido IS DISTINCT FROM s.horas_desde_pedido) THEN
    UPDATE SET sk_data_expedicao = s.sk_data_expedicao,
               sk_hora_expedicao = s.sk_hora_expedicao,
               sk_data_validade = s.sk_data_validade,
               sk_local_origem = s.sk_local_origem,
               sk_local_destino = s.sk_local_destino,
               sk_tipo_produto = s.sk_tipo_produto,
               sk_grupo_sanguineo = s.sk_grupo_sanguineo,
               num_pedido = s.num_pedido,
               id_linha = s.id_linha,
               qtd_unidades = s.qtd_unidades,
               dias_ate_expirar = s.dias_ate_expirar,
               horas_desde_pedido = s.horas_desde_pedido
WHEN NOT MATCHED THEN
    INSERT (sk_data_expedicao, sk_hora_expedicao, sk_data_validade, sk_local_origem, sk_local_destino, sk_tipo_produto, sk_grupo_sanguineo, cod_unidade, num_expedicao, num_pedido, id_linha, qtd_unidades, dias_ate_expirar, horas_desde_pedido)
    VALUES (s.sk_data_expedicao, s.sk_hora_expedicao, s.sk_data_validade, s.sk_local_origem, s.sk_local_destino, s.sk_tipo_produto, s.sk_grupo_sanguineo, s.cod_unidade, s.num_expedicao, s.num_pedido, s.id_linha, s.qtd_unidades, s.dias_ate_expirar, s.horas_desde_pedido)
WHEN NOT MATCHED BY SOURCE THEN
    DELETE;


-- Detalhe 4: atualizacao do stock. Grao: um movimento de uma unidade.
CREATE TABLE IF NOT EXISTS gold.fact_atualizacao_stock (
    sk_data_movimento   INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_movimento   INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_local            INT NOT NULL REFERENCES gold.dim_local (sk_local),
    sk_tipo_produto     INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_tipo_movimento   INT NOT NULL REFERENCES gold.dim_tipo_movimento (sk_tipo_movimento),
    num_movimento       BIGINT NOT NULL UNIQUE,
    cod_unidade         VARCHAR(16) NOT NULL,
    num_expedicao       INT,
    qtd_movimentos      INT NOT NULL DEFAULT 1,
    delta_unidades      SMALLINT NOT NULL CHECK (delta_unidades IN (-1, 1)),
    desperdicio         INT NOT NULL CHECK (desperdicio IN (0, 1))
);

CREATE OR REPLACE VIEW stg.fact_atualizacao_stock (sk_data_movimento, sk_hora_movimento, sk_local, sk_tipo_produto, sk_grupo_sanguineo, sk_tipo_movimento, num_movimento, cod_unidade, num_expedicao, qtd_movimentos, delta_unidades, desperdicio) AS
SELECT c.sk_data_movimento::integer AS sk_data_movimento,
       c.sk_hora_movimento::integer AS sk_hora_movimento,
       c.sk_local::integer AS sk_local,
       c.sk_tipo_produto::integer AS sk_tipo_produto,
       c.sk_grupo_sanguineo::integer AS sk_grupo_sanguineo,
       c.sk_tipo_movimento::integer AS sk_tipo_movimento,
       c.num_movimento::bigint AS num_movimento,
       c.cod_unidade::character varying(16) AS cod_unidade,
       c.num_expedicao::integer AS num_expedicao,
       c.qtd_movimentos::integer AS qtd_movimentos,
       c.delta_unidades::smallint AS delta_unidades,
       c.desperdicio::integer AS desperdicio
FROM (
SELECT to_char(m.data_hora, 'YYYYMMDD')::int,
       extract(hour from m.data_hora)::int,
       l.sk_local,
       tp.sk_tipo_produto,
       g.sk_grupo_sanguineo,
       tm.sk_tipo_movimento,
       m.id_movimento,
       m.cod_unidade,
       m.id_expedicao,
       1,
       CASE WHEN m.tipo_movimento = 'ENTRADA' THEN 1 ELSE -1 END,
       CASE WHEN m.tipo_movimento IN ('EXPIRACAO', 'DESCARTE') THEN 1 ELSE 0 END
FROM silver.sgi_movimentos m
JOIN silver.sgi_unidades gu     ON gu.cod_unidade = m.cod_unidade AND gu._valido_ate IS NULL
JOIN silver.sgi_centros c       ON c.id_centro = m.id_centro
JOIN gold.dim_local l           ON l.nome = c.nome
JOIN gold.dim_tipo_produto tp   ON tp.cod_componente = gu.cod_componente
JOIN gold.dim_grupo_sanguineo g ON g.grupo = gu.grupo_sanguineo
JOIN gold.dim_tipo_movimento tm ON tm.tipo_movimento = m.tipo_movimento
                               AND tm.motivo = coalesce(m.motivo, 'Não aplicável')
) AS c (sk_data_movimento, sk_hora_movimento, sk_local, sk_tipo_produto, sk_grupo_sanguineo, sk_tipo_movimento, num_movimento, cod_unidade, num_expedicao, qtd_movimentos, delta_unidades, desperdicio);

MERGE INTO gold.fact_atualizacao_stock t
USING stg.fact_atualizacao_stock s
    ON t.num_movimento = s.num_movimento
WHEN MATCHED AND (t.sk_data_movimento IS DISTINCT FROM s.sk_data_movimento
                OR t.sk_hora_movimento IS DISTINCT FROM s.sk_hora_movimento
                OR t.sk_local IS DISTINCT FROM s.sk_local
                OR t.sk_tipo_produto IS DISTINCT FROM s.sk_tipo_produto
                OR t.sk_grupo_sanguineo IS DISTINCT FROM s.sk_grupo_sanguineo
                OR t.sk_tipo_movimento IS DISTINCT FROM s.sk_tipo_movimento
                OR t.cod_unidade IS DISTINCT FROM s.cod_unidade
                OR t.num_expedicao IS DISTINCT FROM s.num_expedicao
                OR t.qtd_movimentos IS DISTINCT FROM s.qtd_movimentos
                OR t.delta_unidades IS DISTINCT FROM s.delta_unidades
                OR t.desperdicio IS DISTINCT FROM s.desperdicio) THEN
    UPDATE SET sk_data_movimento = s.sk_data_movimento,
               sk_hora_movimento = s.sk_hora_movimento,
               sk_local = s.sk_local,
               sk_tipo_produto = s.sk_tipo_produto,
               sk_grupo_sanguineo = s.sk_grupo_sanguineo,
               sk_tipo_movimento = s.sk_tipo_movimento,
               cod_unidade = s.cod_unidade,
               num_expedicao = s.num_expedicao,
               qtd_movimentos = s.qtd_movimentos,
               delta_unidades = s.delta_unidades,
               desperdicio = s.desperdicio
WHEN NOT MATCHED THEN
    INSERT (sk_data_movimento, sk_hora_movimento, sk_local, sk_tipo_produto, sk_grupo_sanguineo, sk_tipo_movimento, num_movimento, cod_unidade, num_expedicao, qtd_movimentos, delta_unidades, desperdicio)
    VALUES (s.sk_data_movimento, s.sk_hora_movimento, s.sk_local, s.sk_tipo_produto, s.sk_grupo_sanguineo, s.sk_tipo_movimento, s.num_movimento, s.cod_unidade, s.num_expedicao, s.qtd_movimentos, s.delta_unidades, s.desperdicio)
WHEN NOT MATCHED BY SOURCE THEN
    DELETE;


-- Detalhe 5: chegada ao hospital. Grao: uma expedicao entregue.
-- PRESSUPOSTO: e o passo mais fragil da cadeia. Nenhuma fonte regista a
-- entrega. Assume-se seis horas de transito a partir da expedicao.
CREATE TABLE IF NOT EXISTS gold.fact_chegada_hospital (
    sk_data_chegada     INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_chegada     INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_data_expedicao   INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_local_origem     INT NOT NULL REFERENCES gold.dim_local (sk_local),
    sk_local_destino    INT NOT NULL REFERENCES gold.dim_local (sk_local),
    sk_urgencia         INT NOT NULL REFERENCES gold.dim_urgencia (sk_urgencia),
    num_expedicao       INT NOT NULL UNIQUE,
    num_pedido          INT NOT NULL,
    qtd_chegadas        INT NOT NULL DEFAULT 1,
    unidades_entregues  SMALLINT NOT NULL,
    horas_em_transito   NUMERIC(6,1) NOT NULL
);

CREATE OR REPLACE VIEW stg.fact_chegada_hospital (sk_data_chegada, sk_hora_chegada, sk_data_expedicao, sk_local_origem, sk_local_destino, sk_urgencia, num_expedicao, num_pedido, qtd_chegadas, unidades_entregues, horas_em_transito) AS
SELECT c.sk_data_chegada::integer AS sk_data_chegada,
       c.sk_hora_chegada::integer AS sk_hora_chegada,
       c.sk_data_expedicao::integer AS sk_data_expedicao,
       c.sk_local_origem::integer AS sk_local_origem,
       c.sk_local_destino::integer AS sk_local_destino,
       c.sk_urgencia::integer AS sk_urgencia,
       c.num_expedicao::integer AS num_expedicao,
       c.num_pedido::integer AS num_pedido,
       c.qtd_chegadas::integer AS qtd_chegadas,
       c.unidades_entregues::smallint AS unidades_entregues,
       c.horas_em_transito::numeric(6,1) AS horas_em_transito
FROM (
SELECT to_char(e.data_hora_expedicao + interval '6 hours', 'YYYYMMDD')::int,
       extract(hour from e.data_hora_expedicao + interval '6 hours')::int,
       to_char(e.data_hora_expedicao, 'YYYYMMDD')::int,
       lo.sk_local,
       ld.sk_local,
       p.urgencia,
       e.id_expedicao,
       e.num_pedido,
       1,
       (SELECT count(*) FROM silver.sgi_expedicao_unidades eu WHERE eu.id_expedicao = e.id_expedicao),
       6
FROM silver.sgi_expedicoes e
JOIN silver.sgi_centros c    ON c.id_centro = e.id_centro
JOIN gold.dim_local lo       ON lo.nome = c.nome
JOIN silver.sgph_hospitais h ON h.cod_hospital = e.cod_hospital
JOIN gold.dim_local ld       ON ld.nome = h.nome
JOIN silver.sgph_pedidos p   ON p.num_pedido = e.num_pedido AND p._valido_ate IS NULL
) AS c (sk_data_chegada, sk_hora_chegada, sk_data_expedicao, sk_local_origem, sk_local_destino, sk_urgencia, num_expedicao, num_pedido, qtd_chegadas, unidades_entregues, horas_em_transito);

MERGE INTO gold.fact_chegada_hospital t
USING stg.fact_chegada_hospital s
    ON t.num_expedicao = s.num_expedicao
WHEN MATCHED AND (t.sk_data_chegada IS DISTINCT FROM s.sk_data_chegada
                OR t.sk_hora_chegada IS DISTINCT FROM s.sk_hora_chegada
                OR t.sk_data_expedicao IS DISTINCT FROM s.sk_data_expedicao
                OR t.sk_local_origem IS DISTINCT FROM s.sk_local_origem
                OR t.sk_local_destino IS DISTINCT FROM s.sk_local_destino
                OR t.sk_urgencia IS DISTINCT FROM s.sk_urgencia
                OR t.num_pedido IS DISTINCT FROM s.num_pedido
                OR t.qtd_chegadas IS DISTINCT FROM s.qtd_chegadas
                OR t.unidades_entregues IS DISTINCT FROM s.unidades_entregues
                OR t.horas_em_transito IS DISTINCT FROM s.horas_em_transito) THEN
    UPDATE SET sk_data_chegada = s.sk_data_chegada,
               sk_hora_chegada = s.sk_hora_chegada,
               sk_data_expedicao = s.sk_data_expedicao,
               sk_local_origem = s.sk_local_origem,
               sk_local_destino = s.sk_local_destino,
               sk_urgencia = s.sk_urgencia,
               num_pedido = s.num_pedido,
               qtd_chegadas = s.qtd_chegadas,
               unidades_entregues = s.unidades_entregues,
               horas_em_transito = s.horas_em_transito
WHEN NOT MATCHED THEN
    INSERT (sk_data_chegada, sk_hora_chegada, sk_data_expedicao, sk_local_origem, sk_local_destino, sk_urgencia, num_expedicao, num_pedido, qtd_chegadas, unidades_entregues, horas_em_transito)
    VALUES (s.sk_data_chegada, s.sk_hora_chegada, s.sk_data_expedicao, s.sk_local_origem, s.sk_local_destino, s.sk_urgencia, s.num_expedicao, s.num_pedido, s.qtd_chegadas, s.unidades_entregues, s.horas_em_transito)
WHEN NOT MATCHED BY SOURCE THEN
    DELETE;


-- Tabela principal da cadeia 3. Grao: uma linha de pedido de um hospital.
-- Construida a partir dos factos de detalhe, unidos pelo id_linha. A unica
-- coisa que vem da Silver e o estado final da linha, que nenhum dos factos
-- de detalhe guarda: no momento do pedido a linha esta sempre por servir.
CREATE TABLE IF NOT EXISTS gold.fact_gestao_pedidos (
    sk_data_pedido              INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_primeira_expedicao  INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_ultima_expedicao    INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_chegada             INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_pedido              INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_local                    INT NOT NULL REFERENCES gold.dim_local (sk_local),
    sk_local_origem             INT NOT NULL REFERENCES gold.dim_local (sk_local),
    sk_tipo_produto             INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo          INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_urgencia                 INT NOT NULL REFERENCES gold.dim_urgencia (sk_urgencia),
    sk_estado_linha             INT NOT NULL REFERENCES gold.dim_estado_linha (sk_estado_linha),
    num_pedido                  INT NOT NULL,
    num_linha                   SMALLINT NOT NULL,
    id_linha                    INT NOT NULL PRIMARY KEY,
    -- funil do pedido: 0 ou 1, aditivas
    qtd_linhas_pedido           INT NOT NULL DEFAULT 1,
    foi_expedida                INT NOT NULL CHECK (foi_expedida   IN (0, 1)),
    foi_satisfeita              INT NOT NULL CHECK (foi_satisfeita IN (0, 1)),
    foi_cancelada               INT NOT NULL CHECK (foi_cancelada  IN (0, 1)),
    qtd_pedida                  SMALLINT NOT NULL,
    unidades_entregues          SMALLINT NOT NULL,
    qtd_em_falta                SMALLINT NOT NULL,
    num_expedicoes              SMALLINT NOT NULL,
    -- tempos; vazios quando o marco nao aconteceu
    horas_pedido_expedicao      NUMERIC(8,1),
    horas_pedido_chegada        NUMERIC(8,1),
    horas_em_transito           NUMERIC(6,1)
);

CREATE OR REPLACE VIEW stg.fact_gestao_pedidos (sk_data_pedido, sk_data_primeira_expedicao, sk_data_ultima_expedicao, sk_data_chegada, sk_hora_pedido, sk_local, sk_local_origem, sk_tipo_produto, sk_grupo_sanguineo, sk_urgencia, sk_estado_linha, num_pedido, num_linha, id_linha, qtd_linhas_pedido, foi_expedida, foi_satisfeita, foi_cancelada, qtd_pedida, unidades_entregues, qtd_em_falta, num_expedicoes, horas_pedido_expedicao, horas_pedido_chegada, horas_em_transito) AS
SELECT c.sk_data_pedido::integer AS sk_data_pedido,
       c.sk_data_primeira_expedicao::integer AS sk_data_primeira_expedicao,
       c.sk_data_ultima_expedicao::integer AS sk_data_ultima_expedicao,
       c.sk_data_chegada::integer AS sk_data_chegada,
       c.sk_hora_pedido::integer AS sk_hora_pedido,
       c.sk_local::integer AS sk_local,
       c.sk_local_origem::integer AS sk_local_origem,
       c.sk_tipo_produto::integer AS sk_tipo_produto,
       c.sk_grupo_sanguineo::integer AS sk_grupo_sanguineo,
       c.sk_urgencia::integer AS sk_urgencia,
       c.sk_estado_linha::integer AS sk_estado_linha,
       c.num_pedido::integer AS num_pedido,
       c.num_linha::smallint AS num_linha,
       c.id_linha::integer AS id_linha,
       c.qtd_linhas_pedido::integer AS qtd_linhas_pedido,
       c.foi_expedida::integer AS foi_expedida,
       c.foi_satisfeita::integer AS foi_satisfeita,
       c.foi_cancelada::integer AS foi_cancelada,
       c.qtd_pedida::smallint AS qtd_pedida,
       c.unidades_entregues::smallint AS unidades_entregues,
       c.qtd_em_falta::smallint AS qtd_em_falta,
       c.num_expedicoes::smallint AS num_expedicoes,
       c.horas_pedido_expedicao::numeric(8,1) AS horas_pedido_expedicao,
       c.horas_pedido_chegada::numeric(8,1) AS horas_pedido_chegada,
       c.horas_em_transito::numeric(6,1) AS horas_em_transito
FROM (
WITH expedido AS (
    SELECT id_linha,
           min(sk_data_expedicao)    AS sk_primeira,
           max(sk_data_expedicao)    AS sk_ultima,
           min(sk_local_origem)      AS sk_local_origem,
           count(*)                  AS unidades,
           count(DISTINCT num_expedicao) AS expedicoes,
           max(num_expedicao)        AS ultima_expedicao,
           min(horas_desde_pedido)   AS horas_primeira,
           max(horas_desde_pedido)   AS horas_ultima
    FROM gold.fact_distribuicao_envio
    GROUP BY id_linha
)
SELECT ph.sk_data_pedido,
       coalesce(ex.sk_primeira, 0),
       coalesce(ex.sk_ultima, 0),
       coalesce(ch.sk_data_chegada, 0),
       ph.sk_hora_pedido,
       ph.sk_local,
       coalesce(ex.sk_local_origem, 0),
       ph.sk_tipo_produto,
       ph.sk_grupo_sanguineo,
       ph.sk_urgencia,
       el.sk_estado_linha,
       ph.num_pedido,
       ph.num_linha,
       ph.id_linha,
       1,
       CASE WHEN ex.id_linha IS NOT NULL THEN 1 ELSE 0 END,
       CASE WHEN lp.estado_linha = 'SATISFEITA' THEN 1 ELSE 0 END,
       CASE WHEN lp.estado_linha = 'CANCELADA'  THEN 1 ELSE 0 END,
       ph.qtd_pedida,
       coalesce(ex.unidades, 0),
       greatest(ph.qtd_pedida - coalesce(ex.unidades, 0), 0),
       coalesce(ex.expedicoes, 0),
       ex.horas_primeira,
       ex.horas_ultima + 6,
       ch.horas_em_transito
FROM gold.fact_pedido_hospital ph
LEFT JOIN expedido ex ON ex.id_linha = ph.id_linha
LEFT JOIN gold.fact_chegada_hospital ch ON ch.num_expedicao = ex.ultima_expedicao
JOIN silver.sgph_linhas_pedido lp ON lp.id_linha = ph.id_linha AND lp._valido_ate IS NULL
JOIN gold.dim_estado_linha el     ON el.estado = lp.estado_linha
) AS c (sk_data_pedido, sk_data_primeira_expedicao, sk_data_ultima_expedicao, sk_data_chegada, sk_hora_pedido, sk_local, sk_local_origem, sk_tipo_produto, sk_grupo_sanguineo, sk_urgencia, sk_estado_linha, num_pedido, num_linha, id_linha, qtd_linhas_pedido, foi_expedida, foi_satisfeita, foi_cancelada, qtd_pedida, unidades_entregues, qtd_em_falta, num_expedicoes, horas_pedido_expedicao, horas_pedido_chegada, horas_em_transito);

MERGE INTO gold.fact_gestao_pedidos t
USING stg.fact_gestao_pedidos s
    ON t.id_linha = s.id_linha
WHEN MATCHED AND (t.sk_data_pedido IS DISTINCT FROM s.sk_data_pedido
                OR t.sk_data_primeira_expedicao IS DISTINCT FROM s.sk_data_primeira_expedicao
                OR t.sk_data_ultima_expedicao IS DISTINCT FROM s.sk_data_ultima_expedicao
                OR t.sk_data_chegada IS DISTINCT FROM s.sk_data_chegada
                OR t.sk_hora_pedido IS DISTINCT FROM s.sk_hora_pedido
                OR t.sk_local IS DISTINCT FROM s.sk_local
                OR t.sk_local_origem IS DISTINCT FROM s.sk_local_origem
                OR t.sk_tipo_produto IS DISTINCT FROM s.sk_tipo_produto
                OR t.sk_grupo_sanguineo IS DISTINCT FROM s.sk_grupo_sanguineo
                OR t.sk_urgencia IS DISTINCT FROM s.sk_urgencia
                OR t.sk_estado_linha IS DISTINCT FROM s.sk_estado_linha
                OR t.num_pedido IS DISTINCT FROM s.num_pedido
                OR t.num_linha IS DISTINCT FROM s.num_linha
                OR t.qtd_linhas_pedido IS DISTINCT FROM s.qtd_linhas_pedido
                OR t.foi_expedida IS DISTINCT FROM s.foi_expedida
                OR t.foi_satisfeita IS DISTINCT FROM s.foi_satisfeita
                OR t.foi_cancelada IS DISTINCT FROM s.foi_cancelada
                OR t.qtd_pedida IS DISTINCT FROM s.qtd_pedida
                OR t.unidades_entregues IS DISTINCT FROM s.unidades_entregues
                OR t.qtd_em_falta IS DISTINCT FROM s.qtd_em_falta
                OR t.num_expedicoes IS DISTINCT FROM s.num_expedicoes
                OR t.horas_pedido_expedicao IS DISTINCT FROM s.horas_pedido_expedicao
                OR t.horas_pedido_chegada IS DISTINCT FROM s.horas_pedido_chegada
                OR t.horas_em_transito IS DISTINCT FROM s.horas_em_transito) THEN
    UPDATE SET sk_data_pedido = s.sk_data_pedido,
               sk_data_primeira_expedicao = s.sk_data_primeira_expedicao,
               sk_data_ultima_expedicao = s.sk_data_ultima_expedicao,
               sk_data_chegada = s.sk_data_chegada,
               sk_hora_pedido = s.sk_hora_pedido,
               sk_local = s.sk_local,
               sk_local_origem = s.sk_local_origem,
               sk_tipo_produto = s.sk_tipo_produto,
               sk_grupo_sanguineo = s.sk_grupo_sanguineo,
               sk_urgencia = s.sk_urgencia,
               sk_estado_linha = s.sk_estado_linha,
               num_pedido = s.num_pedido,
               num_linha = s.num_linha,
               qtd_linhas_pedido = s.qtd_linhas_pedido,
               foi_expedida = s.foi_expedida,
               foi_satisfeita = s.foi_satisfeita,
               foi_cancelada = s.foi_cancelada,
               qtd_pedida = s.qtd_pedida,
               unidades_entregues = s.unidades_entregues,
               qtd_em_falta = s.qtd_em_falta,
               num_expedicoes = s.num_expedicoes,
               horas_pedido_expedicao = s.horas_pedido_expedicao,
               horas_pedido_chegada = s.horas_pedido_chegada,
               horas_em_transito = s.horas_em_transito
WHEN NOT MATCHED THEN
    INSERT (sk_data_pedido, sk_data_primeira_expedicao, sk_data_ultima_expedicao, sk_data_chegada, sk_hora_pedido, sk_local, sk_local_origem, sk_tipo_produto, sk_grupo_sanguineo, sk_urgencia, sk_estado_linha, num_pedido, num_linha, id_linha, qtd_linhas_pedido, foi_expedida, foi_satisfeita, foi_cancelada, qtd_pedida, unidades_entregues, qtd_em_falta, num_expedicoes, horas_pedido_expedicao, horas_pedido_chegada, horas_em_transito)
    VALUES (s.sk_data_pedido, s.sk_data_primeira_expedicao, s.sk_data_ultima_expedicao, s.sk_data_chegada, s.sk_hora_pedido, s.sk_local, s.sk_local_origem, s.sk_tipo_produto, s.sk_grupo_sanguineo, s.sk_urgencia, s.sk_estado_linha, s.num_pedido, s.num_linha, s.id_linha, s.qtd_linhas_pedido, s.foi_expedida, s.foi_satisfeita, s.foi_cancelada, s.qtd_pedida, s.unidades_entregues, s.qtd_em_falta, s.num_expedicoes, s.horas_pedido_expedicao, s.horas_pedido_chegada, s.horas_em_transito)
WHEN NOT MATCHED BY SOURCE THEN
    DELETE;


-- ============================================================
-- 5. Stock diario e cobertura mensal
-- ============================================================

-- Snapshot periodico do stock, o passo 0 da cadeia 3.
-- Grao: uma fotografia ao stock por dia, validade, produto, grupo e local.
-- Nao existe stock por dia em nenhuma fonte: constroi-se a partir dos
-- movimentos. Uma unidade conta no stock de um dia se ja entrou e ainda
-- nao saiu nesse dia. qtd_sacos_stock e semi-aditiva.
CREATE TABLE IF NOT EXISTS gold.fact_stock_diario (
    sk_data             INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_validade    INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_tipo_produto     INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_local            INT NOT NULL REFERENCES gold.dim_local (sk_local),
    qtd_sacos_stock     INT NOT NULL CHECK (qtd_sacos_stock >= 0),
    sacos_expedidos     INT NOT NULL DEFAULT 0,
    sacos_expirados     INT NOT NULL DEFAULT 0,
    PRIMARY KEY (sk_data, sk_data_validade, sk_tipo_produto, sk_grupo_sanguineo, sk_local)
);

CREATE OR REPLACE VIEW stg.fact_stock_diario (sk_data, sk_data_validade, sk_tipo_produto, sk_grupo_sanguineo, sk_local, qtd_sacos_stock, sacos_expedidos, sacos_expirados) AS
SELECT c.sk_data::integer AS sk_data,
       c.sk_data_validade::integer AS sk_data_validade,
       c.sk_tipo_produto::integer AS sk_tipo_produto,
       c.sk_grupo_sanguineo::integer AS sk_grupo_sanguineo,
       c.sk_local::integer AS sk_local,
       c.qtd_sacos_stock::integer AS qtd_sacos_stock,
       c.sacos_expedidos::integer AS sacos_expedidos,
       c.sacos_expirados::integer AS sacos_expirados
FROM (
WITH entrada AS (
    SELECT cod_unidade, min(data_hora)::date AS dia
    FROM silver.sgi_movimentos
    WHERE tipo_movimento = 'ENTRADA'
    GROUP BY 1
),
saida AS (
    SELECT cod_unidade, min(data_hora)::date AS dia
    FROM silver.sgi_movimentos
    WHERE tipo_movimento <> 'ENTRADA'
    GROUP BY 1
),
unidade AS (
    SELECT u.cod_unidade, u.cod_componente, u.grupo_sanguineo, u.data_validade,
           c.nome AS centro, e.dia AS dia_entrada, s.dia AS dia_saida
    FROM silver.sgi_unidades u
    JOIN silver.sgi_centros c ON c.id_centro = u.id_centro
    JOIN entrada e            ON e.cod_unidade = u.cod_unidade
    LEFT JOIN saida s         ON s.cod_unidade = u.cod_unidade
    WHERE u._valido_ate IS NULL
),
dias AS (
    SELECT generate_series(
               (SELECT min(dia_entrada) FROM unidade),
               (SELECT max(data_hora)::date FROM silver.sgi_movimentos),
               interval '1 day')::date AS dia
),
stock AS (
    SELECT d.dia, u.data_validade, u.cod_componente, u.grupo_sanguineo, u.centro,
           count(*) AS sacos
    FROM dias d
    JOIN unidade u ON u.dia_entrada <= d.dia
                  AND (u.dia_saida IS NULL OR u.dia_saida > d.dia)
    GROUP BY 1, 2, 3, 4, 5
),
saidas_do_dia AS (
    SELECT m.data_hora::date AS dia, u.data_validade, u.cod_componente,
           u.grupo_sanguineo, u.centro,
           count(*) FILTER (WHERE m.tipo_movimento = 'EXPEDICAO') AS expedidos,
           count(*) FILTER (WHERE m.tipo_movimento = 'EXPIRACAO') AS expirados
    FROM silver.sgi_movimentos m
    JOIN unidade u ON u.cod_unidade = m.cod_unidade
    WHERE m.tipo_movimento IN ('EXPEDICAO', 'EXPIRACAO')
    GROUP BY 1, 2, 3, 4, 5
)
-- O grao e todo o conjunto que teve stock OU teve movimento nesse dia.
-- Se partissemos so do stock, perdiamos as expiracoes: uma unidade expira no
-- proprio dia da validade, e nesse dia ja nao ha stock com essa validade,
-- por isso a linha nao existia e a expiracao desaparecia.
, chaves AS (
    SELECT dia, data_validade, cod_componente, grupo_sanguineo, centro FROM stock
    UNION
    SELECT dia, data_validade, cod_componente, grupo_sanguineo, centro FROM saidas_do_dia
)
SELECT to_char(k.dia, 'YYYYMMDD')::int,
       to_char(k.data_validade, 'YYYYMMDD')::int,
       tp.sk_tipo_produto,
       g.sk_grupo_sanguineo,
       l.sk_local,
       coalesce(s.sacos, 0),
       coalesce(x.expedidos, 0),
       coalesce(x.expirados, 0)
FROM chaves k
LEFT JOIN stock s ON s.dia = k.dia
                 AND s.data_validade = k.data_validade
                 AND s.cod_componente = k.cod_componente
                 AND s.grupo_sanguineo = k.grupo_sanguineo
                 AND s.centro = k.centro
LEFT JOIN saidas_do_dia x ON x.dia = k.dia
                         AND x.data_validade = k.data_validade
                         AND x.cod_componente = k.cod_componente
                         AND x.grupo_sanguineo = k.grupo_sanguineo
                         AND x.centro = k.centro
JOIN gold.dim_tipo_produto tp   ON tp.cod_componente = k.cod_componente
JOIN gold.dim_grupo_sanguineo g ON g.grupo = k.grupo_sanguineo
JOIN gold.dim_local l           ON l.nome = k.centro
) AS c (sk_data, sk_data_validade, sk_tipo_produto, sk_grupo_sanguineo, sk_local, qtd_sacos_stock, sacos_expedidos, sacos_expirados);

MERGE INTO gold.fact_stock_diario t
USING stg.fact_stock_diario s
    ON t.sk_data = s.sk_data
   AND t.sk_data_validade = s.sk_data_validade
   AND t.sk_tipo_produto = s.sk_tipo_produto
   AND t.sk_grupo_sanguineo = s.sk_grupo_sanguineo
   AND t.sk_local = s.sk_local
WHEN MATCHED AND (t.qtd_sacos_stock IS DISTINCT FROM s.qtd_sacos_stock
                OR t.sacos_expedidos IS DISTINCT FROM s.sacos_expedidos
                OR t.sacos_expirados IS DISTINCT FROM s.sacos_expirados) THEN
    UPDATE SET qtd_sacos_stock = s.qtd_sacos_stock,
               sacos_expedidos = s.sacos_expedidos,
               sacos_expirados = s.sacos_expirados
WHEN NOT MATCHED THEN
    INSERT (sk_data, sk_data_validade, sk_tipo_produto, sk_grupo_sanguineo, sk_local, qtd_sacos_stock, sacos_expedidos, sacos_expirados)
    VALUES (s.sk_data, s.sk_data_validade, s.sk_tipo_produto, s.sk_grupo_sanguineo, s.sk_local, s.qtd_sacos_stock, s.sacos_expedidos, s.sacos_expirados)
WHEN NOT MATCHED BY SOURCE THEN
    DELETE;


-- Cobertura mensal. Grao: um mes, por produto e grupo.
-- Esta sim e uma tabela agregada: nao le a Silver, resume as tabelas
-- principais das cadeias 2 e 3 para comparar oferta com procura.
CREATE TABLE IF NOT EXISTS gold.fact_cobertura_mensal (
    sk_data             INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_tipo_produto     INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    unidades_aprovadas  INT NOT NULL DEFAULT 0 CHECK (unidades_aprovadas >= 0),
    unidades_rejeitadas INT NOT NULL DEFAULT 0 CHECK (unidades_rejeitadas >= 0),
    qtd_pedida          INT NOT NULL DEFAULT 0 CHECK (qtd_pedida >= 0),
    PRIMARY KEY (sk_data, sk_tipo_produto, sk_grupo_sanguineo)
);

CREATE OR REPLACE VIEW stg.fact_cobertura_mensal (sk_data, sk_tipo_produto, sk_grupo_sanguineo, unidades_aprovadas, unidades_rejeitadas, qtd_pedida) AS
SELECT c.sk_data::integer AS sk_data,
       c.sk_tipo_produto::integer AS sk_tipo_produto,
       c.sk_grupo_sanguineo::integer AS sk_grupo_sanguineo,
       c.unidades_aprovadas::integer AS unidades_aprovadas,
       c.unidades_rejeitadas::integer AS unidades_rejeitadas,
       c.qtd_pedida::integer AS qtd_pedida
FROM (
WITH produzidos AS (
    SELECT (sk_data_producao / 100) * 100 + 1 AS sk_mes, sk_tipo_produto, sk_grupo_sanguineo,
           count(*) FILTER (WHERE foi_liberada = 1) AS aprovadas,
           count(*) FILTER (WHERE foi_liberada = 0) AS rejeitadas
    FROM gold.fact_processamento_produto
    GROUP BY 1, 2, 3
),
pedidos AS (
    SELECT (sk_data_pedido / 100) * 100 + 1 AS sk_mes, sk_tipo_produto, sk_grupo_sanguineo,
           sum(qtd_pedida) AS pedida
    FROM gold.fact_pedido_hospital
    GROUP BY 1, 2, 3
)
SELECT coalesce(pr.sk_mes, pe.sk_mes),
       coalesce(pr.sk_tipo_produto, pe.sk_tipo_produto),
       coalesce(pr.sk_grupo_sanguineo, pe.sk_grupo_sanguineo),
       coalesce(pr.aprovadas, 0),
       coalesce(pr.rejeitadas, 0),
       coalesce(pe.pedida, 0)
FROM produzidos pr
FULL OUTER JOIN pedidos pe ON pe.sk_mes = pr.sk_mes
                          AND pe.sk_tipo_produto = pr.sk_tipo_produto
                          AND pe.sk_grupo_sanguineo = pr.sk_grupo_sanguineo
) AS c (sk_data, sk_tipo_produto, sk_grupo_sanguineo, unidades_aprovadas, unidades_rejeitadas, qtd_pedida);

MERGE INTO gold.fact_cobertura_mensal t
USING stg.fact_cobertura_mensal s
    ON t.sk_data = s.sk_data
   AND t.sk_tipo_produto = s.sk_tipo_produto
   AND t.sk_grupo_sanguineo = s.sk_grupo_sanguineo
WHEN MATCHED AND (t.unidades_aprovadas IS DISTINCT FROM s.unidades_aprovadas
                OR t.unidades_rejeitadas IS DISTINCT FROM s.unidades_rejeitadas
                OR t.qtd_pedida IS DISTINCT FROM s.qtd_pedida) THEN
    UPDATE SET unidades_aprovadas = s.unidades_aprovadas,
               unidades_rejeitadas = s.unidades_rejeitadas,
               qtd_pedida = s.qtd_pedida
WHEN NOT MATCHED THEN
    INSERT (sk_data, sk_tipo_produto, sk_grupo_sanguineo, unidades_aprovadas, unidades_rejeitadas, qtd_pedida)
    VALUES (s.sk_data, s.sk_tipo_produto, s.sk_grupo_sanguineo, s.unidades_aprovadas, s.unidades_rejeitadas, s.qtd_pedida)
WHEN NOT MATCHED BY SOURCE THEN
    DELETE;
