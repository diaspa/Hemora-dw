-- Star 1: Atendimentos — tabelas Gold (SQL Server)
-- PROPOSTA

CREATE TABLE dim_data (
  sk_data      INT PRIMARY KEY,      -- AAAAMMDD
  data         DATE NOT NULL,
  dia          INT NOT NULL,
  dia_semana   VARCHAR(20) NOT NULL,
  mes          VARCHAR(20) NOT NULL,
  ano          INT NOT NULL,
  fim_semana   BIT NOT NULL
);

CREATE TABLE dim_dador (
  sk_dador         INT PRIMARY KEY,  -- 0 = Desconhecido
  cod_dador        VARCHAR(20) NOT NULL,
  data_nascimento  DATE,
  localidade       VARCHAR(100),
  data_inicio      DATE NOT NULL,
  data_fim         DATE              -- vazia na versão atual
);

CREATE TABLE dim_grupo_sanguineo (
  sk_grupo_sanguineo  INT PRIMARY KEY,
  grupo               VARCHAR(3) NOT NULL
);

CREATE TABLE dim_ponto_recolha (
  sk_ponto_recolha  INT PRIMARY KEY,
  nome              VARCHAR(100) NOT NULL,
  tipo              VARCHAR(10) NOT NULL,
  localidade        VARCHAR(100) NOT NULL
);

CREATE TABLE dim_triagem (
  sk_triagem       INT PRIMARY KEY,
  resultado        VARCHAR(10) NOT NULL,
  motivo_nao_apto  VARCHAR(100),
  tipo             VARCHAR(15) NOT NULL
);

CREATE TABLE fact_atendimento (
  sk_data             INT NOT NULL REFERENCES dim_data(sk_data),
  sk_dador            INT NOT NULL REFERENCES dim_dador(sk_dador),
  sk_grupo_sanguineo  INT NOT NULL REFERENCES dim_grupo_sanguineo(sk_grupo_sanguineo),
  sk_ponto_recolha    INT NOT NULL REFERENCES dim_ponto_recolha(sk_ponto_recolha),
  sk_triagem          INT NOT NULL REFERENCES dim_triagem(sk_triagem),
  num_atendimento     VARCHAR(20) NOT NULL UNIQUE,  -- evita duplicados
  qtd_atendimentos    INT NOT NULL DEFAULT 1,
  dadiva_efetuada     INT NOT NULL CHECK (dadiva_efetuada IN (0, 1))
);

-- Linha "Desconhecido" da dim_dador
INSERT INTO dim_dador (sk_dador, cod_dador, data_nascimento, localidade, data_inicio, data_fim)
VALUES (0, 'DESCONHECIDO', NULL, 'Desconhecido', '1900-01-01', NULL);
