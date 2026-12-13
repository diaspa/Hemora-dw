# Dicionário de dados e diagramas ER das fontes

## Fonte sgdd (postgres)

```mermaid
erDiagram
    dadores ||--o{ atendimentos : "id_dador"
    sessoes_colheita ||--o{ atendimentos : "id_sessao"
    atendimentos ||--o{ dadivas : "id_atendimento"
    concelhos ||--o{ dadores : "cod_concelho"
    concelhos ||--o{ postos_colheita : "cod_concelho"
    postos_colheita ||--o{ sessoes_colheita : "id_posto"
    atendimentos ||--o{ suspensoes : "id_atendimento"
    dadores ||--o{ suspensoes : "id_dador"
    atendimentos ||--o{ triagens : "id_atendimento"
    atendimentos {
        bigint id_atendimento PK
        integer id_sessao
        integer id_dador
        timestamp_without_time_zone data_hora_chegada
        character_varying resultado
        timestamp_without_time_zone created_at
        timestamp_without_time_zone updated_at
    }
    concelhos {
        character cod_concelho PK
        character_varying nome
        character_varying distrito
        character_varying regiao
    }
    dadivas {
        bigint id_dadiva PK
        character_varying num_dadiva
        bigint id_atendimento
        timestamp_without_time_zone data_hora_inicio
        numeric duracao_min
        smallint volume_ml
        boolean completa
        timestamp_without_time_zone created_at
    }
    dadores {
        integer id_dador PK
        character_varying nome
        date data_nascimento
        character sexo
        character_varying grupo_abo
        character fator_rh
        character nif
        character_varying telefone
        character_varying email
        character_varying morada
        character cod_concelho
        character_varying estado_elegibilidade
        date data_registo
        timestamp_without_time_zone created_at
        timestamp_without_time_zone updated_at
    }
    postos_colheita {
        integer id_posto PK
        character_varying nome
        character_varying tipo
        character_varying morada
        character cod_concelho
        boolean ativo
        timestamp_without_time_zone created_at
    }
    sessoes_colheita {
        integer id_sessao PK
        integer id_posto
        date data_sessao
        time_without_time_zone hora_inicio
        time_without_time_zone hora_fim
        character_varying estado
    }
    suspensoes {
        integer id_suspensao PK
        integer id_dador
        bigint id_atendimento
        character_varying tipo
        character_varying motivo
        date data_inicio
        date data_fim
        timestamp_without_time_zone created_at
    }
    triagens {
        bigint id_triagem PK
        bigint id_atendimento
        timestamp_without_time_zone data_hora_triagem
        character_varying cod_medico
        numeric peso_kg
        numeric hemoglobina_g_dl
        smallint tensao_sistolica
        smallint tensao_diastolica
        boolean apto
        character_varying motivo_inaptidao
    }
```

### atendimentos

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `id_atendimento` | bigint | NO | PK |
| `id_sessao` | integer | NO | FK → sessoes_colheita.id_sessao |
| `id_dador` | integer | NO | FK → dadores.id_dador |
| `data_hora_chegada` | timestamp without time zone | NO |  |
| `resultado` | character varying(10) | NO |  |
| `created_at` | timestamp without time zone | NO |  |
| `updated_at` | timestamp without time zone | NO |  |

### concelhos

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `cod_concelho` | character(4) | NO | PK |
| `nome` | character varying(60) | NO |  |
| `distrito` | character varying(30) | NO |  |
| `regiao` | character varying(40) | NO |  |

### dadivas

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `id_dadiva` | bigint | NO | PK |
| `num_dadiva` | character varying(12) | NO |  |
| `id_atendimento` | bigint | NO | FK → atendimentos.id_atendimento |
| `data_hora_inicio` | timestamp without time zone | NO |  |
| `duracao_min` | numeric | NO |  |
| `volume_ml` | smallint | NO |  |
| `completa` | boolean | NO |  |
| `created_at` | timestamp without time zone | NO |  |

### dadores

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `id_dador` | integer | NO | PK |
| `nome` | character varying(120) | NO |  |
| `data_nascimento` | date | NO |  |
| `sexo` | character(1) | NO |  |
| `grupo_abo` | character varying(2) | NO |  |
| `fator_rh` | character(1) | NO |  |
| `nif` | character(9) | YES |  |
| `telefone` | character varying(20) | YES |  |
| `email` | character varying(120) | YES |  |
| `morada` | character varying(120) | YES |  |
| `cod_concelho` | character(4) | NO | FK → concelhos.cod_concelho |
| `estado_elegibilidade` | character varying(13) | NO |  |
| `data_registo` | date | NO |  |
| `created_at` | timestamp without time zone | NO |  |
| `updated_at` | timestamp without time zone | NO |  |

### postos_colheita

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `id_posto` | integer | NO | PK |
| `nome` | character varying(80) | NO |  |
| `tipo` | character varying(5) | NO |  |
| `morada` | character varying(120) | YES |  |
| `cod_concelho` | character(4) | NO | FK → concelhos.cod_concelho |
| `ativo` | boolean | NO |  |
| `created_at` | timestamp without time zone | NO |  |

### sessoes_colheita

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `id_sessao` | integer | NO | PK |
| `id_posto` | integer | NO | FK → postos_colheita.id_posto |
| `data_sessao` | date | NO |  |
| `hora_inicio` | time without time zone | NO |  |
| `hora_fim` | time without time zone | NO |  |
| `estado` | character varying(9) | NO |  |

### suspensoes

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `id_suspensao` | integer | NO | PK |
| `id_dador` | integer | NO | FK → dadores.id_dador |
| `id_atendimento` | bigint | YES | FK → atendimentos.id_atendimento |
| `tipo` | character varying(10) | NO |  |
| `motivo` | character varying(60) | NO |  |
| `data_inicio` | date | NO |  |
| `data_fim` | date | YES |  |
| `created_at` | timestamp without time zone | NO |  |

### triagens

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `id_triagem` | bigint | NO | PK |
| `id_atendimento` | bigint | NO | FK → atendimentos.id_atendimento |
| `data_hora_triagem` | timestamp without time zone | NO |  |
| `cod_medico` | character varying(6) | NO |  |
| `peso_kg` | numeric | YES |  |
| `hemoglobina_g_dl` | numeric | NO |  |
| `tensao_sistolica` | smallint | NO |  |
| `tensao_diastolica` | smallint | NO |  |
| `apto` | boolean | NO |  |
| `motivo_inaptidao` | character varying(60) | YES |  |

## Fonte sil (postgres)

```mermaid
erDiagram
    rececoes ||--o{ analises : "num_dadiva"
    unidades ||--o{ pool_plaquetas : "cod_unidade"
    rececoes ||--o{ pool_plaquetas : "num_dadiva"
    componentes ||--o{ unidades : "cod_componente"
    rececoes ||--o{ unidades : "num_dadiva"
    analises {
        bigint id_analise PK
        character_varying num_dadiva
        character_varying tipo_teste
        character_varying resultado
        timestamp_without_time_zone data_hora_resultado
        character_varying cod_tecnico
    }
    componentes {
        character_varying cod_componente PK
        character_varying descricao
        smallint validade_dias
        character_varying temperatura_conservacao
    }
    pool_plaquetas {
        character_varying cod_unidade PK
        character_varying num_dadiva PK
    }
    rececoes {
        bigint id_rececao PK
        character_varying num_dadiva
        timestamp_without_time_zone data_hora_rececao
        smallint volume_ml
        boolean conforme
        character_varying observacoes
    }
    unidades {
        bigint id_unidade PK
        character_varying cod_unidade
        character_varying cod_componente
        character_varying num_dadiva
        character_varying grupo_sanguineo
        smallint volume_ml
        date data_colheita
        timestamp_without_time_zone data_producao
        date data_validade
        character_varying estado
        character_varying motivo_rejeicao
        timestamp_without_time_zone data_liberacao
        timestamp_without_time_zone updated_at
    }
```

### analises

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `id_analise` | bigint | NO | PK |
| `num_dadiva` | character varying(12) | NO | FK → rececoes.num_dadiva |
| `tipo_teste` | character varying(8) | NO |  |
| `resultado` | character varying(10) | NO |  |
| `data_hora_resultado` | timestamp without time zone | NO |  |
| `cod_tecnico` | character varying(6) | NO |  |

### componentes

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `cod_componente` | character varying(4) | NO | PK |
| `descricao` | character varying(60) | NO |  |
| `validade_dias` | smallint | NO |  |
| `temperatura_conservacao` | character varying(30) | NO |  |

### pool_plaquetas

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `cod_unidade` | character varying(16) | NO | PK, FK → unidades.cod_unidade |
| `num_dadiva` | character varying(12) | NO | PK, FK → rececoes.num_dadiva |

### rececoes

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `id_rececao` | bigint | NO | PK |
| `num_dadiva` | character varying(12) | NO |  |
| `data_hora_rececao` | timestamp without time zone | NO |  |
| `volume_ml` | smallint | NO |  |
| `conforme` | boolean | NO |  |
| `observacoes` | character varying(120) | YES |  |

### unidades

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `id_unidade` | bigint | NO | PK |
| `cod_unidade` | character varying(16) | NO |  |
| `cod_componente` | character varying(4) | NO | FK → componentes.cod_componente |
| `num_dadiva` | character varying(12) | YES | FK → rececoes.num_dadiva |
| `grupo_sanguineo` | character varying(6) | NO |  |
| `volume_ml` | smallint | NO |  |
| `data_colheita` | date | NO |  |
| `data_producao` | timestamp without time zone | NO |  |
| `data_validade` | date | NO |  |
| `estado` | character varying(10) | NO |  |
| `motivo_rejeicao` | character varying(60) | YES |  |
| `data_liberacao` | timestamp without time zone | YES |  |
| `updated_at` | timestamp without time zone | NO |  |

## Fonte sgi (postgres)

```mermaid
erDiagram
    unidades ||--o{ expedicao_unidades : "cod_unidade"
    expedicoes ||--o{ expedicao_unidades : "id_expedicao"
    centros ||--o{ expedicoes : "id_centro"
    unidades ||--o{ movimentos : "cod_unidade"
    centros ||--o{ movimentos : "id_centro"
    expedicoes ||--o{ movimentos : "id_expedicao"
    centros ||--o{ unidades : "id_centro"
    centros {
        integer id_centro PK
        character_varying nome
        character_varying concelho
        integer capacidade
    }
    expedicao_unidades {
        integer id_expedicao PK
        character_varying cod_unidade PK
        integer id_linha_pedido
    }
    expedicoes {
        integer id_expedicao PK
        character_varying cod_hospital
        integer num_pedido
        integer id_centro
        timestamp_without_time_zone data_hora_expedicao
    }
    movimentos {
        bigint id_movimento PK
        character_varying cod_unidade
        character_varying tipo_movimento
        timestamp_without_time_zone data_hora
        integer id_centro
        integer id_expedicao
        character_varying motivo
    }
    unidades {
        character_varying cod_unidade PK
        character_varying cod_componente
        character_varying grupo_sanguineo
        date data_validade
        integer id_centro
        timestamp_without_time_zone data_entrada
        character_varying estado_atual
        timestamp_without_time_zone updated_at
    }
```

### centros

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `id_centro` | integer | NO | PK |
| `nome` | character varying(60) | NO |  |
| `concelho` | character varying(60) | NO |  |
| `capacidade` | integer | NO |  |

### expedicao_unidades

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `id_expedicao` | integer | NO | PK, FK → expedicoes.id_expedicao |
| `cod_unidade` | character varying(16) | NO | PK, FK → unidades.cod_unidade |
| `id_linha_pedido` | integer | NO |  |

### expedicoes

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `id_expedicao` | integer | NO | PK |
| `cod_hospital` | character varying(4) | NO |  |
| `num_pedido` | integer | NO |  |
| `id_centro` | integer | NO | FK → centros.id_centro |
| `data_hora_expedicao` | timestamp without time zone | NO |  |

### movimentos

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `id_movimento` | bigint | NO | PK |
| `cod_unidade` | character varying(16) | NO | FK → unidades.cod_unidade |
| `tipo_movimento` | character varying(15) | NO |  |
| `data_hora` | timestamp without time zone | NO |  |
| `id_centro` | integer | NO | FK → centros.id_centro |
| `id_expedicao` | integer | YES | FK → expedicoes.id_expedicao |
| `motivo` | character varying(60) | YES |  |

### unidades

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `cod_unidade` | character varying(16) | NO | PK |
| `cod_componente` | character varying(4) | NO |  |
| `grupo_sanguineo` | character varying(3) | NO |  |
| `data_validade` | date | NO |  |
| `id_centro` | integer | NO | FK → centros.id_centro |
| `data_entrada` | timestamp without time zone | NO |  |
| `estado_atual` | character varying(17) | NO |  |
| `updated_at` | timestamp without time zone | NO |  |

## Fonte sgph (mysql)

```mermaid
erDiagram
    localidades ||--o{ hospitais : "id_localidade"
    pedidos ||--o{ linhas_pedido : "num_pedido"
    hospitais ||--o{ pedidos : "cod_hospital"
    hospitais {
        varchar cod_hospital PK
        varchar nome
        varchar tipo
        int id_localidade
        tinyint ativo
        datetime created_at
        datetime updated_at
    }
    linhas_pedido {
        int id_linha PK
        int num_pedido
        tinyint num_linha
        varchar produto
        varchar grupo
        smallint quantidade
        varchar estado_linha
    }
    localidades {
        int id_localidade PK
        varchar concelho
        varchar distrito
    }
    pedidos {
        int num_pedido PK
        varchar cod_hospital
        datetime data_hora_pedido
        tinyint urgencia
        varchar estado
        varchar observacoes
        datetime created_at
        datetime updated_at
    }
```

### hospitais

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `cod_hospital` | varchar(4) | NO | PK |
| `nome` | varchar(80) | NO |  |
| `tipo` | varchar(10) | NO |  |
| `id_localidade` | int | NO | FK → localidades.id_localidade |
| `ativo` | tinyint(1) | NO |  |
| `created_at` | datetime | NO |  |
| `updated_at` | datetime | NO |  |

### linhas_pedido

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `id_linha` | int | NO | PK |
| `num_pedido` | int | NO | FK → pedidos.num_pedido |
| `num_linha` | tinyint | NO |  |
| `produto` | varchar(3) | NO |  |
| `grupo` | varchar(3) | NO |  |
| `quantidade` | smallint | NO |  |
| `estado_linha` | varchar(14) | NO |  |

### localidades

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `id_localidade` | int | NO | PK |
| `concelho` | varchar(60) | NO |  |
| `distrito` | varchar(30) | NO |  |

### pedidos

| Coluna | Tipo | Aceita nulos | Chave |
| --- | --- | --- | --- |
| `num_pedido` | int | NO | PK |
| `cod_hospital` | varchar(4) | NO | FK → hospitais.cod_hospital |
| `data_hora_pedido` | datetime | NO |  |
| `urgencia` | tinyint | NO |  |
| `estado` | varchar(14) | NO |  |
| `observacoes` | varchar(120) | YES |  |
| `created_at` | datetime | NO |  |
| `updated_at` | datetime | NO |  |

