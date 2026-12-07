-- Sistema de Gestão de Pedidos Hospitalares (SGPH) · MySQL · base sgph
-- Os hospitais pedem componentes por grupo e quantidade. O que é expedido fica no inventário.
-- Convenções diferentes das outras fontes, de propósito: produtos 'CE'/'PFC'/'CP', urgência 1-3,
-- verdadeiro/falso como 0/1 e concelhos em maiúsculas sem acentos.

CREATE TABLE localidades (
    id_localidade  INT          AUTO_INCREMENT PRIMARY KEY,
    concelho       VARCHAR(60)  NOT NULL,
    distrito       VARCHAR(30)  NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE hospitais (
    cod_hospital   VARCHAR(4)   PRIMARY KEY,
    nome           VARCHAR(80)  NOT NULL,
    tipo           VARCHAR(10)  NOT NULL,          -- 'CENTRAL', 'DISTRITAL', 'PRIVADO'
    id_localidade  INT          NOT NULL,
    ativo          TINYINT(1)   NOT NULL DEFAULT 1,
    created_at     DATETIME     NOT NULL,
    updated_at     DATETIME     NOT NULL,
    CONSTRAINT fk_hospital_localidade FOREIGN KEY (id_localidade) REFERENCES localidades (id_localidade)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE pedidos (
    num_pedido        INT          AUTO_INCREMENT PRIMARY KEY,
    cod_hospital      VARCHAR(4)   NOT NULL,
    data_hora_pedido  DATETIME     NOT NULL,
    urgencia          TINYINT      NOT NULL,       -- 1 rotina, 2 urgente, 3 emergente
    estado            VARCHAR(14)  NOT NULL,       -- 'PENDENTE', 'SATISFEITO', 'PARCIAL', 'NAO_SATISFEITO', 'CANCELADO'
    observacoes       VARCHAR(120) NULL,
    created_at        DATETIME     NOT NULL,
    updated_at        DATETIME     NOT NULL,
    CONSTRAINT fk_pedido_hospital FOREIGN KEY (cod_hospital) REFERENCES hospitais (cod_hospital),
    INDEX ix_pedidos_data (data_hora_pedido)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE linhas_pedido (
    id_linha      INT          AUTO_INCREMENT PRIMARY KEY,
    num_pedido    INT          NOT NULL,
    num_linha     TINYINT      NOT NULL,
    produto       VARCHAR(3)   NOT NULL,           -- 'CE' concentrado eritrocitário, 'PFC' plasma, 'CP' plaquetas
    grupo         VARCHAR(3)   NOT NULL,           -- 'A+', 'O-'
    quantidade    SMALLINT     NOT NULL,
    estado_linha  VARCHAR(14)  NOT NULL,           -- 'PENDENTE', 'SATISFEITA', 'PARCIAL', 'NAO_SATISFEITA', 'CANCELADA'
    CONSTRAINT fk_linha_pedido FOREIGN KEY (num_pedido) REFERENCES pedidos (num_pedido),
    UNIQUE KEY uq_linha (num_pedido, num_linha)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
