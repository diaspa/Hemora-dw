"""Cria a estrutura da Silver a partir da Bronze.

Para cada tabela da Bronze cria uma tabela com o mesmo nome no schema silver. Cada tabela
Silver tem as colunas da Bronze mais seis colunas técnicas, que guardam o histórico das alterações.

Esta primeira parte só define a chave de negócio de cada tabela. As chaves vêm do
documentos de apoio/docs/silver-convencoes.md (secção 7).

Corre com:
    docker compose run --rm --build extracao python silver.py
"""

from ligacoes import ligar

# Para cada tabela da Bronze: a lista das colunas que formam a chave de negócio.
# O nome da tabela é <sistema>_<tabela>, igual ao da Bronze.


CHAVES = {
    "sgdd_concelhos": ["cod_concelho"],
    "sgdd_postos_colheita": ["id_posto"],
    "sgdd_dadores": ["id_dador"],
    "sgdd_sessoes_colheita": ["id_sessao"],
    "sgdd_atendimentos": ["id_atendimento"],
    "sgdd_triagens": ["id_triagem"],
    "sgdd_suspensoes": ["id_suspensao"],
    "sgdd_dadivas": ["id_dadiva"],
    "sil_componentes": ["cod_componente"],
    "sil_rececoes": ["id_rececao"],
    "sil_analises": ["id_analise"],
    "sil_unidades": ["cod_unidade"],
    "sil_pool_plaquetas": ["cod_unidade", "num_dadiva"],
    "sgi_centros": ["id_centro"],
    "sgi_unidades": ["cod_unidade"],
    "sgi_movimentos": ["id_movimento"],
    "sgi_expedicoes": ["id_expedicao"],
    "sgi_expedicao_unidades": ["id_expedicao", "cod_unidade"],
    "sgph_localidades": ["id_localidade"],
    "sgph_hospitais": ["cod_hospital"],
    "sgph_pedidos": ["num_pedido"],
    "sgph_linhas_pedido": ["id_linha"],
}

# Tabela que regista as fotografias da Bronze que já foram processadas.
CONTROLO = """
CREATE TABLE IF NOT EXISTS silver._controlo (
    tabela TEXT NOT NULL,
    extraido_em TIMESTAMP NOT NULL,
    processado_em TIMESTAMP NOT NULL DEFAULT now(),
    PRIMARY KEY (tabela, extraido_em)
)
"""

# Tabela que guarda as linhas recusadas pelas regras de qualidade.
REJEITADOS = """
CREATE TABLE IF NOT EXISTS silver._rejeitados (
    id_rejeitado BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    tabela TEXT NOT NULL,
    extraido_em  TIMESTAMP NOT NULL,
    motivo TEXT NOT NULL,
    linha TEXT NOT NULL
)
"""

# As seis colunas que guardam o histórico em cada tabela da Silver.
COLUNAS_TECNICAS = """
    sk_versao   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    _hash       CHAR(32)  NOT NULL,
    _valido_de  TIMESTAMP NOT NULL,
    _valido_ate TIMESTAMP,
    _operacao   CHAR(1)   NOT NULL,
    _removido   BOOLEAN   NOT NULL DEFAULT FALSE
"""



def ler_bronze(cur):
    """Devolve {tabela: [(coluna, tipo), ...]} com as tabelas e colunas do schema bronze."""
    # Pergunta à base de dados: para cada tabela do schema bronze, que colunas tem e de que tipo.
    # A coluna _extraido_em fica de fora, porque a Silver tem as suas próprias colunas técnicas.
    cur.execute("""
        SELECT c.relname, a.attname, format_type(a.atttypid, a.atttypmod)
        FROM pg_attribute a
        JOIN pg_class c ON c.oid = a.attrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = 'bronze' AND c.relkind = 'r' AND a.attnum > 0
          AND NOT a.attisdropped AND a.attname <> '_extraido_em'
        ORDER BY c.relname, a.attnum
    """)

    # Organiza a resposta: para cada tabela, a lista das suas colunas.
    tabelas = {}
    for tabela, coluna, tipo in cur.fetchall():
        tabelas.setdefault(tabela, []).append((coluna, tipo))
    return tabelas



def sql_criar_tabela(tabela, colunas):
    """Devolve o texto SQL que cria a tabela da Silver com as colunas da Bronze."""
    # Passo 1: começar o texto com o nome da tabela e as colunas técnicas.
    texto = "CREATE TABLE IF NOT EXISTS silver." + tabela + " ("
    texto = texto + COLUNAS_TECNICAS

    # Passo 2: juntar as colunas da Bronze, cada uma com uma vírgula à frente.
    for coluna, tipo in colunas:
        texto = texto + ",\n    " + coluna + " " + tipo

    # Passo 3: fechar o parêntese.
    texto = texto + "\n)"
    return texto



def sql_criar_indice(tabela, chave):
    """Devolve o texto SQL que cria o índice único das versões atuais."""
    # Passo 1: juntar as colunas da chave, separadas por vírgula.
    colunas = ""
    for coluna in chave:
        if colunas != "":
            colunas = colunas + ", "
        colunas = colunas + coluna

    # Passo 2: escrever o índice, só para as linhas com _valido_ate vazio.
    texto = "CREATE UNIQUE INDEX IF NOT EXISTS ix_" + tabela + "_atual"
    texto = texto + " ON silver." + tabela + " (" + colunas + ")"
    texto = texto + " WHERE _valido_ate IS NULL"
    return texto


def main():
    # Passo 1: ligar ao armazém (dw).
    con = ligar("dw")
    cur = con.cursor()

    # Passo 2: ler as tabelas e as colunas da Bronze.
    tabelas = ler_bronze(cur)
    print(len(tabelas), "tabelas na Bronze")

    # Passo 3: confirmar que as tabelas da Bronze e as chaves do CHAVES são as mesmas.
    for tabela in tabelas:
        if tabela not in CHAVES:
            print("Falta a chave de", tabela)

    for tabela in CHAVES:
        if tabela not in tabelas:
            print("Não existe na Bronze:", tabela)
            
    # Passo 4: criar as tabelas auxiliares da Silver.
    cur.execute("CREATE SCHEMA IF NOT EXISTS silver")
    cur.execute(CONTROLO)
    cur.execute(REJEITADOS)
    con.commit()
    print("Tabelas auxiliares criadas")


    # Passo 5: criar as tabelas da Silver, uma por cada tabela da Bronze.
    for tabela in tabelas:
        sql = sql_criar_tabela(tabela, tabelas[tabela])
        cur.execute(sql)
    con.commit()
    print(len(tabelas), "tabelas criadas na Silver")


    # Passo 6: criar o índice único de cada tabela, com a chave de negócio.
    for tabela in CHAVES:
        sql = sql_criar_indice(tabela, CHAVES[tabela])
        cur.execute(sql)
    con.commit()
    print(len(CHAVES), "índices criados na Silver")

    con.close()

if __name__ == "__main__":
    main()