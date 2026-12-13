"""Perfil de dados das tabelas das fontes (cópia na Bronze, última fotografia).

Para cada tabela escreve, em Markdown: o número de linhas e, para cada coluna,
o tipo, os nulos, os valores distintos e o mínimo e o máximo.

Lê só a última fotografia de cada tabela (a de _extraido_em mais recente).
Só lê da base de dados (SELECT). Não altera nada.

Corre com:
    docker compose run --rm -T extracao python perfil_fontes.py > perfil-de-dados-fontes.md
"""

from ligacoes import ligar

TABELAS = [
    "sgdd_concelhos",
    "sgdd_postos_colheita",
    "sgdd_dadores",
    "sgdd_sessoes_colheita",
    "sgdd_atendimentos",
    "sgdd_triagens",
    "sgdd_suspensoes",
    "sgdd_dadivas",
    "sil_componentes",
    "sil_rececoes",
    "sil_analises",
    "sil_unidades",
    "sil_pool_plaquetas",
    "sgi_centros",
    "sgi_unidades",
    "sgi_expedicoes",
    "sgi_expedicao_unidades",
    "sgi_movimentos",
    "sgph_localidades",
    "sgph_hospitais",
    "sgph_pedidos",
    "sgph_linhas_pedido",
]

# Só nestes tipos faz sentido mostrar o mínimo e o máximo.
TIPOS_COM_INTERVALO = ["integer", "bigint", "smallint", "numeric", "date", "timestamp without time zone"]


def filtro_ultima_fotografia(tabela):
    """Devolve o WHERE que escolhe só a fotografia mais recente da tabela."""
    filtro = f"WHERE _extraido_em = (SELECT max(_extraido_em) FROM bronze.{tabela})"
    return filtro


def colunas_da_tabela(cur, tabela):
    """Devolve a lista de (nome da coluna, tipo), sem a coluna _extraido_em."""
    sql = """
        SELECT column_name, data_type
        FROM information_schema.columns
        WHERE table_schema = 'bronze' AND table_name = %s
          AND column_name <> '_extraido_em'
        ORDER BY ordinal_position
    """
    cur.execute(sql, (tabela,))
    colunas = cur.fetchall()
    return colunas


def numero_de_linhas(cur, tabela):
    filtro = filtro_ultima_fotografia(tabela)
    sql = f"SELECT count(*) FROM bronze.{tabela} {filtro}"
    cur.execute(sql)
    linha = cur.fetchone()
    return linha[0]


def perfil_da_coluna(cur, tabela, coluna, tipo):
    """Devolve (nulos, distintos, minimo, maximo) da coluna."""
    filtro = filtro_ultima_fotografia(tabela)
    sql = f'SELECT count(*) FILTER (WHERE "{coluna}" IS NULL), count(DISTINCT "{coluna}") FROM bronze.{tabela} {filtro}'
    cur.execute(sql)
    nulos, distintos = cur.fetchone()

    minimo = ""
    maximo = ""
    if tipo in TIPOS_COM_INTERVALO:
        sql = f'SELECT min("{coluna}"), max("{coluna}") FROM bronze.{tabela} {filtro}'
        cur.execute(sql)
        minimo, maximo = cur.fetchone()
        if minimo is None:
            minimo = ""
        if maximo is None:
            maximo = ""
    return nulos, distintos, minimo, maximo


def escrever_tabela(cur, tabela):
    linhas = numero_de_linhas(cur, tabela)

    print(f"## {tabela}")
    print()
    print(f"Linhas: {linhas}")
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
    # Passo 1: ligar ao data warehouse (a Bronze está lá).
    con = ligar("dw")
    cur = con.cursor()

    # Passo 2: título do ficheiro.
    print("# Perfil de dados das fontes")
    print()
    print("Calculado sobre a última fotografia de cada tabela na Bronze.")
    print()

    # Passo 3: uma secção por tabela.
    for tabela in TABELAS:
        escrever_tabela(cur, tabela)

    # Passo 4: fechar a ligação.
    con.close()


if __name__ == "__main__":
    main()
