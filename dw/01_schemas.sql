-- Cria as três camadas do Medallion no armazém.
CREATE SCHEMA bronze;   -- fotografias das fontes, tal como foram extraídas
CREATE SCHEMA silver;   -- dados limpos por fonte, com o histórico das alterações
CREATE SCHEMA gold;     -- modelo dimensional: as stars para análise