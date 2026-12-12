"""Simula o dia 2026-12-01 nas 4 fontes, para a demonstração de CDC e SCD2.

O histórico do gerador acaba a 2026-11-30. Este programa escreve nas fontes o que aconteceu no dia
seguinte, com casos fixos e fáceis de seguir. Corre-se entre duas extrações:

    docker compose run --rm --build extracao                        # 1.ª fotografia (carga inicial)
    docker compose run --rm --build extracao python simular_dia.py  # o dia 1 de dezembro
    docker compose run --rm --build extracao                        # 2.ª fotografia

Casos simulados (todos com valores fixos, para a demonstração ser reproduzível):

  SGDD  inserções  sessão no Centro de Colheita de Leiria com 5 atendimentos (4 dádivas, 1 suspensão)
        alterações dador A (110247) muda de Coimbra para Leiria e depois doa   -> SCD2, região
                   dador B (107013) é suspenso na triagem                      -> SCD2, elegibilidade
                   dador C (111303) muda de telefone                           -> SCD1, sem versão nova
  SIL   inserções  receção e unidades em QUARENTENA das 4 dádivas do dia
                   análises das dádivas colhidas a 29/11
        alterações as unidades dessas dádivas passam de QUARENTENA a LIBERADA
  SGI   inserções  as unidades liberadas entram em stock (movimento ENTRADA)
                   expedição do pedido 8053 (movimentos EXPEDICAO)
        alterações unidades expedidas -> EXPEDIDA; as que expiram hoje -> EXPIRADA
  SGPH  inserções  2 pedidos novos, PENDENTE
        alterações o pedido 8053 passa de PENDENTE a SATISFEITO
        remoções   a linha 45536 do pedido 8053 é apagada (o hospital retirou-a)

Só pode correr uma vez: se já houver uma sessão de colheita a 2026-12-01, não faz nada.
Para repetir a demonstração do zero, apagam-se os volumes das fontes (docker compose down -v)
e volta-se a arrancar tudo.

As 4 fontes são bases separadas, por isso não há uma transação única entre elas: cada uma tem
a sua, e só se grava (commit) no fim, depois de tudo ter corrido bem. Se algo falhar antes,
nada é gravado em nenhuma fonte.
"""

from collections import Counter
from datetime import date, datetime, timedelta

from ligacoes import ligar

DIA = date(2026, 12, 1)


def hora(hh, mm, ss=0):
    """Um instante do dia simulado."""
    return datetime(DIA.year, DIA.month, DIA.day, hh, mm, ss)


# ---------------------------------------------------------------- casos da demonstração
DADOR_MUDA_CONCELHO = 110247      # dador A: Coimbra (0603) -> Leiria (1009), e doa a seguir
DADOR_SUSPENSO = 107013           # dador B: hemoglobina baixa na triagem
DADOR_MUDA_TELEFONE = 111303      # dador C: só o telefone muda

POSTO_DA_SESSAO = 3               # Centro de Colheita de Leiria (posto fixo, 08:00-15:00)

# Quem doa hoje: (id_dador, chegada, triagem, início da colheita, duração em min, volume ml,
#                 médico, peso, hemoglobina, tensão sistólica, tensão diastólica)
DADIVAS_DO_DIA = [
    (108298, hora(9, 10), hora(9, 20), hora(9, 32), 9.5, 455, "MED03", 81.2, 15.4, 128, 79),
    (DADOR_MUDA_CONCELHO, hora(10, 5), hora(10, 14), hora(10, 27), 10.2, 458, "MED03", 77.6, 14.9, 121, 76),
    (105641, hora(11, 20), hora(11, 31), hora(11, 44), 8.9, 452, "MED07", 88.0, 16.1, 133, 84),
    (107478, hora(13, 40), hora(13, 49), hora(14, 1), 9.7, 457, "MED07", 72.5, 14.6, 118, 72),
]
# A suspensão: (id_dador, chegada, triagem, médico, peso, hemoglobina, sistólica, diastólica)
SUSPENSAO_DO_DIA = (DADOR_SUSPENSO, hora(12, 2), hora(12, 12), "MED07", 70.3, 12.1, 124, 78)
MOTIVO_SUSPENSAO, DIAS_SUSPENSAO = "Hemoglobina baixa", 90

PEDIDO_A_SATISFAZER = 8053        # o único pedido PENDENTE na fotografia de 2026-12-01 00:00
LINHA_RETIRADA = 45536            # linha 6 desse pedido (PFC O-, 1 unidade)
HORA_EXPEDICAO = hora(15, 30)

PEDIDOS_NOVOS = [  # (hospital, hora, urgência, observações, [(produto, grupo, quantidade)])
    ("H01", hora(10, 12), 1, None, [("CE", "A+", 4), ("CE", "O+", 3), ("PFC", "A+", 2)]),
    ("H03", hora(16, 45), 2, "Hemorragia digestiva", [("CE", "O-", 2)]),
]

VALIDADE_DIAS = {"GV": 42, "PLAS": 365}
COMPONENTE_DO_PRODUTO = {"CE": "GV", "PFC": "PLAS", "CP": "PLQ"}
CENTRO_DA_REGIAO = {"Região de Coimbra": 1, "Região de Aveiro": 1, "Região de Leiria": 2}
TECNICOS = ["TL01", "TL02", "TL03", "TL04", "TL05", "TL06"]


def grupo_lab(abo, rh):
    """Formato do laboratório: 'A POS', 'O NEG'."""
    return f"{abo} {'POS' if rh == '+' else 'NEG'}"


def grupo_inventario(grupo):
    """'A POS' (laboratório) -> 'A+' (inventário)."""
    abo, rh = grupo.split()
    return abo + ("+" if rh == "POS" else "-")


# ---------------------------------------------------------------- SGPH (parte 1)
def sgph_retirar_linha(cur):
    """O hospital retira uma linha do pedido pendente. Devolve as linhas que ficam."""
    cur.execute("DELETE FROM linhas_pedido WHERE id_linha = %s AND num_pedido = %s",
                (LINHA_RETIRADA, PEDIDO_A_SATISFAZER))
    if cur.rowcount != 1:
        raise RuntimeError(f"A linha {LINHA_RETIRADA} do pedido {PEDIDO_A_SATISFAZER} não existe.")
    cur.execute("UPDATE pedidos SET updated_at = %s WHERE num_pedido = %s",
                (hora(8, 40), PEDIDO_A_SATISFAZER))
    cur.execute("""SELECT p.cod_hospital, l.id_linha, l.produto, l.grupo, l.quantidade
                   FROM linhas_pedido l JOIN pedidos p USING (num_pedido)
                   WHERE l.num_pedido = %s ORDER BY l.num_linha""", (PEDIDO_A_SATISFAZER,))
    return cur.fetchall()


# ---------------------------------------------------------------- SGDD
def sgdd(cur):
    """Escreve o dia no SGDD. Devolve as dádivas novas: [(num_dadiva, grupo_lab, fim, volume)]."""
    # Mudanças nos dadores, antes da sessão (o dador A muda de casa e só depois vai doar).
    cur.execute("""UPDATE dadores SET cod_concelho = '1009', morada = 'Rua Barão de Viamonte, 31',
                   updated_at = %s WHERE id_dador = %s""", (hora(8, 30), DADOR_MUDA_CONCELHO))
    cur.execute("UPDATE dadores SET telefone = '912 345 678', updated_at = %s WHERE id_dador = %s",
                (hora(9, 0), DADOR_MUDA_TELEFONE))

    cur.execute("""INSERT INTO sessoes_colheita (id_posto, data_sessao, hora_inicio, hora_fim, estado)
                   VALUES (%s, %s, '08:00', '15:00', 'REALIZADA') RETURNING id_sessao""",
                (POSTO_DA_SESSAO, DIA))
    id_sessao = cur.fetchone()[0]

    cur.execute("SELECT MAX(num_dadiva) FROM dadivas WHERE num_dadiva LIKE %s", (f"HM{DIA:%y}%",))
    sequencia = int(cur.fetchone()[0][4:])

    novas = []
    for (id_dador, chegada, triagem, inicio, duracao, volume, medico, peso, hb, sis, dia) in DADIVAS_DO_DIA:
        fim = inicio + timedelta(minutes=duracao)
        cur.execute("""INSERT INTO atendimentos (id_sessao, id_dador, data_hora_chegada, resultado, created_at, updated_at)
                       VALUES (%s, %s, %s, 'COMPLETA', %s, %s) RETURNING id_atendimento""",
                    (id_sessao, id_dador, chegada, chegada, fim))
        id_atendimento = cur.fetchone()[0]
        cur.execute("""INSERT INTO triagens (id_atendimento, data_hora_triagem, cod_medico, peso_kg, hemoglobina_g_dl,
                                             tensao_sistolica, tensao_diastolica, apto, motivo_inaptidao)
                       VALUES (%s, %s, %s, %s, %s, %s, %s, TRUE, NULL)""",
                    (id_atendimento, triagem, medico, peso, hb, sis, dia))
        sequencia += 1
        num_dadiva = f"HM{DIA:%y}{sequencia:06d}"
        cur.execute("""INSERT INTO dadivas (num_dadiva, id_atendimento, data_hora_inicio, duracao_min, volume_ml, completa, created_at)
                       VALUES (%s, %s, %s, %s, %s, TRUE, %s)""",
                    (num_dadiva, id_atendimento, inicio, duracao, volume, fim))
        cur.execute("SELECT grupo_abo, fator_rh FROM dadores WHERE id_dador = %s", (id_dador,))
        novas.append((num_dadiva, grupo_lab(*cur.fetchone()), fim, volume))

    # A suspensão: triagem inapta, atendimento SUSPENSA, suspensão temporária, dador SUSPENSO_TEMP.
    id_dador, chegada, triagem, medico, peso, hb, sis, dia = SUSPENSAO_DO_DIA
    cur.execute("""INSERT INTO atendimentos (id_sessao, id_dador, data_hora_chegada, resultado, created_at, updated_at)
                   VALUES (%s, %s, %s, 'SUSPENSA', %s, %s) RETURNING id_atendimento""",
                (id_sessao, id_dador, chegada, chegada, triagem + timedelta(minutes=15)))
    id_atendimento = cur.fetchone()[0]
    cur.execute("""INSERT INTO triagens (id_atendimento, data_hora_triagem, cod_medico, peso_kg, hemoglobina_g_dl,
                                         tensao_sistolica, tensao_diastolica, apto, motivo_inaptidao)
                   VALUES (%s, %s, %s, %s, %s, %s, %s, FALSE, %s)""",
                (id_atendimento, triagem, medico, peso, hb, sis, dia, MOTIVO_SUSPENSAO))
    cur.execute("""INSERT INTO suspensoes (id_dador, id_atendimento, tipo, motivo, data_inicio, data_fim, created_at)
                   VALUES (%s, %s, 'TEMPORARIA', %s, %s, %s, %s)""",
                (id_dador, id_atendimento, MOTIVO_SUSPENSAO, DIA, DIA + timedelta(days=DIAS_SUSPENSAO), triagem))
    cur.execute("UPDATE dadores SET estado_elegibilidade = 'SUSPENSO_TEMP', updated_at = %s WHERE id_dador = %s",
                (triagem, id_dador))
    return novas


def sgdd_regioes(cur, nums_dadiva):
    """Região da sessão onde cada dádiva foi colhida (decide o centro de armazenamento)."""
    cur.execute("""SELECT d.num_dadiva, c.regiao
                   FROM dadivas d
                   JOIN atendimentos a USING (id_atendimento)
                   JOIN sessoes_colheita s USING (id_sessao)
                   JOIN postos_colheita p USING (id_posto)
                   JOIN concelhos c ON c.cod_concelho = p.cod_concelho
                   WHERE d.num_dadiva = ANY(%s)""", (list(nums_dadiva),))
    return dict(cur.fetchall())


# ---------------------------------------------------------------- SIL
def sil(cur, novas):
    """Receções e unidades das dádivas de hoje; análises e liberação das dádivas de 29/11.
    Devolve as unidades liberadas: [(cod_unidade, componente, grupo_lab, validade, num_dadiva, liberacao)]."""
    for num_dadiva, grupo, fim, volume in novas:
        rececao = fim + timedelta(hours=2)
        cur.execute("""INSERT INTO rececoes (num_dadiva, data_hora_rececao, volume_ml, conforme, observacoes)
                       VALUES (%s, %s, %s, TRUE, NULL)""", (num_dadiva, rececao, volume))
        producao = rececao + timedelta(hours=3)
        for comp, sufixo, vol in [("GV", "-GV", 281), ("PLAS", "-PF", 249)]:
            cur.execute("""INSERT INTO unidades (cod_unidade, cod_componente, num_dadiva, grupo_sanguineo, volume_ml,
                                                 data_colheita, data_producao, data_validade, estado, updated_at)
                           VALUES (%s, %s, %s, %s, %s, %s, %s, %s, 'QUARENTENA', %s)""",
                        (num_dadiva + sufixo, comp, num_dadiva, grupo, vol, DIA, producao,
                         DIA + timedelta(days=VALIDADE_DIAS[comp]), producao))

    # Saem hoje os resultados das dádivas colhidas a 29/11, que estavam em quarentena.
    cur.execute("""SELECT num_dadiva, cod_unidade, cod_componente, grupo_sanguineo, data_validade
                   FROM unidades
                   WHERE estado = 'QUARENTENA' AND data_colheita = %s AND cod_componente IN ('GV', 'PLAS')
                   ORDER BY num_dadiva, cod_componente""", (DIA - timedelta(days=2),))
    por_dadiva = {}
    for num_dadiva, cod, comp, grupo, validade in cur.fetchall():
        por_dadiva.setdefault(num_dadiva, []).append((cod, comp, grupo, validade))

    liberadas = []
    for i, (num_dadiva, unidades) in enumerate(por_dadiva.items()):
        inicio = hora(8, 0) + timedelta(minutes=4 * i)
        ultimo = inicio
        for j, teste in enumerate(["ABO_RH", "VIH", "VHB", "VHC", "SIFILIS"]):
            quando = inicio + timedelta(minutes=5 * j)
            ultimo = max(ultimo, quando)
            resultado = unidades[0][2] if teste == "ABO_RH" else "NEGATIVO"
            cur.execute("""INSERT INTO analises (num_dadiva, tipo_teste, resultado, data_hora_resultado, cod_tecnico)
                           VALUES (%s, %s, %s, %s, %s)""",
                        (num_dadiva, teste, resultado, quando, TECNICOS[(i + j) % len(TECNICOS)]))
        liberacao = ultimo + timedelta(hours=2)
        cur.execute("""UPDATE unidades SET estado = 'LIBERADA', data_liberacao = %s, updated_at = %s
                       WHERE num_dadiva = %s AND estado = 'QUARENTENA' AND cod_componente IN ('GV', 'PLAS')""",
                    (liberacao, liberacao, num_dadiva))
        liberadas.extend((cod, comp, grupo, validade, num_dadiva, liberacao) for cod, comp, grupo, validade in unidades)
    return liberadas


# ---------------------------------------------------------------- SGI
def sgi(cur, liberadas, regioes, linhas_pedido):
    """Entradas em stock, expedição do pedido e expirações do dia. Devolve um resumo."""
    for cod, comp, grupo, validade, num_dadiva, liberacao in liberadas:
        centro = CENTRO_DA_REGIAO[regioes[num_dadiva]]
        cur.execute("""INSERT INTO unidades (cod_unidade, cod_componente, grupo_sanguineo, data_validade, id_centro,
                                             data_entrada, estado_atual, updated_at)
                       VALUES (%s, %s, %s, %s, %s, %s, 'DISPONIVEL', %s)""",
                    (cod, comp, grupo_inventario(grupo), validade, centro, liberacao, liberacao))
        cur.execute("""INSERT INTO movimentos (cod_unidade, tipo_movimento, data_hora, id_centro)
                       VALUES (%s, 'ENTRADA', %s, %s)""", (cod, liberacao, centro))

    # Expedição: para cada linha, as unidades do mesmo componente e grupo que expiram primeiro.
    # Só conta o stock que já estava disponível antes de hoje e que não expira hoje.
    escolhidas = []
    for cod_hospital, id_linha, produto, grupo, quantidade in linhas_pedido:
        cur.execute("""SELECT cod_unidade, id_centro FROM unidades
                       WHERE estado_atual = 'DISPONIVEL' AND cod_componente = %s AND grupo_sanguineo = %s
                         AND data_validade > %s AND data_entrada < %s
                       ORDER BY data_validade, cod_unidade LIMIT %s""",
                    (COMPONENTE_DO_PRODUTO[produto], grupo, DIA, DIA, quantidade))
        unidades = cur.fetchall()
        if len(unidades) < quantidade:
            raise RuntimeError(f"Stock insuficiente para a linha {id_linha} ({produto} {grupo} x{quantidade}).")
        escolhidas.extend((cod, centro, id_linha) for cod, centro in unidades)

    centro_exp = Counter(centro for _, centro, _ in escolhidas).most_common(1)[0][0]
    cur.execute("""INSERT INTO expedicoes (cod_hospital, num_pedido, id_centro, data_hora_expedicao)
                   VALUES (%s, %s, %s, %s) RETURNING id_expedicao""",
                (linhas_pedido[0][0], PEDIDO_A_SATISFAZER, centro_exp, HORA_EXPEDICAO))
    id_expedicao = cur.fetchone()[0]
    for cod, centro, id_linha in escolhidas:
        cur.execute("INSERT INTO expedicao_unidades (id_expedicao, cod_unidade, id_linha_pedido) VALUES (%s, %s, %s)",
                    (id_expedicao, cod, id_linha))
        cur.execute("""INSERT INTO movimentos (cod_unidade, tipo_movimento, data_hora, id_centro, id_expedicao)
                       VALUES (%s, 'EXPEDICAO', %s, %s, %s)""", (cod, HORA_EXPEDICAO, centro, id_expedicao))
        cur.execute("UPDATE unidades SET estado_atual = 'EXPEDIDA', updated_at = %s WHERE cod_unidade = %s",
                    (HORA_EXPEDICAO, cod))

    # Fim do dia: o que expira hoje e não saiu.
    cur.execute("""SELECT cod_unidade, id_centro FROM unidades
                   WHERE estado_atual = 'DISPONIVEL' AND data_validade <= %s""", (DIA,))
    expiradas = cur.fetchall()
    for cod, centro in expiradas:
        cur.execute("""INSERT INTO movimentos (cod_unidade, tipo_movimento, data_hora, id_centro, motivo)
                       VALUES (%s, 'EXPIRACAO', %s, %s, 'Prazo de validade ultrapassado')""",
                    (cod, hora(23, 54), centro))
        cur.execute("UPDATE unidades SET estado_atual = 'EXPIRADA', updated_at = %s WHERE cod_unidade = %s",
                    (hora(23, 54), cod))
    return {"entradas": len(liberadas), "expedidas": len(escolhidas), "expiradas": len(expiradas),
            "id_expedicao": id_expedicao}


# ---------------------------------------------------------------- SGPH (parte 2)
def sgph_fechar_dia(cur):
    """O pedido expedido fica satisfeito; entram os pedidos novos do dia."""
    cur.execute("UPDATE linhas_pedido SET estado_linha = 'SATISFEITA' WHERE num_pedido = %s", (PEDIDO_A_SATISFAZER,))
    cur.execute("UPDATE pedidos SET estado = 'SATISFEITO', updated_at = %s WHERE num_pedido = %s",
                (HORA_EXPEDICAO, PEDIDO_A_SATISFAZER))
    novos = []
    for hospital, quando, urgencia, obs, linhas in PEDIDOS_NOVOS:
        cur.execute("""INSERT INTO pedidos (cod_hospital, data_hora_pedido, urgencia, estado, observacoes, created_at, updated_at)
                       VALUES (%s, %s, %s, 'PENDENTE', %s, %s, %s)""",
                    (hospital, quando, urgencia, obs, quando, quando))
        num_pedido = cur.lastrowid
        for n, (produto, grupo, quantidade) in enumerate(linhas, start=1):
            cur.execute("""INSERT INTO linhas_pedido (num_pedido, num_linha, produto, grupo, quantidade, estado_linha)
                           VALUES (%s, %s, %s, %s, %s, 'PENDENTE')""", (num_pedido, n, produto, grupo, quantidade))
        novos.append(num_pedido)
    return novos


# ---------------------------------------------------------------- programa
def main():
    con = {s: ligar(s) for s in ["sgdd", "sil", "sgi", "sgph"]}
    cur = {s: c.cursor() for s, c in con.items()}

    cur["sgdd"].execute("SELECT COUNT(*) FROM sessoes_colheita WHERE data_sessao = %s", (DIA,))
    if cur["sgdd"].fetchone()[0]:
        print(f"O dia {DIA} já foi simulado. Para repetir, recria as fontes (docker compose down -v).")
        return

    try:
        linhas_pedido = sgph_retirar_linha(cur["sgph"])
        novas = sgdd(cur["sgdd"])
        liberadas = sil(cur["sil"], novas)
        regioes = sgdd_regioes(cur["sgdd"], {u[4] for u in liberadas})
        resumo_sgi = sgi(cur["sgi"], liberadas, regioes, linhas_pedido)
        pedidos_novos = sgph_fechar_dia(cur["sgph"])
        for c in con.values():
            c.commit()
    except Exception:
        for c in con.values():
            c.rollback()
        print("Erro: nada foi gravado nas fontes.")
        raise
    finally:
        for c in con.values():
            c.close()

    print(f"Dia {DIA} simulado.")
    print(f"  sgdd  dador {DADOR_MUDA_CONCELHO} mudou para Leiria e doou; dador {DADOR_SUSPENSO} suspenso; "
          f"dador {DADOR_MUDA_TELEFONE} mudou de telefone; {len(novas)} dádivas novas")
    print(f"  sil   {len(novas) * 2} unidades em quarentena; {len(liberadas)} unidades liberadas")
    print(f"  sgi   {resumo_sgi['entradas']} entradas; expedição {resumo_sgi['id_expedicao']} com "
          f"{resumo_sgi['expedidas']} unidades; {resumo_sgi['expiradas']} expiradas")
    print(f"  sgph  linha {LINHA_RETIRADA} apagada; pedido {PEDIDO_A_SATISFAZER} satisfeito; "
          f"pedidos novos {pedidos_novos}")


if __name__ == "__main__":
    main()
