-- Q5a - Dadivas por regiao do dador: COMO ERA (regiao na altura da dadiva)
SELECT dd.regiao AS regiao_na_altura,
       COUNT(*) AS dadivas
FROM gold.fact_dadiva f
JOIN gold.dim_dador dd ON dd.sk_dador = f.sk_dador
WHERE f.deu_sangue = 1
GROUP BY dd.regiao
ORDER BY dadivas DESC;

-- Q5b - Dadivas por regiao do dador: COMO E AGORA (regiao atual, SCD tipo 2)
SELECT atual.regiao AS regiao_atual,
       COUNT(*) AS dadivas
FROM gold.fact_dadiva f
JOIN gold.dim_dador antiga ON antiga.sk_dador = f.sk_dador
JOIN gold.dim_dador atual  ON atual.cod_dador = antiga.cod_dador
                          AND atual.is_current = 1
WHERE f.deu_sangue = 1
GROUP BY atual.regiao
ORDER BY dadivas DESC;
-- Q5c - A diferenca entre as duas leituras, lado a lado.
-- Cada dadiva e contada duas vezes: uma na regiao que o dador tinha na altura
-- (a versao da dim_dador a que o facto aponta) e outra na regiao que ele tem hoje
-- (a versao com is_current = 1). A coluna diferenca mostra quanto e que cada
-- regiao ganha ou perde quando se troca uma leitura pela outra.
WITH dadivas AS (
    SELECT antiga.regiao AS regiao_na_altura,
           atual.regiao  AS regiao_atual
    FROM gold.fact_dadiva f
    JOIN gold.dim_dador antiga ON antiga.sk_dador = f.sk_dador
    JOIN gold.dim_dador atual  ON atual.cod_dador = antiga.cod_dador
                              AND atual.is_current = 1
    WHERE f.deu_sangue = 1
),
lados AS (
    SELECT regiao_na_altura AS regiao, count(*) AS como_era, 0 AS como_e_agora
    FROM dadivas GROUP BY 1
    UNION ALL
    SELECT regiao_atual, 0, count(*)
    FROM dadivas GROUP BY 1
)
SELECT regiao,
       sum(como_era)                     AS como_era,
       sum(como_e_agora)                 AS como_e_agora,
       sum(como_e_agora) - sum(como_era) AS diferenca
FROM lados
GROUP BY regiao
ORDER BY abs(sum(como_e_agora) - sum(como_era)) DESC, regiao;

-- Q5d - Quem explica essa diferenca: os dadores que mudaram de regiao,
-- e quantas dadivas de cada um trocam de lado por causa disso.
SELECT antiga.cod_dador,
       antiga.regiao AS regiao_na_altura,
       atual.regiao  AS regiao_atual,
       count(*)      AS dadivas_afetadas,
       min(antiga.data_inicio) AS versao_desde,
       max(antiga.data_fim)    AS versao_ate
FROM gold.fact_dadiva f
JOIN gold.dim_dador antiga ON antiga.sk_dador = f.sk_dador
JOIN gold.dim_dador atual  ON atual.cod_dador = antiga.cod_dador
                          AND atual.is_current = 1
WHERE f.deu_sangue = 1
  AND antiga.regiao IS DISTINCT FROM atual.regiao
GROUP BY 1, 2, 3
ORDER BY dadivas_afetadas DESC, 1;
