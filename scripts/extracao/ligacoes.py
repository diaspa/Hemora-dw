"""Ligações às 4 fontes e ao armazém.

O programa corre num contentor dentro da rede do docker-compose. Nessa rede, cada contentor
encontra os outros pelo nome do serviço (sgdd, sil, sgi, sgph, dw) e pela porta interna
(5432 no Postgres, 3306 no MySQL). As portas 5433-5436 e 3307 são só para entrar a partir do teu PC.

Uso:
    from ligacoes import ligar
    con = ligar("sgph")

Para testar as 5 ligações:
    docker compose run --rm extracao python ligacoes.py
"""

import os
import psycopg
import pymysql

# Utilizador e password vêm do docker-compose.yml (secção environment do serviço extracao).
UTILIZADOR = os.environ["DB_USER"]
PASSWORD = os.environ["DB_PASSWORD"]

# Para cada sistema: o motor, o nome do serviço no compose, a porta interna e o nome da base.
BASES = {
    "sgdd": {"motor": "postgres", "host": "sgdd", "porta": 5432, "base": "sgdd"},
    "sil":  {"motor": "postgres", "host": "sil",  "porta": 5432, "base": "sil"},
    "sgi":  {"motor": "postgres", "host": "sgi",  "porta": 5432, "base": "sgi"},
    "sgph": {"motor": "mysql",    "host": "sgph", "porta": 3306, "base": "sgph"},
    "dw":   {"motor": "postgres", "host": "dw",   "porta": 5432, "base": "dw"},
}


def ligar(sistema):
    """Abre e devolve uma ligação ao sistema pedido ('sgdd', 'sil', 'sgi', 'sgph' ou 'dw')."""
    b = BASES[sistema]
    if b["motor"] == "postgres":
        return psycopg.connect(
            host=b["host"], port=b["porta"], dbname=b["base"],
            user=UTILIZADOR, password=PASSWORD,
        )
    return pymysql.connect(
        host=b["host"], port=b["porta"], database=b["base"],
        user=UTILIZADOR, password=PASSWORD, charset="utf8mb4",
    )


if __name__ == "__main__":
    # Teste: liga a cada base e conta as tabelas que lá encontra.
    for sistema, b in BASES.items():
        con = ligar(sistema)
        cur = con.cursor()
        if b["motor"] == "postgres":
            esquema = "bronze" if sistema == "dw" else "public"
            cur.execute(
                "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = %s",
                (esquema,),
            )
        else:
            cur.execute(
                "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = %s",
                (b["base"],),
            )
        print(f"{sistema:5} ok  ({cur.fetchone()[0]} tabelas)")
        con.close()
