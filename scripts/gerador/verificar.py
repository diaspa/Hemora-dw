"""Confere os CSV gerados: integridade entre sistemas e padrões de negócio pedidos ao gerador.

Como correr, na pasta Hemora-dw (depois de gerar_historico.py):
    python scripts/gerador/verificar.py
"""
from pathlib import Path

import pandas as pd

PASTA = Path(__file__).resolve().parent.parent.parent / "dados" / "fontes"


def ler(sistema, tabela):
    nulos = ["\\N"] if sistema == "pedidos" else [""]
    return pd.read_csv(PASTA / sistema / f"{tabela}.csv", na_values=nulos, keep_default_na=False, low_memory=False)


dadores, atend, susp, dadivas = (ler("dadores", t) for t in ["dadores", "atendimentos", "suspensoes", "dadivas"])
rec, uni_lab, pool = (ler("laboratorio", t) for t in ["rececoes", "unidades", "pool_plaquetas"])
uni_inv, mov, exp_uni = (ler("inventario", t) for t in ["unidades", "movimentos", "expedicao_unidades"])
pedidos, linhas = ler("pedidos", "pedidos"), ler("pedidos", "linhas_pedido")

falhas = []


def confere(descricao, condicao):
    print(f"  [{'ok' if condicao else 'FALHA'}] {descricao}")
    if not condicao:
        falhas.append(descricao)


print("Integridade entre sistemas")
confere("todas as receções do laboratório têm dádiva no SGDD", rec.num_dadiva.isin(dadivas.num_dadiva).all())
confere("todas as unidades do inventário existem no laboratório como LIBERADA",
        uni_inv.cod_unidade.isin(uni_lab.loc[uni_lab.estado == "LIBERADA", "cod_unidade"]).all())
confere("cada linha expedida existe no sistema de pedidos", exp_uni.id_linha_pedido.isin(linhas.id_linha).all())
confere("nenhuma unidade expedida duas vezes", exp_uni.cod_unidade.is_unique)
confere("cada unidade tem exatamente uma ENTRADA",
        (mov[mov.tipo_movimento == "ENTRADA"].cod_unidade.value_counts() == 1).all()
        and mov[mov.tipo_movimento == "ENTRADA"].cod_unidade.nunique() == len(uni_inv))
confere("nenhuma unidade sai mais do que uma vez", (mov[mov.tipo_movimento != "ENTRADA"].cod_unidade.value_counts() == 1).all())
confere("nada é expedido depois da validade",
        (pd.to_datetime(mov.merge(uni_inv, on="cod_unidade").query("tipo_movimento == 'EXPEDICAO'").data_hora).dt.normalize()
         <= pd.to_datetime(mov.merge(uni_inv, on="cod_unidade").query("tipo_movimento == 'EXPEDICAO'").data_validade)).all())
datas = pd.concat([pd.to_datetime(mov.data_hora), pd.to_datetime(atend.updated_at), pd.to_datetime(pedidos.updated_at),
                   pd.to_datetime(uni_lab.updated_at), pd.to_datetime(susp.created_at)])
confere("nenhuma data depois da fotografia (2026-12-01 00:00)", datas.max() < pd.Timestamp("2026-12-01"))

print("\nVolumes")
atend["ano"] = pd.to_datetime(atend.data_hora_chegada).dt.year
print(f"  dadores registados: {len(dadores):,}")
ultimos12 = atend[(pd.to_datetime(atend.data_hora_chegada) >= "2025-12-01") & (atend.resultado != "SUSPENSA")]
print(f"  dadores ativos (doaram nos últimos 12 meses): {ultimos12.id_dador.nunique():,}")
print(f"  atendimentos por ano: {atend.groupby('ano').size().to_dict()}")
print(f"  taxa de suspensão na triagem: {(atend.resultado == 'SUSPENSA').mean():.1%}")
print(f"  dádivas incompletas: {(~dadivas.completa).mean():.1%}")
print("  unidades por componente e estado (laboratório):")
print(uni_lab.pivot_table(index="cod_componente", columns="estado", values="cod_unidade", aggfunc="count", fill_value=0).to_string())

print("\nProcura vs expedição de glóbulos vermelhos por grupo (pedidos não cancelados nem pendentes)")
lin = linhas.merge(pedidos[["num_pedido", "estado", "data_hora_pedido"]], on="num_pedido")
lin = lin[~lin.estado.isin(["CANCELADO", "PENDENTE"]) & (pd.to_datetime(lin.data_hora_pedido) >= "2025-01-01")]   # sem o arranque
enviadas = exp_uni.groupby("id_linha_pedido").size().rename("expedidas")
lin = lin.merge(enviadas, left_on="id_linha", right_index=True, how="left").fillna({"expedidas": 0})
gv = lin[lin.produto == "CE"].groupby("grupo")[["quantidade", "expedidas"]].sum()
gv["satisfacao"] = (gv.expedidas / gv.quantidade).map("{:.1%}".format)
print(gv.to_string())

print("\nSatisfação de O- por mês (glóbulos vermelhos): deve cair em agosto")
o_neg = lin[(lin.produto == "CE") & (lin.grupo == "O-")].copy()
o_neg["mes"] = pd.to_datetime(o_neg.data_hora_pedido).dt.strftime("%Y-%m")
mensal = o_neg.groupby("mes")[["quantidade", "expedidas"]].sum()
print((mensal.expedidas / mensal.quantidade).map("{:.0%}".format).to_string())

print("\nDestino final das unidades no inventário (desperdício = expiradas + descartadas)")
destino = uni_inv.pivot_table(index="cod_componente", columns="estado_atual", values="cod_unidade", aggfunc="count", fill_value=0)
destino["desperdicio"] = ((destino.get("EXPIRADA", 0) + destino.get("DESCARTADA", 0)) / destino.sum(axis=1)).map("{:.1%}".format)
print(destino.to_string())
gv_inv = uni_inv[uni_inv.cod_componente == "GV"]
exp_gv = gv_inv.groupby("grupo_sanguineo").estado_atual.apply(lambda s: (s == "EXPIRADA").mean())
print("  glóbulos vermelhos expirados por grupo:", exp_gv.map("{:.1%}".format).to_dict())
plq = uni_inv[uni_inv.cod_componente == "PLQ"].merge(mov[mov.tipo_movimento == "EXPIRACAO"], on="cod_unidade")
dias = pd.to_datetime(plq.data_hora).dt.day_name().value_counts()
print("  plaquetas expiradas por dia da semana:", dias.to_dict())

print(f"\n{'Tudo certo.' if not falhas else f'{len(falhas)} verificação(ões) falharam.'}")
