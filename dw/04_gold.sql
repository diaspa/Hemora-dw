-- ============================================================
-- Camada GOLD: tres cadeias de valor
-- ============================================================
-- Correr com:
--   docker compose exec dw psql -U shut -d dw -f /docker-entrypoint-initdb.d/04_gold.sql
--
-- O ficheiro cria as tabelas e carrega-as a partir da Silver, por ordem:
--   1. dimensoes conformes, partilhadas pelas tres cadeias
--   2. cadeia 1, a dadiva:  check-in, triagem, colheita, check-out, suspensao
--   3. cadeia 2, o produto: envio, chegada, analise, reparticao, embalagem, stock
--   4. cadeia 3, o pedido:  pedido, snapshot, expedicao, movimentos, chegada
--   5. stock diario e cobertura mensal
-- Cada cadeia acaba na sua tabela principal, construida a partir dos
-- factos de detalhe dessa cadeia.

-- tabelas principais e factos de detalhe
DROP TABLE IF EXISTS gold.fact_cobertura_mensal CASCADE;
DROP TABLE IF EXISTS gold.fact_stock_diario CASCADE;
DROP TABLE IF EXISTS gold.fact_gestao_pedidos CASCADE;
DROP TABLE IF EXISTS gold.fact_chegada_hospital CASCADE;
DROP TABLE IF EXISTS gold.fact_atualizacao_stock CASCADE;
DROP TABLE IF EXISTS gold.fact_distribuicao_envio CASCADE;
DROP TABLE IF EXISTS gold.fact_snapshot_pedidos CASCADE;
DROP TABLE IF EXISTS gold.fact_pedido_hospital CASCADE;
DROP TABLE IF EXISTS gold.fact_processamento_produto CASCADE;
DROP TABLE IF EXISTS gold.fact_registo_stock CASCADE;
DROP TABLE IF EXISTS gold.fact_embalagem CASCADE;
DROP TABLE IF EXISTS gold.fact_reparticao CASCADE;
DROP TABLE IF EXISTS gold.fact_analise CASCADE;
DROP TABLE IF EXISTS gold.fact_chegada CASCADE;
DROP TABLE IF EXISTS gold.fact_envio CASCADE;
DROP TABLE IF EXISTS gold.fact_dadiva CASCADE;
DROP TABLE IF EXISTS gold.fact_suspensao CASCADE;
DROP TABLE IF EXISTS gold.fact_check_out CASCADE;
DROP TABLE IF EXISTS gold.fact_colheita CASCADE;
DROP TABLE IF EXISTS gold.fact_triagem CASCADE;
DROP TABLE IF EXISTS gold.fact_check_in CASCADE;

-- modelo antigo, substituido por estas cadeias
DROP TABLE IF EXISTS gold.fact_pedido CASCADE;
DROP TABLE IF EXISTS gold.fact_produto CASCADE;
DROP TABLE IF EXISTS gold.fact_atendimento CASCADE;
DROP TABLE IF EXISTS gold.dim_estado_entrega CASCADE;
DROP TABLE IF EXISTS gold.dim_analise_resultado CASCADE;
DROP TABLE IF EXISTS gold.dim_triagem CASCADE;

-- dimensoes
DROP TABLE IF EXISTS gold.dim_tipo_movimento CASCADE;
DROP TABLE IF EXISTS gold.dim_estado_linha CASCADE;
DROP TABLE IF EXISTS gold.dim_urgencia CASCADE;
DROP TABLE IF EXISTS gold.dim_estado_unidade CASCADE;
DROP TABLE IF EXISTS gold.dim_teste CASCADE;
DROP TABLE IF EXISTS gold.dim_motivo_suspensao CASCADE;
DROP TABLE IF EXISTS gold.dim_resultado_atendimento CASCADE;
DROP TABLE IF EXISTS gold.dim_conformidade CASCADE;
DROP TABLE IF EXISTS gold.dim_estado_dadiva CASCADE;
DROP TABLE IF EXISTS gold.dim_resultado_triagem CASCADE;
DROP TABLE IF EXISTS gold.dim_profissional CASCADE;
DROP TABLE IF EXISTS gold.dim_hora CASCADE;
DROP TABLE IF EXISTS gold.dim_dador CASCADE;
DROP TABLE IF EXISTS gold.dim_ponto_recolha CASCADE;
DROP TABLE IF EXISTS gold.dim_local CASCADE;
DROP TABLE IF EXISTS gold.dim_tipo_produto CASCADE;
DROP TABLE IF EXISTS gold.dim_grupo_sanguineo CASCADE;
DROP TABLE IF EXISTS gold.dim_data CASCADE;


-- ============================================================
-- 1. Dimensoes conformes
-- ============================================================

-- Calendario. Nao vem da Silver: e gerado.
-- Linha 0: o marco nao aconteceu. Linha -1: ainda nao foi entregue.
CREATE TABLE gold.dim_data (
    sk_data     INT PRIMARY KEY,
    data        DATE NOT NULL,
    dia         INT NOT NULL,
    dia_semana  VARCHAR(20) NOT NULL,
    mes_num     INT NOT NULL,
    mes         VARCHAR(20) NOT NULL,
    ano         INT NOT NULL,
    fim_semana  BOOLEAN NOT NULL
);

INSERT INTO gold.dim_data
SELECT to_char(d, 'YYYYMMDD')::int,
       d,
       extract(day from d)::int,
       (array['domingo','segunda','terça','quarta','quinta','sexta','sábado'])[extract(dow from d)::int + 1],
       extract(month from d)::int,
       (array['janeiro','fevereiro','março','abril','maio','junho','julho','agosto','setembro','outubro','novembro','dezembro'])[extract(month from d)::int],
       extract(year from d)::int,
       extract(dow from d) IN (0, 6)
FROM generate_series('2024-01-01'::date, '2027-12-31'::date, interval '1 day') AS d;

INSERT INTO gold.dim_data VALUES
    ( 0, '9999-12-30', 0, 'Não aplicável',      0, 'Não aplicável',      9999, FALSE),
    (-1, '9999-12-31', 0, 'Ainda não entregue', 0, 'Ainda não entregue', 9999, FALSE);


-- Hora do dia. Tambem e gerada: 24 linhas, uma por hora.
CREATE TABLE gold.dim_hora (
    sk_hora      INT PRIMARY KEY,
    hora_label   VARCHAR(13) NOT NULL,
    periodo_dia  VARCHAR(10) NOT NULL
);

INSERT INTO gold.dim_hora
SELECT h,
       lpad(h::text, 2, '0') || ':00-' || lpad(h::text, 2, '0') || ':59',
       CASE WHEN h BETWEEN 0  AND 6  THEN 'madrugada'
            WHEN h BETWEEN 7  AND 12 THEN 'manhã'
            WHEN h BETWEEN 13 AND 19 THEN 'tarde'
            ELSE 'noite' END
FROM generate_series(0, 23) AS h;


-- Grupo sanguineo. Fixa. A Silver ja usa este formato nas quatro fontes.
CREATE TABLE gold.dim_grupo_sanguineo (
    sk_grupo_sanguineo  INT PRIMARY KEY,
    grupo               VARCHAR(3) NOT NULL UNIQUE,
    grupo_abo           VARCHAR(2) NOT NULL,
    fator_rh            CHAR(1) NOT NULL
);

INSERT INTO gold.dim_grupo_sanguineo VALUES
    (1,'O+','O','+'), (2,'O-','O','-'), (3,'A+','A','+'), (4,'A-','A','-'),
    (5,'B+','B','+'), (6,'B-','B','-'), (7,'AB+','AB','+'), (8,'AB-','AB','-');


-- Tipo de produto. Vem dos componentes do laboratorio.
CREATE TABLE gold.dim_tipo_produto (
    sk_tipo_produto  INT PRIMARY KEY,
    cod_componente   VARCHAR(4) NOT NULL UNIQUE,
    tipo_produto     VARCHAR(30) NOT NULL,
    categoria        VARCHAR(15) NOT NULL
);

INSERT INTO gold.dim_tipo_produto VALUES
    (1, 'GV',   'Glóbulos vermelhos', 'componente'),
    (2, 'PLAS', 'Plasma',             'componente'),
    (3, 'PLQ',  'Plaquetas',          'componente');


-- Local. Junta os centros de armazenamento e os hospitais.
-- Linha 0: a unidade nunca chegou a entrar em stock nenhum.
CREATE TABLE gold.dim_local (
    sk_local    INT PRIMARY KEY,
    nome        VARCHAR(100) NOT NULL UNIQUE,
    tipo_local  VARCHAR(15) NOT NULL,
    localidade  VARCHAR(100) NOT NULL,
    data_inicio DATE NOT NULL,
    data_fim    DATE,
    is_current  INT NOT NULL CHECK (is_current IN (0, 1))
);

INSERT INTO gold.dim_local VALUES
    (0, 'Não aplicável', 'não aplicável', 'Não aplicável', '1900-01-01', NULL, 1);

INSERT INTO gold.dim_local
SELECT row_number() OVER (ORDER BY tipo_local, nome), nome, tipo_local, localidade,
       DATE '2024-01-01', NULL, 1
FROM (
    SELECT c.nome, 'stock central' AS tipo_local, c.concelho AS localidade
    FROM silver.sgi_centros c
    UNION ALL
    SELECT h.nome, 'hospital', l.concelho_chave
    FROM silver.sgph_hospitais h
    JOIN silver.sgph_localidades l ON l.id_localidade = h.id_localidade
) AS locais;


-- Ponto de recolha. A chave e o proprio id_posto do sistema de origem.
CREATE TABLE gold.dim_ponto_recolha (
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
     '1900-01-01', NULL, 1);

INSERT INTO gold.dim_ponto_recolha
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
JOIN silver.sgdd_concelhos c ON c.cod_concelho = p.cod_concelho;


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
CREATE TABLE gold.dim_dador (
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
     '1900-01-01', NULL, 1);

INSERT INTO gold.dim_dador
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
FROM fechadas;


-- ============================================================
-- 2. Cadeia 1: a dadiva
-- ============================================================
-- Do check-in ao check-out. Cinco factos de detalhe, um por acontecimento,
-- e a tabela principal fact_dadiva, ao grao da visita.

-- Profissional: os medicos da triagem e os tecnicos do laboratorio.
CREATE TABLE gold.dim_profissional (
    sk_profissional   INT PRIMARY KEY,
    cod_profissional  VARCHAR(6) NOT NULL UNIQUE,
    funcao            VARCHAR(30) NOT NULL
);

INSERT INTO gold.dim_profissional VALUES (0, 'N/D', 'Desconhecido');

INSERT INTO gold.dim_profissional
SELECT row_number() OVER (ORDER BY cod, funcao), cod, funcao
FROM (
    SELECT DISTINCT cod_medico  AS cod, 'médico de triagem'     AS funcao FROM silver.sgdd_triagens
    UNION
    SELECT DISTINCT cod_tecnico AS cod, 'técnico de laboratório' AS funcao FROM silver.sil_analises
) AS profissionais;


-- Resultado da triagem (junk): apto, ou nao apto com o motivo.
-- Linha 0: o dador nao chegou a ser triado.
CREATE TABLE gold.dim_resultado_triagem (
    sk_resultado_triagem  INT PRIMARY KEY,
    apto                  BOOLEAN NOT NULL,
    motivo_inaptidao      VARCHAR(60) NOT NULL
);

INSERT INTO gold.dim_resultado_triagem VALUES (0, FALSE, 'Não triado');

INSERT INTO gold.dim_resultado_triagem
SELECT row_number() OVER (ORDER BY apto, motivo), apto, motivo
FROM (
    SELECT DISTINCT apto, coalesce(motivo_inaptidao, 'Não aplicável') AS motivo
    FROM silver.sgdd_triagens
) AS combinacoes;


-- Estado da dadiva (junk). Linha 0: nao houve colheita nenhuma.
CREATE TABLE gold.dim_estado_dadiva (
    sk_estado_dadiva  INT PRIMARY KEY,
    completa          BOOLEAN NOT NULL,
    classificacao     VARCHAR(20) NOT NULL
);

INSERT INTO gold.dim_estado_dadiva VALUES
    (0, FALSE, 'Sem colheita'),
    (1, TRUE,  'Completa'),
    (2, FALSE, 'Interrompida');


-- Conformidade do saco a chegada ao laboratorio (junk).
-- Linha 0: o saco nunca chegou a dar entrada.
CREATE TABLE gold.dim_conformidade (
    sk_conformidade          INT PRIMARY KEY,
    conforme                 BOOLEAN NOT NULL,
    motivo_nao_conformidade  VARCHAR(120) NOT NULL
);

INSERT INTO gold.dim_conformidade VALUES (0, FALSE, 'Sem receção');

INSERT INTO gold.dim_conformidade
SELECT row_number() OVER (ORDER BY conforme, motivo), conforme, motivo
FROM (
    SELECT DISTINCT conforme, coalesce(observacoes, 'Não aplicável') AS motivo
    FROM silver.sil_rececoes
) AS combinacoes;


-- Como acabou a visita. Fixa.
CREATE TABLE gold.dim_resultado_atendimento (
    sk_resultado_atendimento  INT PRIMARY KEY,
    resultado                 VARCHAR(10) NOT NULL,
    deu_sangue                BOOLEAN NOT NULL,
    descricao                 VARCHAR(80) NOT NULL
);

INSERT INTO gold.dim_resultado_atendimento VALUES
    (1, 'COMPLETA',   TRUE,  'Dador deu sangue e a colheita foi até ao fim'),
    (2, 'INCOMPLETA', TRUE,  'Colheita começou mas foi interrompida'),
    (3, 'SUSPENSA',   FALSE, 'Dador saiu sem dar sangue, reprovado na triagem');


-- Motivo da suspensao (junk).
CREATE TABLE gold.dim_motivo_suspensao (
    sk_motivo_suspensao  INT PRIMARY KEY,
    tipo                 VARCHAR(10) NOT NULL,
    motivo               VARCHAR(60) NOT NULL
);

INSERT INTO gold.dim_motivo_suspensao
SELECT row_number() OVER (ORDER BY tipo, motivo), tipo, motivo
FROM (
    SELECT DISTINCT tipo, coalesce(motivo, 'Não indicado') AS motivo
    FROM silver.sgdd_suspensoes
) AS combinacoes;


-- Detalhe 1: check-in. Grao: a chegada de um dador a uma sessao.
-- Tabela de factos sem factos: so a contagem.
CREATE TABLE gold.fact_check_in (
    sk_data_chegada   INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_chegada   INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_dador          INT NOT NULL REFERENCES gold.dim_dador (sk_dador),
    sk_ponto_recolha  INT NOT NULL REFERENCES gold.dim_ponto_recolha (sk_ponto_recolha),
    num_atendimento   BIGINT NOT NULL UNIQUE,
    num_sessao        INT NOT NULL,
    qtd_check_ins     INT NOT NULL DEFAULT 1
);

INSERT INTO gold.fact_check_in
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
                                        AND coalesce(dd.data_fim, DATE '9999-12-31');


-- Detalhe 2: triagem. Grao: a avaliacao clinica de um atendimento.
-- As quatro ultimas medidas sao nao aditivas: faz-se media, nunca soma.
CREATE TABLE gold.fact_triagem (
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

INSERT INTO gold.fact_triagem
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
                                        AND coalesce(dd.data_fim, DATE '9999-12-31');


-- Detalhe 3: colheita. Grao: uma dadiva. So existe linha se houve colheita.
CREATE TABLE gold.fact_colheita (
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

INSERT INTO gold.fact_colheita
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
                                        AND coalesce(dd.data_fim, DATE '9999-12-31');


-- Detalhe 4: check-out. Grao: a saida do dador.
-- PRESSUPOSTO: nenhuma fonte regista a saida. Deriva-se do fim da colheita
-- mais 15 minutos de recobro; sem colheita, da triagem mais 5 minutos.
CREATE TABLE gold.fact_check_out (
    sk_data_saida             INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_hora_saida             INT NOT NULL REFERENCES gold.dim_hora (sk_hora),
    sk_dador                  INT NOT NULL REFERENCES gold.dim_dador (sk_dador),
    sk_ponto_recolha          INT NOT NULL REFERENCES gold.dim_ponto_recolha (sk_ponto_recolha),
    sk_resultado_atendimento  INT NOT NULL REFERENCES gold.dim_resultado_atendimento (sk_resultado_atendimento),
    num_atendimento           BIGINT NOT NULL UNIQUE,
    qtd_check_outs            INT NOT NULL DEFAULT 1,
    duracao_visita_min        NUMERIC(6,1) NOT NULL
);

INSERT INTO gold.fact_check_out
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
                                        AND coalesce(dd.data_fim, DATE '9999-12-31');


-- Detalhe 5: suspensao do dador. Grao: uma suspensao.
-- Nas definitivas a data de fim aponta para a linha 0, "Nao aplicavel".
CREATE TABLE gold.fact_suspensao (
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

INSERT INTO gold.fact_suspensao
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
                                        AND coalesce(dd.data_fim, DATE '9999-12-31');


-- Tabela principal da cadeia 1. Grao: a visita completa de um dador.
-- Snapshot acumulado: uma linha por atendimento, com os cinco marcos lado a
-- lado. Nao le a Silver para as dimensoes nem para o funil: junta os cinco
-- factos de detalhe pelo num_atendimento, que e a dimensao degenerada que os
-- liga. So vai a Silver buscar os instantes necessarios aos tempos de ciclo.
-- Marco que nao aconteceu aponta para a linha 0 da dim_data, "Nao aplicavel".
CREATE TABLE gold.fact_dadiva (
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

INSERT INTO gold.fact_dadiva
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
                                  AND cf.motivo_nao_conformidade = coalesce(r.observacoes, 'Não aplicável');


-- ============================================================
-- 3. Cadeia 2: o produto
-- ============================================================
-- Do saco que sai do posto ate a unidade de componente registada em stock.
-- ATENCAO: no passo da reparticao muda o grao. Ate la conta-se por dadiva,
-- a partir dali conta-se por unidade de componente.

-- Teste de despiste (junk). O ABO_RH nao reprova: so confirma o grupo.
CREATE TABLE gold.dim_teste (
    sk_teste    INT PRIMARY KEY,
    tipo_teste  VARCHAR(8) NOT NULL,
    resultado   VARCHAR(10) NOT NULL,
    reprova     BOOLEAN NOT NULL
);

INSERT INTO gold.dim_teste
SELECT row_number() OVER (ORDER BY tipo_teste, resultado),
       tipo_teste, resultado,
       (tipo_teste <> 'ABO_RH' AND resultado = 'POSITIVO')
FROM (SELECT DISTINCT tipo_teste, resultado FROM silver.sil_analises) AS testes;


-- Estado da unidade no laboratorio (junk).
CREATE TABLE gold.dim_estado_unidade (
    sk_estado_unidade  INT PRIMARY KEY,
    estado             VARCHAR(10) NOT NULL,
    motivo_rejeicao    VARCHAR(60) NOT NULL
);

INSERT INTO gold.dim_estado_unidade
SELECT row_number() OVER (ORDER BY estado, motivo), estado, motivo
FROM (
    SELECT DISTINCT estado, coalesce(motivo_rejeicao, 'Não aplicável') AS motivo
    FROM silver.sil_unidades
) AS combinacoes;


-- Detalhe 1: envio do saco para o laboratorio. Grao: uma dadiva.
-- PRESSUPOSTO: nao ha guia de transporte em fonte nenhuma. O instante do
-- envio deriva-se da hora de fim da sessao de colheita.
CREATE TABLE gold.fact_envio (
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

INSERT INTO gold.fact_envio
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
JOIN gold.dim_grupo_sanguineo g     ON g.grupo = d.grupo_sanguineo;


-- Detalhe 2: chegada ao laboratorio. Grao: uma dadiva recebida.
-- Nao tem dim_dador de proposito: a partir daqui o saco e anonimo.
CREATE TABLE gold.fact_chegada (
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

INSERT INTO gold.fact_chegada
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
                                   AND cf.motivo_nao_conformidade = coalesce(r.observacoes, 'Não aplicável');


-- Detalhe 3: analise de despiste. Grao: um teste a uma dadiva.
-- Cinco linhas por dadiva, uma por teste.
CREATE TABLE gold.fact_analise (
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

INSERT INTO gold.fact_analise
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
JOIN gold.dim_profissional pr   ON pr.cod_profissional = an.cod_tecnico;


-- Detalhe 4: reparticao em componentes. AQUI MUDA O GRAO.
-- Grao: uma unidade de componente. Uma dadiva da globulos e plasma;
-- quatro dadivas dao uma pool de plaquetas, que fica sem dadiva de origem.
CREATE TABLE gold.fact_reparticao (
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

INSERT INTO gold.fact_reparticao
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
WHERE u._valido_ate IS NULL;   -- so a versao atual


-- Detalhe 5: embalagem e libertacao. Grao: uma unidade libertada.
-- PRESSUPOSTO: nao ha registo da embalagem. Usa-se a data de libertacao.
CREATE TABLE gold.fact_embalagem (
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

INSERT INTO gold.fact_embalagem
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
  AND u.data_liberacao IS NOT NULL;


-- Detalhe 6: registo em stock. Grao: uma unidade dada como entrada num centro.
CREATE TABLE gold.fact_registo_stock (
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

INSERT INTO gold.fact_registo_stock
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
WHERE gu._valido_ate IS NULL;


-- Tabela principal da cadeia 2. Grao: uma unidade de componente.
-- Construida a partir dos seis factos de detalhe. Os tempos saem das
-- medidas que ja la estao, somadas: nao e preciso voltar a Silver.
-- A unica excecao e o estado final da unidade, que so a Silver tem para
-- as unidades que nunca chegaram a ser libertadas.
CREATE TABLE gold.fact_processamento_produto (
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

INSERT INTO gold.fact_processamento_produto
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
                               AND eu.motivo_rejeicao = coalesce(u.motivo_rejeicao, 'Não aplicável');


-- ============================================================
-- 4. Cadeia 3: o pedido
-- ============================================================
-- Do pedido do hospital ate a entrega. Inclui os dois snapshots diarios,
-- o de stock (mais abaixo) e o dos pedidos em aberto.

-- Urgencia do pedido. Fixa: a chave e o proprio nivel.
CREATE TABLE gold.dim_urgencia (
    sk_urgencia  INT PRIMARY KEY,
    nivel        SMALLINT NOT NULL,
    descricao    VARCHAR(12) NOT NULL,
    prioritario  BOOLEAN NOT NULL
);

INSERT INTO gold.dim_urgencia VALUES
    (1, 1, 'rotina',    FALSE),
    (2, 2, 'urgente',   TRUE),
    (3, 3, 'emergente', TRUE);


-- Estado da linha de pedido. Fixa.
CREATE TABLE gold.dim_estado_linha (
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
    (5, 'CANCELADA',      TRUE,  FALSE);


-- Tipo de movimento de stock (junk).
CREATE TABLE gold.dim_tipo_movimento (
    sk_tipo_movimento  INT PRIMARY KEY,
    tipo_movimento     VARCHAR(15) NOT NULL,
    sentido            VARCHAR(7) NOT NULL,
    motivo             VARCHAR(60) NOT NULL,
    desperdicio        BOOLEAN NOT NULL
);

INSERT INTO gold.dim_tipo_movimento
SELECT row_number() OVER (ORDER BY tipo, motivo),
       tipo,
       CASE WHEN tipo = 'ENTRADA' THEN 'entrada' ELSE 'saida' END,
       motivo,
       tipo IN ('EXPIRACAO', 'DESCARTE')
FROM (
    SELECT DISTINCT tipo_movimento AS tipo, coalesce(motivo, 'Não aplicável') AS motivo
    FROM silver.sgi_movimentos
) AS combinacoes;


-- Detalhe 1: pedido do hospital. Grao: uma linha de pedido.
CREATE TABLE gold.fact_pedido_hospital (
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

INSERT INTO gold.fact_pedido_hospital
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
WHERE lp._valido_ate IS NULL;   -- so a versao atual


-- Detalhe 2: snapshot diario dos pedidos em aberto.
-- Grao: um dia, uma linha de pedido. Uma linha aparece todos os dias desde
-- o pedido ate ao dia em que foi servida. qtd_por_satisfazer e semi-aditiva:
-- soma-se por hospital ou por produto, nunca ao longo do tempo.
-- PRESSUPOSTO: as linhas canceladas e nao satisfeitas nao tem data de fecho
-- em fonte nenhuma; fecham no proprio dia do pedido.
CREATE TABLE gold.fact_snapshot_pedidos (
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

INSERT INTO gold.fact_snapshot_pedidos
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
JOIN linhas l ON l.id_linha = ac.id_linha;


-- Detalhe 3: expedicao. Grao: uma unidade que sai de um centro.
CREATE TABLE gold.fact_distribuicao_envio (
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

INSERT INTO gold.fact_distribuicao_envio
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
JOIN gold.dim_grupo_sanguineo g ON g.grupo = gu.grupo_sanguineo;


-- Detalhe 4: atualizacao do stock. Grao: um movimento de uma unidade.
CREATE TABLE gold.fact_atualizacao_stock (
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

INSERT INTO gold.fact_atualizacao_stock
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
                               AND tm.motivo = coalesce(m.motivo, 'Não aplicável');


-- Detalhe 5: chegada ao hospital. Grao: uma expedicao entregue.
-- PRESSUPOSTO: e o passo mais fragil da cadeia. Nenhuma fonte regista a
-- entrega. Assume-se seis horas de transito a partir da expedicao.
CREATE TABLE gold.fact_chegada_hospital (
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

INSERT INTO gold.fact_chegada_hospital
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
JOIN silver.sgph_pedidos p   ON p.num_pedido = e.num_pedido AND p._valido_ate IS NULL;


-- Tabela principal da cadeia 3. Grao: uma linha de pedido de um hospital.
-- Construida a partir dos factos de detalhe, unidos pelo id_linha. A unica
-- coisa que vem da Silver e o estado final da linha, que nenhum dos factos
-- de detalhe guarda: no momento do pedido a linha esta sempre por servir.
CREATE TABLE gold.fact_gestao_pedidos (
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

INSERT INTO gold.fact_gestao_pedidos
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
JOIN gold.dim_estado_linha el     ON el.estado = lp.estado_linha;


-- ============================================================
-- 5. Stock diario e cobertura mensal
-- ============================================================

-- Snapshot periodico do stock, o passo 0 da cadeia 3.
-- Grao: uma fotografia ao stock por dia, validade, produto, grupo e local.
-- Nao existe stock por dia em nenhuma fonte: constroi-se a partir dos
-- movimentos. Uma unidade conta no stock de um dia se ja entrou e ainda
-- nao saiu nesse dia. qtd_sacos_stock e semi-aditiva.
CREATE TABLE gold.fact_stock_diario (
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

INSERT INTO gold.fact_stock_diario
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
JOIN gold.dim_local l           ON l.nome = k.centro;


-- Cobertura mensal. Grao: um mes, por produto e grupo.
-- Esta sim e uma tabela agregada: nao le a Silver, resume as tabelas
-- principais das cadeias 2 e 3 para comparar oferta com procura.
CREATE TABLE gold.fact_cobertura_mensal (
    sk_data             INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_tipo_produto     INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    unidades_aprovadas  INT NOT NULL DEFAULT 0 CHECK (unidades_aprovadas >= 0),
    unidades_rejeitadas INT NOT NULL DEFAULT 0 CHECK (unidades_rejeitadas >= 0),
    qtd_pedida          INT NOT NULL DEFAULT 0 CHECK (qtd_pedida >= 0),
    PRIMARY KEY (sk_data, sk_tipo_produto, sk_grupo_sanguineo)
);

INSERT INTO gold.fact_cobertura_mensal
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
                          AND pe.sk_grupo_sanguineo = pr.sk_grupo_sanguineo;
