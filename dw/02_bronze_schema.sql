-- Tabelas da camada Bronze: uma por cada tabela das 4 fontes.
-- Corre no primeiro arranque do contentor dw, logo a seguir ao 01_schemas.sql.
--
-- Regras da Bronze:
--   * Nome: <sistema>_<tabela>, com o nome exato da tabela na fonte (ex.: sgph_pedidos).
--   * Mesmas colunas e tipos da fonte, mais _extraido_em.
--   * Cada extração acrescenta a fotografia completa da tabela. Nunca se apaga nem se altera nada.
--   * _extraido_em: momento em que a extração começou, igual em todas as linhas dessa fotografia.
--   * Sem PRIMARY KEY, UNIQUE, REFERENCES, CHECK, NOT NULL, DEFAULT nem índices:
--     a mesma linha da fonte aparece uma vez por fotografia, e a Bronze guarda o que vier,
--     mesmo que esteja errado. Validar é trabalho da Silver.
--   * Tipos do MySQL (sgph) traduzidos para Postgres sem mudar os valores:
--     INT -> INTEGER, TINYINT -> SMALLINT (o 0/1 do "ativo" fica 0/1), DATETIME -> TIMESTAMP.


-- ============================================================
-- SGDD · Dadores e Dádivas (Postgres)
-- ============================================================

CREATE TABLE bronze.sgdd_concelhos (
    cod_concelho          CHAR(4),
    nome                  VARCHAR(60),
    distrito              VARCHAR(30),
    regiao                VARCHAR(40),
    _extraido_em          TIMESTAMP    NOT NULL
);

CREATE TABLE bronze.sgdd_postos_colheita (
    id_posto              INTEGER,
    nome                  VARCHAR(80),
    tipo                  VARCHAR(5),
    morada                VARCHAR(120),
    cod_concelho          CHAR(4),
    ativo                 BOOLEAN,
    created_at            TIMESTAMP,
    _extraido_em          TIMESTAMP    NOT NULL
);

CREATE TABLE bronze.sgdd_dadores (
    id_dador              INTEGER,
    nome                  VARCHAR(120),
    data_nascimento       DATE,
    sexo                  CHAR(1),
    grupo_abo             VARCHAR(2),
    fator_rh              CHAR(1),
    nif                   CHAR(9),
    telefone              VARCHAR(20),
    email                 VARCHAR(120),
    morada                VARCHAR(120),
    cod_concelho          CHAR(4),
    estado_elegibilidade  VARCHAR(13),
    data_registo          DATE,
    created_at            TIMESTAMP,
    updated_at            TIMESTAMP,
    _extraido_em          TIMESTAMP    NOT NULL
);

CREATE TABLE bronze.sgdd_sessoes_colheita (
    id_sessao             INTEGER,
    id_posto              INTEGER,
    data_sessao           DATE,
    hora_inicio           TIME,
    hora_fim              TIME,
    estado                VARCHAR(9),
    _extraido_em          TIMESTAMP    NOT NULL
);

CREATE TABLE bronze.sgdd_atendimentos (
    id_atendimento        BIGINT,
    id_sessao             INTEGER,
    id_dador              INTEGER,
    data_hora_chegada     TIMESTAMP,
    resultado             VARCHAR(10),
    created_at            TIMESTAMP,
    updated_at            TIMESTAMP,
    _extraido_em          TIMESTAMP    NOT NULL
);

CREATE TABLE bronze.sgdd_triagens (
    id_triagem            BIGINT,
    id_atendimento        BIGINT,
    data_hora_triagem     TIMESTAMP,
    cod_medico            VARCHAR(6),
    peso_kg               NUMERIC(5,1),
    hemoglobina_g_dl      NUMERIC(4,1),
    tensao_sistolica      SMALLINT,
    tensao_diastolica     SMALLINT,
    apto                  BOOLEAN,
    motivo_inaptidao      VARCHAR(60),
    _extraido_em          TIMESTAMP    NOT NULL
);

CREATE TABLE bronze.sgdd_suspensoes (
    id_suspensao          INTEGER,
    id_dador              INTEGER,
    id_atendimento        BIGINT,
    tipo                  VARCHAR(10),
    motivo                VARCHAR(60),
    data_inicio           DATE,
    data_fim              DATE,
    created_at            TIMESTAMP,
    _extraido_em          TIMESTAMP    NOT NULL
);

CREATE TABLE bronze.sgdd_dadivas (
    id_dadiva             BIGINT,
    num_dadiva            VARCHAR(12),
    id_atendimento        BIGINT,
    data_hora_inicio      TIMESTAMP,
    duracao_min           NUMERIC(4,1),
    volume_ml             SMALLINT,
    completa              BOOLEAN,
    created_at            TIMESTAMP,
    _extraido_em          TIMESTAMP    NOT NULL
);


-- ============================================================
-- SIL · Laboratório (Postgres)
-- ============================================================

CREATE TABLE bronze.sil_componentes (
    cod_componente           VARCHAR(4),
    descricao                VARCHAR(60),
    validade_dias            SMALLINT,
    temperatura_conservacao  VARCHAR(30),
    _extraido_em             TIMESTAMP    NOT NULL
);

CREATE TABLE bronze.sil_rececoes (
    id_rececao            BIGINT,
    num_dadiva            VARCHAR(12),
    data_hora_rececao     TIMESTAMP,
    volume_ml             SMALLINT,
    conforme              BOOLEAN,
    observacoes           VARCHAR(120),
    _extraido_em          TIMESTAMP    NOT NULL
);

CREATE TABLE bronze.sil_analises (
    id_analise            BIGINT,
    num_dadiva            VARCHAR(12),
    tipo_teste            VARCHAR(8),
    resultado             VARCHAR(10),
    data_hora_resultado   TIMESTAMP,
    cod_tecnico           VARCHAR(6),
    _extraido_em          TIMESTAMP    NOT NULL
);

CREATE TABLE bronze.sil_unidades (
    id_unidade            BIGINT,
    cod_unidade           VARCHAR(16),
    cod_componente        VARCHAR(4),
    num_dadiva            VARCHAR(12),
    grupo_sanguineo       VARCHAR(6),      -- formato do laboratório: 'A POS', 'O NEG'
    volume_ml             SMALLINT,
    data_colheita         DATE,
    data_producao         TIMESTAMP,
    data_validade         DATE,
    estado                VARCHAR(10),
    motivo_rejeicao       VARCHAR(60),
    data_liberacao        TIMESTAMP,
    updated_at            TIMESTAMP,
    _extraido_em          TIMESTAMP    NOT NULL
);

CREATE TABLE bronze.sil_pool_plaquetas (
    cod_unidade           VARCHAR(16),
    num_dadiva            VARCHAR(12),
    _extraido_em          TIMESTAMP    NOT NULL
);


-- ============================================================
-- SGI · Inventário (Postgres)
-- ============================================================

CREATE TABLE bronze.sgi_centros (
    id_centro             INTEGER,
    nome                  VARCHAR(60),
    concelho              VARCHAR(60),
    capacidade            INTEGER,
    _extraido_em          TIMESTAMP    NOT NULL
);

CREATE TABLE bronze.sgi_unidades (
    cod_unidade           VARCHAR(16),
    cod_componente        VARCHAR(4),
    grupo_sanguineo       VARCHAR(3),      -- formato do inventário: 'A+', 'O-'
    data_validade         DATE,
    id_centro             INTEGER,
    data_entrada          TIMESTAMP,
    estado_atual          VARCHAR(17),
    updated_at            TIMESTAMP,
    _extraido_em          TIMESTAMP    NOT NULL
);

CREATE TABLE bronze.sgi_expedicoes (
    id_expedicao          INTEGER,
    cod_hospital          VARCHAR(4),
    num_pedido            INTEGER,
    id_centro             INTEGER,
    data_hora_expedicao   TIMESTAMP,
    _extraido_em          TIMESTAMP    NOT NULL
);

CREATE TABLE bronze.sgi_expedicao_unidades (
    id_expedicao          INTEGER,
    cod_unidade           VARCHAR(16),
    id_linha_pedido       INTEGER,
    _extraido_em          TIMESTAMP    NOT NULL
);

CREATE TABLE bronze.sgi_movimentos (
    id_movimento          BIGINT,
    cod_unidade           VARCHAR(16),
    tipo_movimento        VARCHAR(15),
    data_hora             TIMESTAMP,
    id_centro             INTEGER,
    id_expedicao          INTEGER,
    motivo                VARCHAR(60),
    _extraido_em          TIMESTAMP    NOT NULL
);


-- ============================================================
-- SGPH · Pedidos Hospitalares (MySQL na origem)
-- ============================================================

CREATE TABLE bronze.sgph_localidades (
    id_localidade         INTEGER,
    concelho              VARCHAR(60),     -- maiúsculas sem acentos, como vem da fonte
    distrito              VARCHAR(30),
    _extraido_em          TIMESTAMP    NOT NULL
);

CREATE TABLE bronze.sgph_hospitais (
    cod_hospital          VARCHAR(4),
    nome                  VARCHAR(80),
    tipo                  VARCHAR(10),
    id_localidade         INTEGER,
    ativo                 SMALLINT,        -- 0/1 como na fonte (TINYINT(1) no MySQL)
    created_at            TIMESTAMP,
    updated_at            TIMESTAMP,
    _extraido_em          TIMESTAMP    NOT NULL
);

CREATE TABLE bronze.sgph_pedidos (
    num_pedido            INTEGER,
    cod_hospital          VARCHAR(4),
    data_hora_pedido      TIMESTAMP,
    urgencia              SMALLINT,        -- 1 rotina, 2 urgente, 3 emergente
    estado                VARCHAR(14),
    observacoes           VARCHAR(120),
    created_at            TIMESTAMP,
    updated_at            TIMESTAMP,
    _extraido_em          TIMESTAMP    NOT NULL
);

CREATE TABLE bronze.sgph_linhas_pedido (
    id_linha              INTEGER,
    num_pedido            INTEGER,
    num_linha             SMALLINT,
    produto               VARCHAR(3),      -- 'CE', 'PFC', 'CP', como vem da fonte
    grupo                 VARCHAR(3),
    quantidade            SMALLINT,
    estado_linha          VARCHAR(14),
    _extraido_em          TIMESTAMP    NOT NULL
);
