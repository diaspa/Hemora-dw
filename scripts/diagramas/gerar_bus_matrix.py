# -*- coding: utf-8 -*-
"""Gera a bus matrix da Gold: que dimensoes cada tabela de factos usa.

Correr:  py -3 scripts/diagramas/gerar_bus_matrix.py
Saida :  documentos de apoio/docs/gold/diagramas/bus-matrix.png

As ligacoes abaixo foram lidas das chaves estrangeiras reais da base, com:
  SELECT cl.relname, string_agg(DISTINCT rf.relname, ',' ORDER BY rf.relname)
  FROM pg_constraint c
  JOIN pg_class cl ON cl.oid = c.conrelid
  JOIN pg_class rf ON rf.oid = c.confrelid
  JOIN pg_namespace n ON n.oid = cl.relnamespace
  WHERE c.contype = 'f' AND n.nspname = 'gold' AND cl.relname LIKE 'fact_%'
  GROUP BY cl.relname;
Se a Gold mudar, voltar a correr essa consulta e actualizar LIGACOES.
"""
import os
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle

LIGACOES = {
    "fact_check_in": "dim_dador,dim_data,dim_hora,dim_ponto_recolha",
    "fact_triagem": "dim_dador,dim_data,dim_hora,dim_ponto_recolha,dim_profissional,dim_resultado_triagem",
    "fact_colheita": "dim_dador,dim_data,dim_estado_dadiva,dim_grupo_sanguineo,dim_hora,dim_ponto_recolha",
    "fact_check_out": "dim_dador,dim_data,dim_hora,dim_ponto_recolha,dim_resultado_atendimento",
    "fact_suspensao": "dim_dador,dim_data,dim_motivo_suspensao",
    "fact_dadiva": "dim_conformidade,dim_dador,dim_data,dim_estado_dadiva,dim_grupo_sanguineo,dim_hora,dim_ponto_recolha,dim_resultado_atendimento,dim_resultado_triagem",
    "fact_envio": "dim_data,dim_grupo_sanguineo,dim_hora,dim_ponto_recolha",
    "fact_chegada": "dim_conformidade,dim_data,dim_grupo_sanguineo,dim_hora,dim_ponto_recolha",
    "fact_analise": "dim_data,dim_grupo_sanguineo,dim_hora,dim_profissional,dim_teste",
    "fact_reparticao": "dim_data,dim_grupo_sanguineo,dim_hora,dim_tipo_produto",
    "fact_embalagem": "dim_data,dim_estado_unidade,dim_grupo_sanguineo,dim_hora,dim_tipo_produto",
    "fact_registo_stock": "dim_data,dim_grupo_sanguineo,dim_hora,dim_local,dim_tipo_produto",
    "fact_processamento_produto": "dim_conformidade,dim_data,dim_estado_unidade,dim_grupo_sanguineo,dim_hora,dim_local,dim_ponto_recolha,dim_tipo_produto",
    "fact_pedido_hospital": "dim_data,dim_grupo_sanguineo,dim_hora,dim_local,dim_tipo_produto,dim_urgencia",
    "fact_snapshot_pedidos": "dim_data,dim_estado_linha,dim_grupo_sanguineo,dim_local,dim_tipo_produto,dim_urgencia",
    "fact_distribuicao_envio": "dim_data,dim_grupo_sanguineo,dim_hora,dim_local,dim_tipo_produto",
    "fact_atualizacao_stock": "dim_data,dim_grupo_sanguineo,dim_hora,dim_local,dim_tipo_movimento,dim_tipo_produto",
    "fact_chegada_hospital": "dim_data,dim_hora,dim_local,dim_urgencia",
    "fact_gestao_pedidos": "dim_data,dim_estado_linha,dim_grupo_sanguineo,dim_hora,dim_local,dim_tipo_produto,dim_urgencia",
    "fact_stock_diario": "dim_data,dim_grupo_sanguineo,dim_local,dim_tipo_produto",
    "fact_cobertura_mensal": "dim_data,dim_grupo_sanguineo,dim_tipo_produto",
}

CADEIAS = [
    ("Cadeia 1 - a dadiva", ["fact_check_in", "fact_triagem", "fact_colheita",
                             "fact_check_out", "fact_suspensao", "fact_dadiva"]),
    ("Cadeia 2 - o produto", ["fact_envio", "fact_chegada", "fact_analise",
                              "fact_reparticao", "fact_embalagem", "fact_registo_stock",
                              "fact_processamento_produto"]),
    ("Cadeia 3 - o pedido", ["fact_pedido_hospital", "fact_snapshot_pedidos",
                             "fact_distribuicao_envio", "fact_atualizacao_stock",
                             "fact_chegada_hospital", "fact_gestao_pedidos",
                             "fact_stock_diario"]),
    ("Agregada", ["fact_cobertura_mensal"]),
]
PRINCIPAIS = {"fact_dadiva", "fact_processamento_produto", "fact_gestao_pedidos"}

CARMIM = "#8C1D18"
AZUL = "#1F3A5F"
VERDE = "#1C6B4A"
CINZA = "#8A94A6"
TEXTO = "#1A1A1A"

# as dimensoes aparecem da mais partilhada para a menos partilhada
usos = {}
for dims in LIGACOES.values():
    for d in dims.split(","):
        usos[d] = usos.get(d, 0) + 1
dimensoes = sorted(usos, key=lambda d: (-usos[d], d))
CONFORMES = {d for d in dimensoes if usos[d] >= 5}

linhas = []
for titulo, factos in CADEIAS:
    linhas.append(("cabecalho", titulo))
    for f in factos:
        linhas.append(("facto", f))

n_col = len(dimensoes)
n_lin = len(linhas)
LARG_ROTULO = 5.0
LARG_COL = 0.42
ALT_LIN = 0.30
ALT_CAB = 2.6

larg = LARG_ROTULO + n_col * LARG_COL + 0.6
alt = ALT_CAB + n_lin * ALT_LIN + 0.9

fig, ax = plt.subplots(figsize=(larg, alt))
ax.set_xlim(0, larg)
ax.set_ylim(0, alt)
ax.axis("off")

x0 = LARG_ROTULO
y_topo = alt - ALT_CAB

# cabecalhos das colunas, na vertical
for j, d in enumerate(dimensoes):
    x = x0 + j * LARG_COL + LARG_COL / 2
    cor = VERDE if d in CONFORMES else AZUL
    ax.text(x, y_topo + 0.12, d.replace("dim_", ""), rotation=90,
            ha="center", va="bottom", fontsize=8, color=cor)

# linhas da grelha
for j in range(n_col + 1):
    x = x0 + j * LARG_COL
    ax.plot([x, x], [y_topo, y_topo - n_lin * ALT_LIN], color="#D8DCE3", lw=0.5, zorder=1)

y = y_topo
for tipo, nome in linhas:
    y -= ALT_LIN
    if tipo == "cabecalho":
        ax.add_patch(Rectangle((0.1, y), larg - 0.3, ALT_LIN, facecolor="#EEF1F5",
                               edgecolor="none", zorder=0))
        ax.text(0.25, y + ALT_LIN / 2, nome, ha="left", va="center",
                fontsize=9, color=TEXTO)
        continue
    principal = nome in PRINCIPAIS
    ax.text(x0 - 0.15, y + ALT_LIN / 2, nome, ha="right", va="center",
            fontsize=8.5, color=CARMIM if principal else TEXTO)
    ax.plot([x0, x0 + n_col * LARG_COL], [y, y], color="#D8DCE3", lw=0.5, zorder=1)
    usadas = set(LIGACOES[nome].split(","))
    for j, d in enumerate(dimensoes):
        if d in usadas:
            x = x0 + j * LARG_COL + LARG_COL / 2
            ax.add_patch(Rectangle((x - 0.115, y + ALT_LIN / 2 - 0.085), 0.23, 0.17,
                                   facecolor=CARMIM if principal else CINZA,
                                   edgecolor="none", zorder=2))

ax.plot([x0, x0 + n_col * LARG_COL], [y, y], color="#D8DCE3", lw=0.5, zorder=1)
ax.text(0.1, alt - 0.4, "Hemora - bus matrix da Gold", fontsize=13, color=TEXTO)
ax.text(0.1, alt - 0.75,
        "%d tabelas de factos, %d dimensoes. Verde: dimensao conforme, usada por 5 ou mais factos. "
        "Carmim: tabela principal da cadeia." % (len(LIGACOES), n_col),
        fontsize=8, color="#5A6473")
ax.text(0.1, 0.25, "Gerado de pg_constraint, as chaves estrangeiras reais da base.",
        fontsize=7.5, color="#8A94A6")

destino = os.path.join("documentos de apoio", "docs", "gold", "diagramas")
os.makedirs(destino, exist_ok=True)
caminho = os.path.join(destino, "bus-matrix.png")
fig.savefig(caminho, dpi=200, bbox_inches="tight", facecolor="white")
print("escrito:", caminho)
print("dimensoes por numero de factos que as usam:")
for d in dimensoes:
    print("  %-24s %d" % (d, usos[d]))
