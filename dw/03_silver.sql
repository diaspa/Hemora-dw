-- Precisa da extensao unaccent, que tira os acentos.
CREATE EXTENSION IF NOT EXISTS unaccent;

-- ============================================================
-- Camada SILVER
-- ============================================================

-- SGDD atendimentos: sem erros
DROP TABLE IF EXISTS silver.sgdd_atendimentos CASCADE;

CREATE TABLE silver.sgdd_atendimentos AS
SELECT id_atendimento,
       id_sessao,
       id_dador,
       data_hora_chegada,
       resultado,
       created_at,
       updated_at
FROM bronze.sgdd_atendimentos
WHERE _extraido_em = (SELECT max(_extraido_em) FROM bronze.sgdd_atendimentos);


-- SGDD concelhos: juntada a chave de ligacao as outras fontes
DROP TABLE IF EXISTS silver.sgdd_concelhos CASCADE;

CREATE TABLE silver.sgdd_concelhos AS
SELECT cod_concelho,
       trim(nome)     AS nome,
       trim(distrito) AS distrito,
       trim(regiao)   AS regiao,
       upper(unaccent(trim(nome))) AS concelho_chave
FROM bronze.sgdd_concelhos
WHERE _extraido_em = (SELECT max(_extraido_em) FROM bronze.sgdd_concelhos);


-- SGDD postos de colheita: espacos arrumados
DROP TABLE IF EXISTS silver.sgdd_postos_colheita CASCADE;

CREATE TABLE silver.sgdd_postos_colheita AS
SELECT id_posto,
       replace(trim(nome), '  ', ' ') AS nome,
       trim(tipo)                     AS tipo,
       nullif(replace(trim(morada), '  ', ' '), '') AS morada,
       cod_concelho,
       ativo,
       created_at
FROM bronze.sgdd_postos_colheita
WHERE _extraido_em = (SELECT max(_extraido_em) FROM bronze.sgdd_postos_colheita);


-- SGDD dadores: limpeza + historico. Mudam morada, telefone e estado.
DROP TABLE IF EXISTS silver.sgdd_dadores CASCADE;

CREATE TABLE silver.sgdd_dadores AS
WITH limpo AS (
    SELECT id_dador,
           initcap(replace(trim(nome), '  ', ' ')) AS nome,
           data_nascimento,
           upper(trim(sexo))                 AS sexo,
           trim(grupo_abo) || trim(fator_rh) AS grupo_sanguineo,
           nullif(trim(nif), '')             AS nif,
           nullif(replace(replace(telefone, '+351', ''), ' ', ''), '') AS telefone,
           lower(nullif(trim(email), ''))    AS email,
           nullif(replace(trim(morada), '  ', ' '), '') AS morada,
           cod_concelho,
           trim(estado_elegibilidade)        AS estado_elegibilidade,
           data_registo,
           created_at,
           updated_at,
           _extraido_em
    FROM bronze.sgdd_dadores
),
-- impressao digital da linha: so as colunas de negocio, ja limpas
com_hash AS (
    SELECT l.*,
           md5(concat_ws('|',
               coalesce(nome, '<NULL>'),
               coalesce(data_nascimento::text, '<NULL>'),
               coalesce(sexo, '<NULL>'),
               coalesce(grupo_sanguineo, '<NULL>'),
               coalesce(nif, '<NULL>'),
               coalesce(telefone, '<NULL>'),
               coalesce(email, '<NULL>'),
               coalesce(morada, '<NULL>'),
               coalesce(cod_concelho, '<NULL>'),
               coalesce(estado_elegibilidade, '<NULL>'),
               coalesce(data_registo::text, '<NULL>'))) AS _hash
    FROM limpo l
),
-- compara com a fotografia anterior da mesma chave
comparado AS (
    SELECT c.*,
           lag(_hash) OVER (PARTITION BY id_dador ORDER BY _extraido_em) AS _hash_anterior
    FROM com_hash c
),
-- so fica uma linha quando a impressao mudou
versoes AS (
    SELECT * FROM comparado
    WHERE _hash_anterior IS NULL OR _hash_anterior <> _hash
),
-- ultima fotografia em que cada chave apareceu, e a fotografia mais recente de todas
ultima AS (
    SELECT id_dador, max(_extraido_em) AS vista_ate FROM com_hash GROUP BY 1
),
agora AS (
    SELECT max(_extraido_em) AS actual FROM bronze.sgdd_dadores
),
fechado AS (
    SELECT v.*,
           lead(v._extraido_em) OVER (PARTITION BY v.id_dador ORDER BY v._extraido_em) AS _proxima,
           u.vista_ate, a.actual
    FROM versoes v
    JOIN ultima u ON u.id_dador = v.id_dador
    CROSS JOIN agora a
)
SELECT row_number() OVER (ORDER BY id_dador, _extraido_em) AS sk_versao,
       id_dador, nome, data_nascimento, sexo, grupo_sanguineo, nif, telefone,
       email, morada, cod_concelho, estado_elegibilidade, data_registo,
       created_at, updated_at,
       _hash,
       _extraido_em AS _valido_de,
       coalesce(_proxima, CASE WHEN vista_ate < actual THEN actual END) AS _valido_ate,
       CASE WHEN _hash_anterior IS NULL THEN 'I' ELSE 'U' END::char(1)  AS _operacao,
       (_proxima IS NULL AND vista_ate < actual)                        AS _removido
FROM fechado;


-- SGDD sessoes de colheita: sem erros
DROP TABLE IF EXISTS silver.sgdd_sessoes_colheita CASCADE;

CREATE TABLE silver.sgdd_sessoes_colheita AS
SELECT id_sessao,
       id_posto,
       data_sessao,
       hora_inicio,
       hora_fim,
       trim(estado) AS estado
FROM bronze.sgdd_sessoes_colheita
WHERE _extraido_em = (SELECT max(_extraido_em) FROM bronze.sgdd_sessoes_colheita);


-- SGDD triagens: peso em falta fica nulo
DROP TABLE IF EXISTS silver.sgdd_triagens CASCADE;

CREATE TABLE silver.sgdd_triagens AS
SELECT id_triagem,
       id_atendimento,
       data_hora_triagem,
       trim(cod_medico) AS cod_medico,
       peso_kg,
       hemoglobina_g_dl,
       tensao_sistolica,
       tensao_diastolica,
       apto,
       nullif(trim(motivo_inaptidao), '') AS motivo_inaptidao
FROM bronze.sgdd_triagens
WHERE _extraido_em = (SELECT max(_extraido_em) FROM bronze.sgdd_triagens);


-- SGDD suspensoes: data_fim vazia quer dizer definitiva
DROP TABLE IF EXISTS silver.sgdd_suspensoes CASCADE;

CREATE TABLE silver.sgdd_suspensoes AS
SELECT id_suspensao,
       id_dador,
       id_atendimento,
       trim(tipo)               AS tipo,
       nullif(trim(motivo), '') AS motivo,
       data_inicio,
       data_fim,
       created_at
FROM bronze.sgdd_suspensoes
WHERE _extraido_em = (SELECT max(_extraido_em) FROM bronze.sgdd_suspensoes);


-- SGDD dadivas: num_dadiva em maiusculas, que e a chave para o laboratorio
DROP TABLE IF EXISTS silver.sgdd_dadivas CASCADE;

CREATE TABLE silver.sgdd_dadivas AS
SELECT id_dadiva,
       upper(trim(num_dadiva)) AS num_dadiva,
       id_atendimento,
       data_hora_inicio,
       duracao_min,
       volume_ml,
       completa,
       created_at
FROM bronze.sgdd_dadivas
WHERE _extraido_em = (SELECT max(_extraido_em) FROM bronze.sgdd_dadivas);


-- SIL componentes: GV, PLAS e PLQ, o vocabulario usado pela Gold
DROP TABLE IF EXISTS silver.sil_componentes CASCADE;

CREATE TABLE silver.sil_componentes AS
SELECT trim(cod_componente)          AS cod_componente,
       trim(descricao)               AS descricao,
       validade_dias,
       trim(temperatura_conservacao) AS temperatura_conservacao
FROM bronze.sil_componentes
WHERE _extraido_em = (SELECT max(_extraido_em) FROM bronze.sil_componentes);


-- SIL rececoes: sem erros
DROP TABLE IF EXISTS silver.sil_rececoes CASCADE;

CREATE TABLE silver.sil_rececoes AS
SELECT id_rececao,
       upper(trim(num_dadiva)) AS num_dadiva,
       data_hora_rececao,
       volume_ml,
       conforme,
       nullif(trim(observacoes), '') AS observacoes
FROM bronze.sil_rececoes
WHERE _extraido_em = (SELECT max(_extraido_em) FROM bronze.sil_rececoes);


-- SIL analises: so o teste ABO_RH leva o grupo traduzido para A+
DROP TABLE IF EXISTS silver.sil_analises CASCADE;

CREATE TABLE silver.sil_analises AS
SELECT id_analise,
       upper(trim(num_dadiva)) AS num_dadiva,
       trim(tipo_teste)        AS tipo_teste,
       CASE WHEN trim(tipo_teste) = 'ABO_RH'
            THEN replace(replace(trim(resultado), ' POS', '+'), ' NEG', '-')
            ELSE trim(resultado)
       END                     AS resultado,
       data_hora_resultado,
       trim(cod_tecnico)       AS cod_tecnico
FROM bronze.sil_analises
WHERE _extraido_em = (SELECT max(_extraido_em) FROM bronze.sil_analises);


-- SIL unidades: limpeza + historico. Mudam de estado (quarentena, liberada, rejeitada).
DROP TABLE IF EXISTS silver.sil_unidades CASCADE;

CREATE TABLE silver.sil_unidades AS
WITH limpo AS (
    SELECT id_unidade,
           upper(trim(cod_unidade)) AS cod_unidade,
           trim(cod_componente)     AS cod_componente,
           upper(trim(num_dadiva))  AS num_dadiva,
           replace(replace(trim(grupo_sanguineo), ' POS', '+'), ' NEG', '-') AS grupo_sanguineo,
           volume_ml,
           data_colheita,
           data_producao,
           data_validade,
           trim(estado)                      AS estado,
           nullif(trim(motivo_rejeicao), '') AS motivo_rejeicao,
           data_liberacao,
           updated_at,
           _extraido_em
    FROM bronze.sil_unidades
),
com_hash AS (
    SELECT l.*,
           md5(concat_ws('|',
               coalesce(cod_componente, '<NULL>'),
               coalesce(num_dadiva, '<NULL>'),
               coalesce(grupo_sanguineo, '<NULL>'),
               coalesce(volume_ml::text, '<NULL>'),
               coalesce(data_colheita::text, '<NULL>'),
               coalesce(data_producao::text, '<NULL>'),
               coalesce(data_validade::text, '<NULL>'),
               coalesce(estado, '<NULL>'),
               coalesce(motivo_rejeicao, '<NULL>'),
               coalesce(data_liberacao::text, '<NULL>'))) AS _hash
    FROM limpo l
),
comparado AS (
    SELECT c.*,
           lag(_hash) OVER (PARTITION BY cod_unidade ORDER BY _extraido_em) AS _hash_anterior
    FROM com_hash c
),
versoes AS (
    SELECT * FROM comparado
    WHERE _hash_anterior IS NULL OR _hash_anterior <> _hash
),
ultima AS (
    SELECT cod_unidade, max(_extraido_em) AS vista_ate FROM com_hash GROUP BY 1
),
agora AS (
    SELECT max(_extraido_em) AS actual FROM bronze.sil_unidades
),
fechado AS (
    SELECT v.*,
           lead(v._extraido_em) OVER (PARTITION BY v.cod_unidade ORDER BY v._extraido_em) AS _proxima,
           u.vista_ate, a.actual
    FROM versoes v
    JOIN ultima u ON u.cod_unidade = v.cod_unidade
    CROSS JOIN agora a
)
SELECT row_number() OVER (ORDER BY cod_unidade, _extraido_em) AS sk_versao,
       id_unidade, cod_unidade, cod_componente, num_dadiva, grupo_sanguineo,
       volume_ml, data_colheita, data_producao, data_validade, estado,
       motivo_rejeicao, data_liberacao, updated_at,
       _hash,
       _extraido_em AS _valido_de,
       coalesce(_proxima, CASE WHEN vista_ate < actual THEN actual END) AS _valido_ate,
       CASE WHEN _hash_anterior IS NULL THEN 'I' ELSE 'U' END::char(1)  AS _operacao,
       (_proxima IS NULL AND vista_ate < actual)                        AS _removido
FROM fechado;


-- SIL pool de plaquetas: liga uma unidade as varias dadivas que a formaram
DROP TABLE IF EXISTS silver.sil_pool_plaquetas CASCADE;

CREATE TABLE silver.sil_pool_plaquetas AS
SELECT upper(trim(cod_unidade)) AS cod_unidade,
       upper(trim(num_dadiva))  AS num_dadiva
FROM bronze.sil_pool_plaquetas
WHERE _extraido_em = (SELECT max(_extraido_em) FROM bronze.sil_pool_plaquetas);


-- SGI centros: juntada a chave de ligacao as outras fontes
DROP TABLE IF EXISTS silver.sgi_centros CASCADE;

CREATE TABLE silver.sgi_centros AS
SELECT id_centro,
       replace(trim(nome), '  ', ' ') AS nome,
       trim(concelho) AS concelho,
       upper(unaccent(trim(concelho))) AS concelho_chave,
       capacidade
FROM bronze.sgi_centros
WHERE _extraido_em = (SELECT max(_extraido_em) FROM bronze.sgi_centros);


-- SGI unidades: limpeza + historico. Mudam de estado e saem do stock.
DROP TABLE IF EXISTS silver.sgi_unidades CASCADE;

CREATE TABLE silver.sgi_unidades AS
WITH limpo AS (
    SELECT upper(trim(cod_unidade)) AS cod_unidade,
           trim(cod_componente)     AS cod_componente,
           trim(grupo_sanguineo)    AS grupo_sanguineo,
           data_validade,
           id_centro,
           data_entrada,
           trim(estado_atual)       AS estado_atual,
           updated_at,
           _extraido_em
    FROM bronze.sgi_unidades
),
com_hash AS (
    SELECT l.*,
           md5(concat_ws('|',
               coalesce(cod_componente, '<NULL>'),
               coalesce(grupo_sanguineo, '<NULL>'),
               coalesce(data_validade::text, '<NULL>'),
               coalesce(id_centro::text, '<NULL>'),
               coalesce(data_entrada::text, '<NULL>'),
               coalesce(estado_atual, '<NULL>'))) AS _hash
    FROM limpo l
),
comparado AS (
    SELECT c.*,
           lag(_hash) OVER (PARTITION BY cod_unidade ORDER BY _extraido_em) AS _hash_anterior
    FROM com_hash c
),
versoes AS (
    SELECT * FROM comparado
    WHERE _hash_anterior IS NULL OR _hash_anterior <> _hash
),
ultima AS (
    SELECT cod_unidade, max(_extraido_em) AS vista_ate FROM com_hash GROUP BY 1
),
agora AS (
    SELECT max(_extraido_em) AS actual FROM bronze.sgi_unidades
),
fechado AS (
    SELECT v.*,
           lead(v._extraido_em) OVER (PARTITION BY v.cod_unidade ORDER BY v._extraido_em) AS _proxima,
           u.vista_ate, a.actual
    FROM versoes v
    JOIN ultima u ON u.cod_unidade = v.cod_unidade
    CROSS JOIN agora a
)
SELECT row_number() OVER (ORDER BY cod_unidade, _extraido_em) AS sk_versao,
       cod_unidade, cod_componente, grupo_sanguineo, data_validade, id_centro,
       data_entrada, estado_atual, updated_at,
       _hash,
       _extraido_em AS _valido_de,
       coalesce(_proxima, CASE WHEN vista_ate < actual THEN actual END) AS _valido_ate,
       CASE WHEN _hash_anterior IS NULL THEN 'I' ELSE 'U' END::char(1)  AS _operacao,
       (_proxima IS NULL AND vista_ate < actual)                        AS _removido
FROM fechado;


-- SGI expedicoes: sem erros
DROP TABLE IF EXISTS silver.sgi_expedicoes CASCADE;

CREATE TABLE silver.sgi_expedicoes AS
SELECT id_expedicao,
       upper(trim(cod_hospital)) AS cod_hospital,
       num_pedido,
       id_centro,
       data_hora_expedicao
FROM bronze.sgi_expedicoes
WHERE _extraido_em = (SELECT max(_extraido_em) FROM bronze.sgi_expedicoes);


-- SGI unidades por expedicao: sem erros
DROP TABLE IF EXISTS silver.sgi_expedicao_unidades CASCADE;

CREATE TABLE silver.sgi_expedicao_unidades AS
SELECT id_expedicao,
       upper(trim(cod_unidade)) AS cod_unidade,
       id_linha_pedido
FROM bronze.sgi_expedicao_unidades
WHERE _extraido_em = (SELECT max(_extraido_em) FROM bronze.sgi_expedicao_unidades);


-- SGI movimentos: motivo vazio fica nulo
DROP TABLE IF EXISTS silver.sgi_movimentos CASCADE;

CREATE TABLE silver.sgi_movimentos AS
SELECT id_movimento,
       upper(trim(cod_unidade)) AS cod_unidade,
       trim(tipo_movimento)     AS tipo_movimento,
       data_hora,
       id_centro,
       id_expedicao,
       nullif(trim(motivo), '') AS motivo
FROM bronze.sgi_movimentos
WHERE _extraido_em = (SELECT max(_extraido_em) FROM bronze.sgi_movimentos);


-- SGPH localidades: o concelho ja vem em maiusculas sem acentos
DROP TABLE IF EXISTS silver.sgph_localidades CASCADE;

CREATE TABLE silver.sgph_localidades AS
SELECT id_localidade,
       trim(concelho) AS concelho_chave,
       trim(distrito) AS distrito
FROM bronze.sgph_localidades
WHERE _extraido_em = (SELECT max(_extraido_em) FROM bronze.sgph_localidades);


-- SGPH hospitais: ativo passa de 0/1 para verdadeiro/falso
DROP TABLE IF EXISTS silver.sgph_hospitais CASCADE;

CREATE TABLE silver.sgph_hospitais AS
SELECT upper(trim(cod_hospital)) AS cod_hospital,
       replace(trim(nome), '  ', ' ') AS nome,
       trim(tipo)  AS tipo,
       id_localidade,
       (ativo = 1) AS ativo,
       created_at,
       updated_at
FROM bronze.sgph_hospitais
WHERE _extraido_em = (SELECT max(_extraido_em) FROM bronze.sgph_hospitais);


-- SGPH pedidos: limpeza + historico. Mudam de estado ate serem satisfeitos.
DROP TABLE IF EXISTS silver.sgph_pedidos CASCADE;

CREATE TABLE silver.sgph_pedidos AS
WITH limpo AS (
    SELECT num_pedido,
           upper(trim(cod_hospital)) AS cod_hospital,
           data_hora_pedido,
           urgencia,
           CASE urgencia WHEN 1 THEN 'ROTINA'
                         WHEN 2 THEN 'URGENTE'
                         WHEN 3 THEN 'EMERGENTE'
           END AS urgencia_desc,
           trim(estado) AS estado,
           nullif(trim(observacoes), '') AS observacoes,
           created_at,
           updated_at,
           _extraido_em
    FROM bronze.sgph_pedidos
),
com_hash AS (
    SELECT l.*,
           md5(concat_ws('|',
               coalesce(cod_hospital, '<NULL>'),
               coalesce(data_hora_pedido::text, '<NULL>'),
               coalesce(urgencia::text, '<NULL>'),
               coalesce(estado, '<NULL>'),
               coalesce(observacoes, '<NULL>'))) AS _hash
    FROM limpo l
),
comparado AS (
    SELECT c.*,
           lag(_hash) OVER (PARTITION BY num_pedido ORDER BY _extraido_em) AS _hash_anterior
    FROM com_hash c
),
versoes AS (
    SELECT * FROM comparado
    WHERE _hash_anterior IS NULL OR _hash_anterior <> _hash
),
ultima AS (
    SELECT num_pedido, max(_extraido_em) AS vista_ate FROM com_hash GROUP BY 1
),
agora AS (
    SELECT max(_extraido_em) AS actual FROM bronze.sgph_pedidos
),
fechado AS (
    SELECT v.*,
           lead(v._extraido_em) OVER (PARTITION BY v.num_pedido ORDER BY v._extraido_em) AS _proxima,
           u.vista_ate, a.actual
    FROM versoes v
    JOIN ultima u ON u.num_pedido = v.num_pedido
    CROSS JOIN agora a
)
SELECT row_number() OVER (ORDER BY num_pedido, _extraido_em) AS sk_versao,
       num_pedido, cod_hospital, data_hora_pedido, urgencia, urgencia_desc,
       estado, observacoes, created_at, updated_at,
       _hash,
       _extraido_em AS _valido_de,
       coalesce(_proxima, CASE WHEN vista_ate < actual THEN actual END) AS _valido_ate,
       CASE WHEN _hash_anterior IS NULL THEN 'I' ELSE 'U' END::char(1)  AS _operacao,
       (_proxima IS NULL AND vista_ate < actual)                        AS _removido
FROM fechado;


-- SGPH linhas de pedido: limpeza + historico. Mudam de estado com as entregas.
DROP TABLE IF EXISTS silver.sgph_linhas_pedido CASCADE;

CREATE TABLE silver.sgph_linhas_pedido AS
WITH limpo AS (
    SELECT id_linha,
           num_pedido,
           num_linha,
           trim(produto) AS produto_origem,
           CASE trim(produto) WHEN 'CE'  THEN 'GV'
                              WHEN 'PFC' THEN 'PLAS'
                              WHEN 'CP'  THEN 'PLQ'
           END AS cod_componente,
           trim(grupo)        AS grupo_sanguineo,
           quantidade,
           trim(estado_linha) AS estado_linha,
           _extraido_em
    FROM bronze.sgph_linhas_pedido
),
com_hash AS (
    SELECT l.*,
           md5(concat_ws('|',
               coalesce(num_pedido::text, '<NULL>'),
               coalesce(num_linha::text, '<NULL>'),
               coalesce(cod_componente, '<NULL>'),
               coalesce(grupo_sanguineo, '<NULL>'),
               coalesce(quantidade::text, '<NULL>'),
               coalesce(estado_linha, '<NULL>'))) AS _hash
    FROM limpo l
),
comparado AS (
    SELECT c.*,
           lag(_hash) OVER (PARTITION BY id_linha ORDER BY _extraido_em) AS _hash_anterior
    FROM com_hash c
),
versoes AS (
    SELECT * FROM comparado
    WHERE _hash_anterior IS NULL OR _hash_anterior <> _hash
),
ultima AS (
    SELECT id_linha, max(_extraido_em) AS vista_ate FROM com_hash GROUP BY 1
),
agora AS (
    SELECT max(_extraido_em) AS actual FROM bronze.sgph_linhas_pedido
),
fechado AS (
    SELECT v.*,
           lead(v._extraido_em) OVER (PARTITION BY v.id_linha ORDER BY v._extraido_em) AS _proxima,
           u.vista_ate, a.actual
    FROM versoes v
    JOIN ultima u ON u.id_linha = v.id_linha
    CROSS JOIN agora a
)
SELECT row_number() OVER (ORDER BY id_linha, _extraido_em) AS sk_versao,
       id_linha, num_pedido, num_linha, produto_origem, cod_componente,
       grupo_sanguineo, quantidade, estado_linha,
       _hash,
       _extraido_em AS _valido_de,
       coalesce(_proxima, CASE WHEN vista_ate < actual THEN actual END) AS _valido_ate,
       CASE WHEN _hash_anterior IS NULL THEN 'I' ELSE 'U' END::char(1)  AS _operacao,
       (_proxima IS NULL AND vista_ate < actual)                        AS _removido
FROM fechado;
