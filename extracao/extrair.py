"""Extração das fontes para a Bronze.

Cada execução tira uma fotografia completa das 22 tabelas das fontes e acrescenta-a à Bronze,
com a coluna _extraido_em igual em todas as linhas dessa fotografia.

A lista de tabelas e de colunas não está escrita aqui: é lida do próprio dw
(as tabelas que o dw/02_bronze_schema.sql criou no schema bronze). Assim, o programa e a Bronze
nunca ficam desencontrados. O nome de cada tabela diz de onde ela vem:
    bronze.sgph_pedidos  ->  sistema sgph, tabela pedidos

Ou grava a fotografia inteira, ou não grava nada: as 22 tabelas são escritas numa só transação.
Se alguma coisa falhar a meio, nada fica gravado e a Bronze não fica com uma fotografia incompleta.

Corre com:
    docker compose run --rm --build extracao
"""

from datetime import datetime

from ligacoes import ligar

SISTEMAS = ["sgdd", "sil", "sgi", "sgph"]


def tabelas_da_bronze(cur_dw):
    """Devolve {tabela_bronze: [colunas]} para todas as tabelas do schema bronze, sem a _extraido_em."""
    cur_dw.execute("""
        SELECT table_name, column_name
        FROM information_schema.columns
        WHERE table_schema = 'bronze' AND column_name <> '_extraido_em'
        ORDER BY table_name, ordinal_position
    """)
    tabelas = {}
    for tabela, coluna in cur_dw.fetchall():
        tabelas.setdefault(tabela, []).append(coluna)
    return tabelas


def main():
    # Passo 1: a hora a que esta extração começou. É a mesma para as 22 tabelas.
    extraido_em = datetime.now()
    print(f"Extração de {extraido_em:%Y-%m-%d %H:%M:%S}")

    con_dw = ligar("dw")
    cur_dw = con_dw.cursor()
    fontes = {sistema: ligar(sistema) for sistema in SISTEMAS}

    try:
        for tabela_bronze, colunas in tabelas_da_bronze(cur_dw).items():
            # "sgph_pedidos" -> sistema "sgph", tabela "pedidos" (corta só no primeiro "_").
            sistema, tabela_fonte = tabela_bronze.split("_", 1)
            lista_colunas = ", ".join(colunas)

            # Passo 2: ler a tabela inteira na fonte, com as colunas pela mesma ordem da Bronze.
            cur_fonte = fontes[sistema].cursor()
            cur_fonte.execute(f"SELECT {lista_colunas} FROM {tabela_fonte}")
            linhas = cur_fonte.fetchall()

            # Passo 3: gravar na Bronze, juntando a hora do passo 1 ao fim de cada linha.
            # Usa o COPY (o mesmo dos scripts de carga das fontes), muito mais rápido que um INSERT
            # por linha: o programa vai mandando as linhas e o Postgres grava-as de uma vez.
            with cur_dw.copy(
                f"COPY bronze.{tabela_bronze} ({lista_colunas}, _extraido_em) FROM STDIN"
            ) as copia:
                for linha in linhas:
                    copia.write_row(linha + (extraido_em,))

            print(f"  {tabela_bronze:28} {len(linhas):>8} linhas")

        # Passo 4: só aqui, com as 22 tabelas escritas, a fotografia fica gravada de vez.
        con_dw.commit()
        print("Fotografia gravada na Bronze.")

    except Exception:
        # Se algo falhou, desfaz tudo o que esta extração escreveu.
        con_dw.rollback()
        print("Erro: a extração foi desfeita, a Bronze ficou como estava.")
        raise

    finally:
        con_dw.close()
        for con in fontes.values():
            con.close()


if __name__ == "__main__":
    main()
