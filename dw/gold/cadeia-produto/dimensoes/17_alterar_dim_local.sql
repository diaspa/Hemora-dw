-- Gold: linha especial da dim_local, para unidades que nunca chegaram a entrar
-- em stock (rejeitadas no laboratório). Evita FK vazia no facto consolidado.
-- Corre depois de 04_dim_local.sql.

INSERT INTO gold.dim_local (sk_local, nome, tipo_local, localidade)
VALUES (0, 'Não aplicável', 'não aplicável', 'Não aplicável')
ON CONFLICT (sk_local) DO NOTHING;
