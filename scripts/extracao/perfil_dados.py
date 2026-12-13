"""Perfil de dados das tabelas do star principal (schema gold).

Para cada tabela escreve, em Markdown: o número de linhas, a chave primária e,
para cada coluna, o tipo, os nulos, os valores distintos e o mínimo e o máximo.

Só lê da base de dados (SELECT). Não altera nada.

Corre com:
    docker compose run --rm -T --build extracao python perfil_dados.py > perfil-de-dados.md
"""

from ligacoes import ligar

TABELAS = [
    "fact_dadiva",
    "dim_data",
    "dim_hora",
    "dim_dador",
    "dim_ponto_recolha",
    "dim_grupo_sanguineo",
    "dim_resultado_triagem",
    "dim_estado_dadiva",
    "dim_conformidade",
    "dim_resultado_atendimento",
]

# Só nestes tipos faz sentido mostrar o mínimo e o máximo.
TIPOS_COM_INTERVALO = ["integer", "bigint", "smallint", "numeric", "date"]


def colunas_da_tabela(cur, tabela):
    """Devolve a lista de (nome da coluna, tipo) da tabela."""
    sql = """
        SELECT column_name, data_type
        FROM information_schema.columns
        WHERE table_schema = 'gold' AND table_name = %s
        ORDER BY ordinal_position
    """
    cur.execute(sql, (tabela,))
    colunas = cur.fetchall()
    return colunas


def chave_primaria(cur, tabela):
    """Devolve o nome da coluna da chave primária."""
    sql = """
        SELECT kcu.column_name
        FROM information_schema.table_constraints tc
        JOIN information_schema.key_column_usage kcu
          ON tc.constraint_name = kcu.constraint_name
         AND tc.table_schema = kcu.table_schema
        WHERE tc.constraint_type = 'PRIMARY KEY'
          AND tc.table_schema = 'gold'
          AND tc.table_name = %s
    """
    cur.execute(sql, (tabela,))
    linha = cur.fetchone()
    if linha is None:
        return None
    return linha[0]


def numero_de_linhas(cur, tabela):
    sql = f"SELECT count(*) FROM gold.{tabela}"
    cur.execute(sql)
    linha = cur.fetchone()
    return linha[0]


def chave_e_unica(cur, tabela, coluna):
    """Compara o número de linhas com o número de valores distintos da chave."""
    sql = f'SELECT count(*), count(DISTINCT "{coluna}") FROM gold.{tabela}'
    cur.execute(sql)
    total, distintos = cur.fetchone()
    return total == distintos


def perfil_da_coluna(cur, tabela, coluna, tipo):
    """Devolve (nulos, distintos, minimo, maximo) da coluna."""
    sql = f'SELECT count(*) FILTER (WHERE "{coluna}" IS NULL), count(DISTINCT "{coluna}") FROM gold.{tabela}'
    cur.execute(sql)
    nulos, distintos = cur.fetchone()

    minimo = ""
    maximo = ""
    if tipo in TIPOS_COM_INTERVALO:
        sql = f'SELECT min("{coluna}"), max("{coluna}") FROM gold.{tabela}'
        cur.execute(sql)
        minimo, maximo = cur.fetchone()
        if minimo is None:
            minimo = ""
        if maximo is None:
            maximo = ""
    return nulos, distintos, minimo, maximo


def escrever_tabela(cur, tabela):
    linhas = numero_de_linhas(cur, tabela)
    pk = chave_primaria(cur, tabela)

    print(f"## gold.{tabela}")
    print()
    print(f"Linhas: {linhas}")
    print()
    if pk is not None:
        unica = chave_e_unica(cur, tabela, pk)
        if unica:
            print(f"Chave primária: `{pk}` (única: sim)")
        else:
            print(f"Chave primária: `{pk}` (única: NÃO)")
        print()

    print("| Coluna | Tipo | Nulos | % nulos | Distintos | Mínimo | Máximo |")
    print("| --- | --- | --- | --- | --- | --- | --- |")

    for coluna, tipo in colunas_da_tabela(cur, tabela):
        nulos, distintos, minimo, maximo = perfil_da_coluna(cur, tabela, coluna, tipo)
        if linhas > 0:
            percentagem = round(100.0 * nulos / linhas, 1)
        else:
            percentagem = 0
        print(f"| `{coluna}` | {tipo} | {nulos} | {percentagem} | {distintos} | {minimo} | {maximo} |")
    print()


def main():
    # Passo 1: ligar ao data warehouse.
    con = ligar("dw")
    cur = con.cursor()

    # Passo 2: título do ficheiro.
    print("# Perfil de dados do star principal")
    print()

    # Passo 3: uma secção por tabela.
    for tabela in TABELAS:
        escrever_tabela(cur, tabela)

    # Passo 4: fechar a ligação.
    con.close()


if __name__ == "__main__":
    main()
