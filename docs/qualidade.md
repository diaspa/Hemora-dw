# Qualidade dos dados: da Bronze para a Silver

Este documento regista o que foi medido em cada tabela antes de a limpar, e que
decisao foi tomada para cada problema encontrado. Serve para que qualquer regra
de limpeza escrita em `dw/03_silver.sql` possa ser justificada com um numero.

Principio: nao se limpa a adivinhar. Mede-se primeiro, decide-se depois, e
confirma-se no fim que o problema desapareceu.

## Como medimos

Seis verificacoes, aplicadas a todas as tabelas. Os exemplos estao apontados a
`sgdd_atendimentos`; para outra tabela muda-se o nome e as colunas.

### 1. Duplicados na chave de negocio

Se os dois numeros forem diferentes, ha linhas repetidas.

```sql
select count(*), count(distinct id_atendimento)
from bronze.sgdd_atendimentos
where _extraido_em = (select max(_extraido_em) from bronze.sgdd_atendimentos);
```

### 2. Valores em falta nas colunas obrigatorias

```sql
select count(*) filter (where id_dador is null)          as sem_dador,
       count(*) filter (where data_hora_chegada is null) as sem_data
from bronze.sgdd_atendimentos
where _extraido_em = (select max(_extraido_em) from bronze.sgdd_atendimentos);
```

### 3. Valores existentes nas colunas de categoria

Mostra todos os valores diferentes, mesmo os que aparecem uma unica vez.

```sql
select resultado, count(*)
from bronze.sgdd_atendimentos
where _extraido_em = (select max(_extraido_em) from bronze.sgdd_atendimentos)
group by 1 order by 2 desc;
```

### 4. Formato do texto

Espacos nas pontas, espacos repetidos, maiusculas inesperadas.

```sql
select count(*) filter (where resultado <> trim(resultado)) as com_espacos
from bronze.sgdd_atendimentos
where _extraido_em = (select max(_extraido_em) from bronze.sgdd_atendimentos);
```

### 5. Orfaos

Linhas que apontam para registos que nao existem na tabela de origem.

```sql
select count(*)
from bronze.sgdd_atendimentos a
where a.id_dador not in (select id_dador from bronze.sgdd_dadores);
```

### 6. Datas e numeros impossiveis

Datas no futuro, alteracoes anteriores a criacao, quantidades negativas.

```sql
select count(*) filter (where data_hora_chegada > now()) as datas_futuras,
       count(*) filter (where updated_at < created_at)   as updated_antes
from bronze.sgdd_atendimentos
where _extraido_em = (select max(_extraido_em) from bronze.sgdd_atendimentos);
```

## Decisoes possiveis

Para cada problema encontrado, uma de tres:

- Corrigir, quando existe uma regra que nao obriga a adivinhar nada
  (tirar espacos, por em minusculas, uniformizar um formato).
- Deixar nulo, quando a informacao falta. Nunca se inventa um valor.
- Excluir a linha, quando nao serve para nada. E o caso raro e tem de ser
  justificado aqui.

## Resultados por tabela

| Tabela | Verificacao | Resultado | Decisao |
|---|---|---|---|
| sgdd_atendimentos | duplicados na chave | 66 780 linhas, 66 780 ids distintos | nada a fazer |
| sgdd_atendimentos | valores em falta | 0 sem dador, 0 sem sessao, 0 sem data | nada a fazer |
| sgdd_atendimentos | categorias em `resultado` | COMPLETA 56 425, SUSPENSA 8 560, INCOMPLETA 1 795 | nada a fazer |
| sgdd_atendimentos | formato do texto | 0 com espacos nas pontas | nada a fazer |
| sgdd_atendimentos | orfaos | 0 dadores inexistentes, 0 sessoes inexistentes | nada a fazer |
| sgdd_atendimentos | datas impossiveis | 0 no futuro, 0 com updated antes de created | nada a fazer |

Medicao feita a 12-12-2026, sobre a fotografia mais recente da Bronze.
