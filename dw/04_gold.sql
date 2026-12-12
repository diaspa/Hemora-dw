-- Correr com:
--   docker compose exec dw psql -U shut -d dw -f /docker-entrypoint-initdb.d/04_gold.sql

DROP TABLE IF EXISTS gold.fact_cobertura_mensal CASCADE;
DROP TABLE IF EXISTS gold.fact_pedido CASCADE;
DROP TABLE IF EXISTS gold.fact_stock_diario CASCADE;
DROP TABLE IF EXISTS gold.fact_produto CASCADE;
DROP TABLE IF EXISTS gold.fact_atendimento CASCADE;
DROP TABLE IF EXISTS gold.dim_estado_entrega CASCADE;
DROP TABLE IF EXISTS gold.dim_analise_resultado CASCADE;
DROP TABLE IF EXISTS gold.dim_triagem CASCADE;
DROP TABLE IF EXISTS gold.dim_dador CASCADE;
DROP TABLE IF EXISTS gold.dim_ponto_recolha CASCADE;
DROP TABLE IF EXISTS gold.dim_local CASCADE;
DROP TABLE IF EXISTS gold.dim_tipo_produto CASCADE;
DROP TABLE IF EXISTS gold.dim_grupo_sanguineo CASCADE;
DROP TABLE IF EXISTS gold.dim_data CASCADE;


-- ============================================================
-- Dimensoes
-- ============================================================

-- Calendario. Nao vem da Silver: e gerado. A linha -1 serve para os pedidos
-- que ainda nao foram entregues.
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

INSERT INTO gold.dim_data
VALUES (-1, '9999-12-31', 0, 'Ainda não entregue', 0, 'Ainda não entregue', 9999, FALSE);


-- Grupo sanguineo. Fixa. A Silver ja usa este formato nas quatro fontes.
CREATE TABLE gold.dim_grupo_sanguineo (
    sk_grupo_sanguineo  INT PRIMARY KEY,
    grupo               VARCHAR(3) NOT NULL UNIQUE
);

INSERT INTO gold.dim_grupo_sanguineo
VALUES (1,'O+'), (2,'O-'), (3,'A+'), (4,'A-'),
       (5,'B+'), (6,'B-'), (7,'AB+'), (8,'AB-');


-- Tipo de produto. Vem dos componentes do laboratorio.
-- Os tres sao componentes; sangue total nao chega a ser produto.
CREATE TABLE gold.dim_tipo_produto (
    sk_tipo_produto  INT PRIMARY KEY,
    cod_componente   VARCHAR(4) NOT NULL UNIQUE,
    tipo_produto     VARCHAR(30) NOT NULL,
    categoria        VARCHAR(15) NOT NULL
);

INSERT INTO gold.dim_tipo_produto
VALUES (1, 'GV',   'Glóbulos vermelhos', 'componente'),
       (2, 'PLAS', 'Plasma',             'componente'),
       (3, 'PLQ',  'Plaquetas',          'componente');


-- Local. Junta os centros de armazenamento e os hospitais.
CREATE TABLE gold.dim_local (
    sk_local    INT PRIMARY KEY,
    nome        VARCHAR(100) NOT NULL UNIQUE,
    tipo_local  VARCHAR(15) NOT NULL,
    localidade  VARCHAR(100) NOT NULL
);

INSERT INTO gold.dim_local
SELECT row_number() OVER (ORDER BY tipo_local, nome), nome, tipo_local, localidade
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
    localidade        VARCHAR(100) NOT NULL
);

INSERT INTO gold.dim_ponto_recolha
SELECT p.id_posto,
       p.nome,
       CASE p.tipo WHEN 'FIXO' THEN 'fixo' ELSE 'móvel' END,
       c.nome
FROM silver.sgdd_postos_colheita p
JOIN silver.sgdd_concelhos c ON c.cod_concelho = p.cod_concelho;


-- Dador, com historico (SCD2). A chave e o proprio id_dador, que comeca em
-- 100001, por isso nao choca com a linha 0 "Desconhecido".
-- Enquanto a Silver nao guardar versoes, cada dador entra com uma linha aberta.
CREATE TABLE gold.dim_dador (
    sk_dador         INT PRIMARY KEY,
    cod_dador        VARCHAR(20) NOT NULL,
    data_nascimento  DATE,
    localidade       VARCHAR(100),
    data_inicio      DATE NOT NULL,
    data_fim         DATE
);

INSERT INTO gold.dim_dador
VALUES (0, 'DESCONHECIDO', NULL, 'Desconhecido', '1900-01-01', NULL);

INSERT INTO gold.dim_dador
SELECT d.id_dador,
       d.id_dador::text,
       d.data_nascimento,
       c.nome,
       d.data_registo,
       NULL
FROM silver.sgdd_dadores d
LEFT JOIN silver.sgdd_concelhos c ON c.cod_concelho = d.cod_concelho
WHERE d._valido_ate IS NULL;   -- so a versao atual


-- Triagem (dimensao junk): uma linha por combinacao de resultado e motivo.
-- A coluna tipo fica 'desconhecido': nenhuma das quatro fontes diz se o
-- atendimento foi agendado ou espontaneo, e nao se inventam valores.
CREATE TABLE gold.dim_triagem (
    sk_triagem       INT PRIMARY KEY,
    resultado        VARCHAR(10) NOT NULL,
    motivo_nao_apto  VARCHAR(100),
    tipo             VARCHAR(15) NOT NULL
);

INSERT INTO gold.dim_triagem
SELECT row_number() OVER (ORDER BY resultado, motivo_nao_apto),
       resultado, motivo_nao_apto, 'desconhecido'
FROM (
    SELECT DISTINCT
           CASE WHEN apto THEN 'apto' ELSE 'não apto' END AS resultado,
           motivo_inaptidao AS motivo_nao_apto
    FROM silver.sgdd_triagens
) AS combinacoes;


-- Resultado da analise (dimensao junk). O terceiro estado, quarentena,
-- entra como valor proprio: sao sacos ainda por decidir, nao se deitam fora.
CREATE TABLE gold.dim_analise_resultado (
    sk_analise_resultado  INT PRIMARY KEY,
    resultado             VARCHAR(10) NOT NULL,
    motivo_rejeicao       VARCHAR(100)
);

INSERT INTO gold.dim_analise_resultado
SELECT row_number() OVER (ORDER BY resultado, motivo_rejeicao),
       resultado, motivo_rejeicao
FROM (
    SELECT DISTINCT
           CASE estado WHEN 'LIBERADA'   THEN 'aprovado'
                       WHEN 'REJEITADA'  THEN 'rejeitado'
                       ELSE 'quarentena'
           END AS resultado,
           motivo_rejeicao
    FROM silver.sil_unidades
) AS combinacoes;


-- Estado da entrega. Fixa.
CREATE TABLE gold.dim_estado_entrega (
    sk_estado_entrega  INT PRIMARY KEY,
    estado             VARCHAR(15) NOT NULL
);

INSERT INTO gold.dim_estado_entrega
VALUES (1, 'por entregar'), (2, 'entregue'), (3, 'cancelada');


-- ============================================================
-- Star 1: Atendimentos
-- ============================================================
-- Grao: um atendimento de um dador num ponto de recolha, num dia,
-- com ou sem dadiva.

CREATE TABLE gold.fact_atendimento (
    sk_data             INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_dador            INT NOT NULL REFERENCES gold.dim_dador (sk_dador),
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_ponto_recolha    INT NOT NULL REFERENCES gold.dim_ponto_recolha (sk_ponto_recolha),
    sk_triagem          INT NOT NULL REFERENCES gold.dim_triagem (sk_triagem),
    num_atendimento     VARCHAR(20) NOT NULL UNIQUE,
    qtd_atendimentos    INT NOT NULL DEFAULT 1,
    dadiva_efetuada     INT NOT NULL CHECK (dadiva_efetuada IN (0, 1))
);

INSERT INTO gold.fact_atendimento
SELECT to_char(a.data_hora_chegada, 'YYYYMMDD')::int,
       coalesce(d.id_dador, 0),
       g.sk_grupo_sanguineo,
       s.id_posto,
       dt.sk_triagem,
       a.id_atendimento::text,
       1,
       CASE WHEN EXISTS (SELECT 1 FROM silver.sgdd_dadivas v
                         WHERE v.id_atendimento = a.id_atendimento)
            THEN 1 ELSE 0 END
FROM silver.sgdd_atendimentos a
JOIN silver.sgdd_sessoes_colheita s ON s.id_sessao = a.id_sessao
JOIN silver.sgdd_dadores d          ON d.id_dador = a.id_dador AND d._valido_ate IS NULL
JOIN gold.dim_grupo_sanguineo g     ON g.grupo = d.grupo_sanguineo
JOIN silver.sgdd_triagens t         ON t.id_atendimento = a.id_atendimento
JOIN gold.dim_triagem dt
     ON dt.resultado = CASE WHEN t.apto THEN 'apto' ELSE 'não apto' END
    AND dt.motivo_nao_apto IS NOT DISTINCT FROM t.motivo_inaptidao;


-- ============================================================
-- Star 2: Produtos
-- ============================================================
-- Grao: um saco produzido pelo laboratorio.

CREATE TABLE gold.fact_produto (
    sk_data               INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_validade      INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_tipo_produto       INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo    INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_analise_resultado  INT NOT NULL REFERENCES gold.dim_analise_resultado (sk_analise_resultado),
    cod_saco              VARCHAR(20) NOT NULL UNIQUE,
    cod_dadiva            VARCHAR(20) NOT NULL,
    qtd_sacos             INT NOT NULL DEFAULT 1,
    saco_rejeitado        INT NOT NULL CHECK (saco_rejeitado IN (0, 1))
);

INSERT INTO gold.fact_produto
SELECT to_char(u.data_producao, 'YYYYMMDD')::int,
       to_char(u.data_validade, 'YYYYMMDD')::int,
       tp.sk_tipo_produto,
       g.sk_grupo_sanguineo,
       ar.sk_analise_resultado,
       u.cod_unidade,
       coalesce(u.num_dadiva, 'POOL'),   -- as pools de plaquetas vem de 4 dadivas: ver silver.sil_pool_plaquetas
       1,
       CASE WHEN u.estado = 'REJEITADA' THEN 1 ELSE 0 END
FROM silver.sil_unidades u
JOIN gold.dim_tipo_produto tp   ON tp.cod_componente = u.cod_componente
JOIN gold.dim_grupo_sanguineo g ON g.grupo = u.grupo_sanguineo
JOIN gold.dim_analise_resultado ar
     ON ar.resultado = CASE u.estado WHEN 'LIBERADA'  THEN 'aprovado'
                                     WHEN 'REJEITADA' THEN 'rejeitado'
                                     ELSE 'quarentena' END
    AND ar.motivo_rejeicao IS NOT DISTINCT FROM u.motivo_rejeicao
WHERE u._valido_ate IS NULL;   -- so a versao atual


-- ============================================================
-- Star 3: Stock diario
-- ============================================================
-- Grao: uma fotografia ao stock por dia, validade, produto, grupo e local.
-- Nao existe stock por dia em nenhuma fonte: constroi-se a partir dos
-- movimentos. Uma unidade conta no stock de um dia se ja entrou e ainda
-- nao saiu nesse dia.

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
    WHERE u._valido_ate IS NULL   -- so a versao atual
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
SELECT to_char(s.dia, 'YYYYMMDD')::int,
       to_char(s.data_validade, 'YYYYMMDD')::int,
       tp.sk_tipo_produto,
       g.sk_grupo_sanguineo,
       l.sk_local,
       s.sacos,
       coalesce(x.expedidos, 0),
       coalesce(x.expirados, 0)
FROM stock s
JOIN gold.dim_tipo_produto tp   ON tp.cod_componente = s.cod_componente
JOIN gold.dim_grupo_sanguineo g ON g.grupo = s.grupo_sanguineo
JOIN gold.dim_local l           ON l.nome = s.centro
LEFT JOIN saidas_do_dia x ON x.dia = s.dia
                         AND x.data_validade = s.data_validade
                         AND x.cod_componente = s.cod_componente
                         AND x.grupo_sanguineo = s.grupo_sanguineo
                         AND x.centro = s.centro;


-- ============================================================
-- Star 4: Pedidos
-- ============================================================
-- Grao: uma entrega de uma linha de pedido. Uma linha sem entrega aparece
-- na mesma, com a data -1 "Ainda nao entregue" e zero entregues.

CREATE TABLE gold.fact_pedido (
    sk_data_pedido      INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_data_entrega     INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_tipo_produto     INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sk_local            INT NOT NULL REFERENCES gold.dim_local (sk_local),
    sk_estado_entrega   INT NOT NULL REFERENCES gold.dim_estado_entrega (sk_estado_entrega),
    num_pedido          VARCHAR(20) NOT NULL,
    num_entrega         INT NOT NULL,
    qtd_pedida          INT NOT NULL CHECK (qtd_pedida >= 0),
    qtd_a_entregar      INT NOT NULL CHECK (qtd_a_entregar >= 0),
    qtd_entregue        INT NOT NULL DEFAULT 0 CHECK (qtd_entregue >= 0),
    PRIMARY KEY (num_pedido, sk_tipo_produto, sk_grupo_sanguineo, num_entrega)
);

INSERT INTO gold.fact_pedido
WITH entregas AS (
    SELECT eu.id_linha_pedido,
           e.data_hora_expedicao::date AS dia,
           count(*) AS entregues,
           row_number() OVER (PARTITION BY eu.id_linha_pedido
                              ORDER BY e.data_hora_expedicao) AS num_entrega
    FROM silver.sgi_expedicao_unidades eu
    JOIN silver.sgi_expedicoes e ON e.id_expedicao = eu.id_expedicao
    GROUP BY eu.id_linha_pedido, e.data_hora_expedicao
),
linhas AS (
    SELECT lp.id_linha, lp.num_pedido, lp.cod_componente, lp.grupo_sanguineo,
           lp.quantidade, lp.estado_linha,
           p.data_hora_pedido, p.cod_hospital
    FROM silver.sgph_linhas_pedido lp
    JOIN silver.sgph_pedidos p ON p.num_pedido = lp.num_pedido AND p._valido_ate IS NULL
    WHERE lp._valido_ate IS NULL   -- so a versao atual
)
SELECT to_char(l.data_hora_pedido, 'YYYYMMDD')::int,
       coalesce(to_char(en.dia, 'YYYYMMDD')::int, -1),
       tp.sk_tipo_produto,
       g.sk_grupo_sanguineo,
       dl.sk_local,
       CASE l.estado_linha WHEN 'SATISFEITA' THEN 2
                           WHEN 'CANCELADA'  THEN 3
                           WHEN 'NAO_SATISFEITA' THEN 3
                           ELSE 1 END,
       l.num_pedido::text,
       coalesce(en.num_entrega, 1),
       CASE WHEN coalesce(en.num_entrega, 1) = 1 THEN l.quantidade ELSE 0 END,
       greatest(l.quantidade - coalesce(sum(en.entregues) OVER (
           PARTITION BY l.id_linha ORDER BY en.num_entrega), 0), 0),
       coalesce(en.entregues, 0)
FROM linhas l
LEFT JOIN entregas en           ON en.id_linha_pedido = l.id_linha
JOIN gold.dim_tipo_produto tp   ON tp.cod_componente = l.cod_componente
JOIN gold.dim_grupo_sanguineo g ON g.grupo = l.grupo_sanguineo
JOIN silver.sgph_hospitais h    ON h.cod_hospital = l.cod_hospital
JOIN gold.dim_local dl          ON dl.nome = h.nome;


-- ============================================================
-- Star 5: Cobertura mensal
-- ============================================================
-- Grao: um mes, por produto e grupo. Agregado: nao le a Silver,
-- resume os factos dos produtos e dos pedidos.

CREATE TABLE gold.fact_cobertura_mensal (
    sk_data             INT NOT NULL REFERENCES gold.dim_data (sk_data),
    sk_tipo_produto     INT NOT NULL REFERENCES gold.dim_tipo_produto (sk_tipo_produto),
    sk_grupo_sanguineo  INT NOT NULL REFERENCES gold.dim_grupo_sanguineo (sk_grupo_sanguineo),
    sacos_aprovados     INT NOT NULL DEFAULT 0 CHECK (sacos_aprovados >= 0),
    sacos_rejeitados    INT NOT NULL DEFAULT 0 CHECK (sacos_rejeitados >= 0),
    qtd_pedida          INT NOT NULL DEFAULT 0 CHECK (qtd_pedida >= 0),
    PRIMARY KEY (sk_data, sk_tipo_produto, sk_grupo_sanguineo)
);

INSERT INTO gold.fact_cobertura_mensal
WITH produzidos AS (
    SELECT (sk_data / 100) * 100 + 1 AS sk_mes, sk_tipo_produto, sk_grupo_sanguineo,
           count(*) FILTER (WHERE saco_rejeitado = 0) AS aprovados,
           count(*) FILTER (WHERE saco_rejeitado = 1) AS rejeitados
    FROM gold.fact_produto
    GROUP BY 1, 2, 3
),
pedidos AS (
    SELECT (sk_data_pedido / 100) * 100 + 1 AS sk_mes, sk_tipo_produto, sk_grupo_sanguineo,
           sum(qtd_pedida) AS pedida
    FROM gold.fact_pedido
    GROUP BY 1, 2, 3
)
SELECT coalesce(pr.sk_mes, pe.sk_mes),
       coalesce(pr.sk_tipo_produto, pe.sk_tipo_produto),
       coalesce(pr.sk_grupo_sanguineo, pe.sk_grupo_sanguineo),
       coalesce(pr.aprovados, 0),
       coalesce(pr.rejeitados, 0),
       coalesce(pe.pedida, 0)
FROM produzidos pr
FULL OUTER JOIN pedidos pe ON pe.sk_mes = pr.sk_mes
                          AND pe.sk_tipo_produto = pr.sk_tipo_produto
                          AND pe.sk_grupo_sanguineo = pr.sk_grupo_sanguineo;
