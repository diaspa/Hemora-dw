"""Dicionário de dados e diagrama ER das 4 fontes.

Liga-se a cada fonte (sgdd, sil, sgi, sgph) e lê o catálogo da própria base
(information_schema). Para cada fonte escreve, em Markdown:
  1. um diagrama ER em Mermaid (o GitHub desenha-o);
  2. um dicionário com, por tabela, as colunas, o tipo, se aceita nulos e a chave.

Só lê da base de dados (SELECT). Não altera nada.

Corre com:
    docker compose run --rm -T extracao python dicionario_fontes.py > dicionario-das-fontes.md
"""

from ligacoes import ligar, BASES

SISTEMAS = ["sgdd", "sil", "sgi", "sgph"]


def nome_do_esquema(sistema):
    """No Postgres as tabelas estão no esquema 'public'; no MySQL, na base com o nome do sistema."""
    if BASES[sistema]["motor"] == "postgres":
        return "public"
    return BASES[sistema]["base"]


def lista_de_tabelas(cur, esquema):
    sql = """
        SELECT table_name AS nome
        FROM information_schema.tables
        WHERE table_schema = %s AND table_type = 'BASE TABLE'
        ORDER BY table_name
    """
    cur.execute(sql, (esquema,))
    linhas = cur.fetchall()
    tabelas = []
    for linha in linhas:
        tabelas.append(linha[0])
    return tabelas


def colunas_da_tabela(cur, esquema, tabela, motor):
    """Devolve a lista de (nome, tipo, aceita_nulos)."""
    if motor == "postgres":
        sql = """
            SELECT column_name, data_type, character_maximum_length, is_nullable
            FROM information_schema.columns
            WHERE table_schema = %s AND table_name = %s
            ORDER BY ordinal_position
        """
    else:
        sql = """
            SELECT column_name, column_type, NULL, is_nullable
            FROM information_schema.columns
            WHERE table_schema = %s AND table_name = %s
            ORDER BY ordinal_position
        """
    cur.execute(sql, (esquema, tabela))
    linhas = cur.fetchall()

    colunas = []
    for nome, tipo, comprimento, nulo in linhas:
        if comprimento is not None:
            tipo = f"{tipo}({comprimento})"
        colunas.append((nome, tipo, nulo))
    return colunas


def chaves_primarias(cur, esquema):
    """Devolve um dicionário {tabela: [colunas da chave primária]}."""
    sql = """
        SELECT kcu.table_name, kcu.column_name
        FROM information_schema.table_constraints tc
        JOIN information_schema.key_column_usage kcu
          ON tc.constraint_name = kcu.constraint_name
         AND tc.table_schema = kcu.table_schema
         AND tc.table_name = kcu.table_name
        WHERE tc.constraint_type = 'PRIMARY KEY'
          AND tc.table_schema = %s
        ORDER BY kcu.table_name, kcu.ordinal_position
    """
    cur.execute(sql, (esquema,))
    linhas = cur.fetchall()

    chaves = {}
    for tabela, coluna in linhas:
        if tabela not in chaves:
            chaves[tabela] = []
        chaves[tabela].append(coluna)
    return chaves


def chaves_estrangeiras(cur, esquema, motor):
    """Devolve a lista de (tabela, coluna, tabela_referenciada, coluna_referenciada)."""
    if motor == "postgres":
        sql = """
            SELECT kcu.table_name, kcu.column_name, ccu.table_name, ccu.column_name
            FROM information_schema.table_constraints tc
            JOIN information_schema.key_column_usage kcu
              ON tc.constraint_name = kcu.constraint_name
             AND tc.table_schema = kcu.table_schema
            JOIN information_schema.constraint_column_usage ccu
              ON ccu.constraint_name = tc.constraint_name
             AND ccu.table_schema = tc.table_schema
            WHERE tc.constraint_type = 'FOREIGN KEY'
              AND tc.table_schema = %s
            ORDER BY kcu.table_name, kcu.column_name
        """
    else:
        sql = """
            SELECT table_name, column_name, referenced_table_name, referenced_column_name
            FROM information_schema.key_column_usage
            WHERE table_schema = %s AND referenced_table_name IS NOT NULL
            ORDER BY table_name, column_name
        """
    cur.execute(sql, (esquema,))
    linhas = cur.fetchall()
    return linhas


def tipo_para_mermaid(tipo):
    """O Mermaid não aceita espaços nem parênteses nos tipos."""
    tipo = tipo.split("(")[0]
    tipo = tipo.replace(" ", "_")
    return tipo


def escrever_diagrama(tabelas, colunas_por_tabela, pks, fks):
    print("```mermaid")
    print("erDiagram")

    # Relações: a tabela referenciada é o "um", a que tem a chave estrangeira é o "muitos".
    for tabela, coluna, tabela_ref, coluna_ref in fks:
        print(f'    {tabela_ref} ||--o{{ {tabela} : "{coluna}"')

    # Entidades com as suas colunas.
    for tabela in tabelas:
        print(f"    {tabela} {{")
        for nome, tipo, nulo in colunas_por_tabela[tabela]:
            marca = ""
            if nome in pks.get(tabela, []):
                marca = " PK"
            print(f"        {tipo_para_mermaid(tipo)} {nome}{marca}")
        print("    }")

    print("```")
    print()


def escrever_dicionario(tabelas, colunas_por_tabela, pks, fks):
    for tabela in tabelas:
        print(f"### {tabela}")
        print()
        print("| Coluna | Tipo | Aceita nulos | Chave |")
        print("| --- | --- | --- | --- |")
        for nome, tipo, nulo in colunas_por_tabela[tabela]:
            chave = ""
            if nome in pks.get(tabela, []):
                chave = "PK"
            for t, c, t_ref, c_ref in fks:
                if t == tabela and c == nome:
                    if chave != "":
                        chave = chave + ", "
                    chave = chave + f"FK → {t_ref}.{c_ref}"
            print(f"| `{nome}` | {tipo} | {nulo} | {chave} |")
        print()


def main():
    print("# Dicionário de dados e diagramas ER das fontes")
    print()

    for sistema in SISTEMAS:
        # Passo 1: ligar à fonte e ler o catálogo.
        con = ligar(sistema)
        cur = con.cursor()
        motor = BASES[sistema]["motor"]
        esquema = nome_do_esquema(sistema)

        tabelas = lista_de_tabelas(cur, esquema)
        pks = chaves_primarias(cur, esquema)
        fks = chaves_estrangeiras(cur, esquema, motor)

        colunas_por_tabela = {}
        for tabela in tabelas:
            colunas_por_tabela[tabela] = colunas_da_tabela(cur, esquema, tabela, motor)

        con.close()

        # Passo 2: escrever o diagrama e o dicionário desta fonte.
        print(f"## Fonte {sistema} ({motor})")
        print()
        escrever_diagrama(tabelas, colunas_por_tabela, pks, fks)
        escrever_dicionario(tabelas, colunas_por_tabela, pks, fks)


if __name__ == "__main__":
    main()
