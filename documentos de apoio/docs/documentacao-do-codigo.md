# Documentação do código

Para cada componente: onde está, o que faz, o que recebe e produz, de que depende, e o que acontece
quando algo corre mal. A ordem é a do pipeline. As regras de transformação estão em
[regras-de-transformacao.md](regras-de-transformacao.md).

## 1. Visão geral

| Componente | Ficheiro | Papel |
| --- | --- | --- |
| Infraestrutura | `docker-compose.yml`, `scripts/extracao/Dockerfile` | Arranca as 4 fontes, o DW, o Metabase e o serviço de extração |
| Geração de dados | `scripts/gerador/` | Gera os CSV das 4 fontes |
| Carga das fontes | `fontes/<sistema>/01_schema.sql`, `02_dados.sql` | Cria as tabelas de cada fonte e carrega os CSV |
| Extração | `scripts/extracao/extrair.py` | Fontes → Bronze |
| Simulação de um dia | `scripts/extracao/simular_dia.py` | Escreve alterações nas fontes, para a demonstração |
| Silver | `dw/03_silver.sql` | Bronze → Silver |
| Gold | `dw/04_gold.sql` | Silver → Gold, por merge |
| Perfil e dicionários | `perfil_dados.py`, `perfil_fontes.py`, `dicionario_fontes.py` | Geram documentação a partir das bases |
| Consultas | `indicadores/`, `analytics/` | KPI e questões analíticas em SQL |

## 2. Infraestrutura

**Ficheiro:** `docker-compose.yml`.

- **Responsabilidade:** definir os 6 serviços e os volumes de dados.

| Serviço | Imagem | Porta no PC | Função |
| --- | --- | --- | --- |
| `sgdd` | postgres:19 | 5433 | Fonte de dadores e dádivas |
| `sil` | postgres:19 | 5434 | Fonte do laboratório |
| `sgi` | postgres:19 | 5435 | Fonte do inventário |
| `sgph` | mysql:9.7 | 3307 | Fonte de pedidos hospitalares |
| `dw` | postgres:19 | 5436 | Data warehouse (Bronze, Silver e Gold) |
| `metabase` | metabase/metabase | 3000 | Visualizações |
| `extracao` | construído de `scripts/extracao` | não tem | Corre o programa de extração. Só arranca com o perfil `pipeline` |

- **Arranque:** cada base executa, na primeira vez que o volume está vazio, os ficheiros SQL da pasta montada em `/docker-entrypoint-initdb.d`. No `dw` são `dw/01_schemas.sql` a `dw/04_gold.sql`. Nas fontes são `01_schema.sql` e `02_dados.sql`, que carregam os CSV com `COPY`. Os ficheiros dentro de subpastas não são executados.
- **Dependências:** o `dw` tem um `healthcheck` (`pg_isready`) e o Metabase só arranca depois de ele estar pronto.
- **Limitações:** as credenciais estão em claro no ficheiro, aceitável só num ambiente local de demonstração. Os scripts de arranque só correm com o volume vazio; para repetir, apagam-se os volumes com `docker compose down -v`.

## 3. Geração de dados

**Pasta:** `scripts/gerador/`.

| Ficheiro | Responsabilidade |
| --- | --- |
| `gerar_historico.py` | Simula, dia a dia, a atividade dos 4 sistemas (de 2024-11-01 a 2026-11-30; as análises usam os dados a partir de 2025-01-01, o resto serve para o stock estabilizar) e escreve os CSV em `dados/fontes/<sistema>/` |
| `parametros.py` | Parâmetros fixos da simulação, incluindo a semente aleatória |
| `referencias.py` | Dados de referência: concelhos (reais), postos, centros, hospitais, nomes e feriados |
| `verificar.py` | Confere a integridade entre os sistemas e os padrões de negócio pedidos |
| `gerador-pressupostos.md` | Pressupostos da geração de dados |

- **Entradas:** `parametros.py` e `referencias.py`. **Saídas:** os CSV.
- **Dependências:** Python com `numpy` e `pandas` (`requirements.txt`).
- **Determinismo:** a semente é fixa, por isso correr duas vezes dá exatamente os mesmos ficheiros.
- **Ordem da simulação:** dadores e dádivas → laboratório → pedidos (a procura de cada grupo é calibrada pela oferta) → inventário.
- Os CSV já estão no repositório, por isso **não é preciso correr o gerador** para instalar o projeto.

## 4. Extração (fontes → Bronze)

**Ficheiros:** `scripts/extracao/extrair.py` e `scripts/extracao/ligacoes.py`.

- **Responsabilidade:** copiar as 22 tabelas das 4 fontes para o schema `bronze`, acrescentando a coluna `_extraido_em`.
- **Entradas:** as 4 fontes (para ler) e o `dw` (para escrever). A lista de tabelas e colunas é lida do próprio `dw`, a partir das tabelas criadas por `dw/02_bronze_schema.sql`. O nome da tabela diz de onde vem: `bronze.sgph_pedidos` → sistema `sgph`, tabela `pedidos`.
- **Saídas:** uma fotografia completa de cada tabela, com a mesma hora de extração em todas as linhas.
- **Funcionamento:** lê cada tabela inteira na fonte e grava na Bronze com `COPY`, tudo numa só transação.
- **`ligacoes.py`:** guarda como ligar a cada sistema (Postgres ou MySQL, nome do serviço, porta e base). O utilizador e a palavra-passe vêm das variáveis `DB_USER` e `DB_PASSWORD` do `docker-compose.yml`.
- **Dependências:** `psycopg` e `PyMySQL` (`requirements.txt`).
- **Erros:** se alguma coisa falhar a meio, a transação é desfeita (`rollback`), a mensagem é escrita e a Bronze fica como estava. Nunca fica com uma fotografia incompleta.
- **Comando:** `docker compose run --rm --build extracao`.

## 5. Simulação de um dia (demonstração)

**Ficheiro:** `scripts/extracao/simular_dia.py`.

- **Responsabilidade:** escrever nas fontes o que aconteceu a 2026-12-01, com casos fixos, para a demonstração de alterações e de SCD2 ser reproduzível.
- **Casos:** o dador A (110247) muda de Coimbra para Leiria (SCD2); o dador B (107013) é suspenso (SCD2); o dador C (111303) muda de telefone (SCD1, sem versão nova); 5 atendimentos novos; 2 pedidos novos; a linha de pedido 45536 é apagada (remoção).
- **Entradas:** as 4 fontes. **Saídas:** alterações nas 4 fontes.
- **Erros:** só grava (`commit`) no fim, depois de tudo correr bem. Se algo falhar antes, nada fica gravado em nenhuma fonte. Como as 4 fontes são bases separadas, não há uma transação única entre elas.
- **Limitação:** só corre uma vez por base de dados. Se já existir uma sessão de colheita a 2026-12-01, não faz nada. Para repetir, apagam-se os volumes.
- **Comando:** `docker compose run --rm --build extracao python simular_dia.py`.

## 6. Silver

**Ficheiro:** `dw/03_silver.sql`.

- **Responsabilidade:** limpar e normalizar a Bronze e calcular as versões das 5 tabelas que mudam ao longo do tempo.
- **Entradas:** `bronze.*`. **Saídas:** 22 tabelas em `silver.*`.
- **Funcionamento:** cada tabela é apagada e recriada (`DROP TABLE IF EXISTS` + `CREATE TABLE AS`), por isso pode correr-se sempre sem duplicar. Usa a extensão `unaccent`.
- **Regras:** ver a secção 2 das regras de transformação.
- **Comando:** `docker compose exec dw psql -U shut -d dw -v ON_ERROR_STOP=1 -f /docker-entrypoint-initdb.d/03_silver.sql`.
- **Erros:** com `ON_ERROR_STOP=1` o `psql` pára no primeiro erro.
- **Limitação:** tem de ser corrido à mão depois de cada extração.

## 7. Gold

**Ficheiro:** `dw/04_gold.sql` (cerca de 2800 linhas).

- **Responsabilidade:** construir as dimensões e os factos a partir da Silver e atualizá-los por merge.
- **Entradas:** `silver.*`. **Saídas:** tabelas em `gold.*` e vistas auxiliares em `stg.*`.
- **Ordem dentro do ficheiro:** dimensões conformes → cadeia da dádiva → cadeia do produto → cadeia do pedido → stock diário e cobertura mensal.
- **Funcionamento:** em cada tabela, `CREATE TABLE IF NOT EXISTS`, uma vista `stg` com o estado desejado e um `MERGE` que escreve só a diferença (ver a secção 3 das regras de transformação). O schema `stg` é recriado em cada execução.
- **Idempotência:** duas execuções seguidas, sem mexer na origem, não escrevem nada.
- **Comando:** `docker compose exec dw psql -U shut -d dw -v ON_ERROR_STOP=1 -f /docker-entrypoint-initdb.d/04_gold.sql`.
- **Pasta `dw/gold/`:** contém o SQL separado por tabela, organizado por cadeia. Não é executada pelo Docker (as subpastas são ignoradas no arranque). Serve de referência por tabela.
- **Limitações:** tem de ser corrido à mão depois do Silver. Ver os pontos a confirmar nas regras de transformação (remoção de membros de dimensões).

## 8. Perfil de dados e dicionários

| Ficheiro | O que gera | Comando (a partir da pasta do projeto) |
| --- | --- | --- |
| `scripts/extracao/perfil_dados.py` | Perfil de dados das tabelas do star principal (Gold): linhas, chave primária, nulos, distintos, mínimo e máximo | `docker compose run --rm -T extracao python perfil_dados.py > perfil-de-dados.md` |
| `scripts/extracao/perfil_fontes.py` | O mesmo, para as 22 tabelas das fontes (última fotografia da Bronze) | `docker compose run --rm -T extracao python perfil_fontes.py > perfil-de-dados-fontes.md` |
| `scripts/extracao/dicionario_fontes.py` | Dicionário de dados e diagrama ER (Mermaid) das 4 fontes, lidos do catálogo de cada base | `docker compose run --rm -T extracao python dicionario_fontes.py > dicionario-das-fontes.md` |

- **Entradas:** as bases (só leitura). **Saídas:** ficheiros Markdown, escritos no ecrã e guardados com `>`.
- Só fazem `SELECT`: não alteram nada. Se o contentor não estiver construído, corre-se antes `docker compose build extracao`, e **sem** `--build` no comando com `>`, para os registos da construção não entrarem no ficheiro.

## 9. Consultas

- **`indicadores/`:** um ficheiro SQL por indicador (KPI), numerados.
- **`analytics/`:** as questões analíticas `Q1.sql` a `Q5.sql`.
- Correm-se no `psql` ou no Metabase, sobre o schema `gold`.
- **Limitação:** cada consulta depende do Gold atual. Se uma tabela mudar de nome, a consulta falha.

## 10. Diagramas

- **`scripts/diagramas/gerar_diagramas.py`:** gera os diagramas ER do Gold em SVG, a partir de uma descrição das tabelas escrita no próprio ficheiro. Escreve em `documentos de apoio/docs/gold/diagramas/<cadeia>/`.
- **`scripts/diagramas/gerar_bus_matrix.py`:** gera a matriz de barramento (`bus-matrix.png`).
- **Limitação:** as colunas dos diagramas estão escritas à mão no gerador. Se o Gold mudar, é preciso atualizar o gerador e regenerar os diagramas.
