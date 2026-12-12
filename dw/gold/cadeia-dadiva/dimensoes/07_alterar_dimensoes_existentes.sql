-- Gold: alterações às dimensões conformes que já existiam.
-- Corre depois de 01_dim_data.sql, 05_dim_ponto_recolha.sql e 06_dim_dador.sql.

-- A origem tem concelho -> distrito -> região (NUTS III). A dimensão antiga
-- só guardava "localidade", o que não dava para analisar por região.
ALTER TABLE gold.dim_ponto_recolha ADD COLUMN IF NOT EXISTS concelho VARCHAR(60);
ALTER TABLE gold.dim_ponto_recolha ADD COLUMN IF NOT EXISTS distrito VARCHAR(30);
ALTER TABLE gold.dim_ponto_recolha ADD COLUMN IF NOT EXISTS regiao   VARCHAR(40);

-- O grupo sanguíneo passa a ser também atributo do dador (SCD tipo 0: não muda).
-- Assim os factos cuja linha é uma pessoa, e não sangue, não precisam de FK para
-- a dim_grupo_sanguineo: chegam lá pelo dador.
ALTER TABLE gold.dim_dador ADD COLUMN IF NOT EXISTS sexo             CHAR(1);
ALTER TABLE gold.dim_dador ADD COLUMN IF NOT EXISTS grupo_sanguineo  VARCHAR(3);
ALTER TABLE gold.dim_dador ADD COLUMN IF NOT EXISTS grupo_abo        VARCHAR(2);
ALTER TABLE gold.dim_dador ADD COLUMN IF NOT EXISTS fator_rh         CHAR(1);
ALTER TABLE gold.dim_dador ADD COLUMN IF NOT EXISTS concelho         VARCHAR(60);
ALTER TABLE gold.dim_dador ADD COLUMN IF NOT EXISTS distrito         VARCHAR(30);
ALTER TABLE gold.dim_dador ADD COLUMN IF NOT EXISTS regiao           VARCHAR(40);

-- Nota: o estado_elegibilidade NÃO entra na dim_dador. Muda demasiadas vezes
-- (8 841 suspensões sobre 7 558 dadores em 25 meses, mais o regresso a ATIVO
-- quando a suspensão temporária acaba) e numa SCD2 criaria para cima de 17 000
-- versões novas numa dimensão de 30 415 linhas. A suspensão é um acontecimento
-- e tem facto próprio: gold.fact_suspensao.

-- Linha especial da dim_data para marcos que não se aplicam a esta linha
-- (ex.: um atendimento suspenso na triagem nunca tem data de colheita).
-- A linha -1, "Ainda não entregue", já existe e é usada pelo star dos pedidos.
INSERT INTO gold.dim_data (sk_data, data, dia, dia_semana, mes_num, mes, ano, fim_semana)
VALUES (0, '9999-12-30', 0, 'Não aplicável', 0, 'Não aplicável', 9999, FALSE)
ON CONFLICT (sk_data) DO NOTHING;
