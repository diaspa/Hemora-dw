-- Enche as tabelas do SGPH com os CSV do gerador.
-- Corre no primeiro arranque do contentor, logo a seguir ao 01_schema.sql.
-- Isto é MySQL: o COPY é do Postgres, aqui usa-se LOAD DATA INFILE.
-- Os CSV estão em /dados porque o docker-compose.yml monta lá a pasta dados/fontes/pedidos,
-- e o MySQL só aceita ler de /dados porque o compose o arranca com --secure-file-priv=/dados.
-- A ordem conta: uma tabela só é carregada depois das tabelas para onde aponta.
--   localidades   -> (nenhuma)
--   hospitais     -> localidades
--   pedidos       -> hospitais
--   linhas_pedido -> pedidos
--
-- O que cada parte diz ao MySQL sobre o formato do ficheiro:
--   CHARACTER SET utf8mb4       o texto tem acentos (Hospital, crónica)
--   FIELDS TERMINATED BY ','    as colunas estão separadas por vírgulas
--   LINES TERMINATED BY '\n'    cada linha do ficheiro é uma linha da tabela
--   IGNORE 1 LINES              a primeira linha é o cabeçalho, não é dados
-- Os valores em falta vêm escritos como \N, que o MySQL lê como NULL.

LOAD DATA INFILE '/dados/localidades.csv' INTO TABLE localidades
    CHARACTER SET utf8mb4 FIELDS TERMINATED BY ',' LINES TERMINATED BY '\n' IGNORE 1 LINES;

LOAD DATA INFILE '/dados/hospitais.csv' INTO TABLE hospitais
    CHARACTER SET utf8mb4 FIELDS TERMINATED BY ',' LINES TERMINATED BY '\n' IGNORE 1 LINES;

LOAD DATA INFILE '/dados/pedidos.csv' INTO TABLE pedidos
    CHARACTER SET utf8mb4 FIELDS TERMINATED BY ',' LINES TERMINATED BY '\n' IGNORE 1 LINES;

LOAD DATA INFILE '/dados/linhas_pedido.csv' INTO TABLE linhas_pedido
    CHARACTER SET utf8mb4 FIELDS TERMINATED BY ',' LINES TERMINATED BY '\n' IGNORE 1 LINES;

-- Não há setval: no MySQL, o AUTO_INCREMENT acerta-se sozinho.
-- Quando entra uma linha com o id já escrito, o contador passa para o maior id + 1.
