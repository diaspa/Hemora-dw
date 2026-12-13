# -*- coding: utf-8 -*-
"""Gera os diagramas SVG dos star schemas da cadeia da dadiva (Gold do Hemora).

Correr:  py -3 scripts/diagramas/gerar_diagramas.py
Saida :  documentos de apoio/docs/gold/diagramas/<cadeia>/*.svg
"""
import os, html

SAIDA = os.path.join("documentos de apoio", "docs", "gold", "diagramas")

COR_FACT_H = "#8C1D18"      # bordo: tabela de factos
COR_FACT_B = "#FDF4F3"
COR_DIM_H  = "#1F3A5F"      # azul escuro: dimensao
COR_DIM_B  = "#F4F7FB"
COR_CONF_H = "#1C6B4A"      # verde: dimensao conforme (partilhada)
COR_CONF_B = "#F2F9F5"
COR_AGG_H  = "#7A5C12"      # dourado escuro: tabela agregada
COR_AGG_B  = "#FBF6E8"
COR_LINHA  = "#8A94A6"
COR_TXT    = "#1A1A1A"
FONTE = "Segoe UI, Calibri, Helvetica, Arial, sans-serif"

LINHA_H = 19
TITULO_H = 28
PAD = 9


def esc(t):
    return html.escape(str(t))


def caixa(x, y, w, titulo, subtitulo, linhas, cor_h, cor_b):
    """Desenha uma caixa de tabela. Devolve (svg, altura)."""
    sub_h = 17 if subtitulo else 0
    h = TITULO_H + sub_h + len(linhas) * LINHA_H + PAD
    s = []
    s.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="7" '
             f'fill="{cor_b}" stroke="{cor_h}" stroke-width="1.6"/>')
    s.append(f'<path d="M{x} {y+TITULO_H} v-{TITULO_H-7} a7,7 0 0 1 7,-7 h{w-14} '
             f'a7,7 0 0 1 7,7 v{TITULO_H-7} z" fill="{cor_h}"/>')
    s.append(f'<text x="{x+11}" y="{y+19}" font-family="{FONTE}" font-size="13.5" '
             f'font-weight="600" fill="#FFFFFF">{esc(titulo)}</text>')
    yy = y + TITULO_H
    if subtitulo:
        yy += 13
        s.append(f'<text x="{x+11}" y="{yy}" font-family="{FONTE}" font-size="10.5" '
                 f'font-style="italic" fill="#5A6472">{esc(subtitulo)}</text>')
        yy += 4
    for i, (marca, txt) in enumerate(linhas):
        ty = yy + 14 + i * LINHA_H
        if marca:
            s.append(f'<text x="{x+11}" y="{ty}" font-family="{FONTE}" font-size="10.5" '
                     f'font-weight="700" fill="{cor_h}">{esc(marca)}</text>')
        s.append(f'<text x="{x+44}" y="{ty}" font-family="{FONTE}" font-size="11.5" '
                 f'fill="{COR_TXT}">{esc(txt)}</text>')
    return "\n".join(s), h


def desenha_star(star, caminho):
    dims = star["dims"]
    LARG_D, LARG_F = 268, 330
    esq = dims[: (len(dims) + 1) // 2]
    dir_ = dims[(len(dims) + 1) // 2:]

    def altura_col(col):
        tot = 0
        for d in col:
            sub = 17 if d.get("papel") else 0
            tot += TITULO_H + sub + len(d["cols"]) * LINHA_H + PAD + 22
        return tot - 22 if col else 0

    h_esq, h_dir = altura_col(esq), altura_col(dir_)
    sub_f = 17
    h_fact = TITULO_H + sub_f + len(star["cols"]) * LINHA_H + PAD
    agrega = star.get("agrega")
    TOPO = 178 if agrega else 86
    H = TOPO + max(h_esq, h_dir, h_fact) + (84 if agrega else 50)
    W = 40 + LARG_D + 70 + LARG_F + 70 + LARG_D + 40

    fx = 40 + LARG_D + 70
    fy = TOPO + (max(h_esq, h_dir, h_fact) - h_fact) / 2

    corpo, linhas_svg = [], []

    def coluna(col, x, h_col, lado):
        y = TOPO + (max(h_esq, h_dir, h_fact) - h_col) / 2
        for i, d in enumerate(col):
            conf = d.get("conforme")
            svg, h = caixa(x, y, LARG_D, d["nome"], d.get("papel"),
                           d["cols"], COR_CONF_H if conf else COR_DIM_H,
                           COR_CONF_B if conf else COR_DIM_B)
            corpo.append(svg)
            ay = fy + h_fact * (i + 1) / (len(col) + 1)
            if lado == "e":
                x1, x2 = x + LARG_D, fx
            else:
                x1, x2 = x, fx + LARG_F
            linhas_svg.append(
                f'<line x1="{x1}" y1="{y + h/2:.1f}" x2="{x2}" y2="{ay:.1f}" '
                f'stroke="{COR_LINHA}" stroke-width="1.4"/>')
            linhas_svg.append(
                f'<circle cx="{x2}" cy="{ay:.1f}" r="3.2" fill="{COR_LINHA}"/>')
            y += h + 22

    coluna(esq, 40, h_esq, "e")
    coluna(dir_, 40 + LARG_D + 70 + LARG_F + 70, h_dir, "d")

    svg_f, _ = caixa(fx, fy, LARG_F, star["fact"], star["tipo"], star["cols"],
                     COR_AGG_H if agrega else COR_FACT_H,
                     COR_AGG_B if agrega else COR_FACT_B)

    out = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H:.0f}" '
           f'viewBox="0 0 {W} {H:.0f}">',
           f'<rect width="{W}" height="{H:.0f}" fill="#FFFFFF"/>',
           f'<text x="40" y="36" font-family="{FONTE}" font-size="19" font-weight="700" '
           f'fill="{COR_TXT}">{esc(star["titulo"])}</text>',
           f'<text x="40" y="58" font-family="{FONTE}" font-size="12.5" fill="#5A6472">'
           f'Grao: {esc(star["grao"])}</text>',
           f'<text x="40" y="75" font-family="{FONTE}" font-size="12.5" fill="#5A6472">'
           f'Origem: {esc(star["origem"])}</text>']
    if agrega:
        lw, gap_a = 236, 26
        total = len(agrega) * lw + (len(agrega) - 1) * gap_a
        ax0 = fx + LARG_F / 2 - total / 2
        destino_y = fy
        pousa = [0.28, 0.72]
        fundo_o = 96
        for i, (nome_o, grao_o, produz) in enumerate(agrega):
            bx = ax0 + i * (lw + gap_a)
            linhas_o = [(m, "da   " + c) for m, c in produz]
            svg_o, h_o = caixa(bx, 96, lw, nome_o, grao_o, linhas_o, COR_FACT_H, COR_FACT_B)
            out.append(svg_o)
            fundo_o = max(fundo_o, 96 + h_o)
            lx = fx + LARG_F * pousa[i % len(pousa)]
            out.append(f'<line x1="{bx + lw/2:.1f}" y1="{96 + h_o}" '
                       f'x2="{lx:.1f}" y2="{destino_y - 8:.1f}" '
                       f'stroke="{COR_AGG_H}" stroke-width="1.8" '
                       f'stroke-dasharray="6 4" marker-end="url(#seta_agg)"/>')
        out.insert(2, f'<defs><marker id="seta_agg" viewBox="0 0 10 10" refX="9" refY="5" '
                      f'markerWidth="7" markerHeight="7" orient="auto">'
                      f'<path d="M0,0 L10,5 L0,10 z" fill="{COR_AGG_H}"/></marker></defs>')
        my = (fundo_o + destino_y) / 2
        out.append(f'<rect x="{fx + LARG_F/2 - 158:.1f}" y="{my - 13:.0f}" width="316" '
                   f'height="26" rx="5" fill="#FFFFFF" stroke="{COR_AGG_H}" stroke-width="1.2"/>')
        out.append(f'<text x="{fx + LARG_F/2:.1f}" y="{my + 4:.0f}" '
                   f'text-anchor="middle" font-family="{FONTE}" font-size="11.5" '
                   f'font-weight="700" fill="{COR_AGG_H}">'
                   f'GROUP BY mes, produto e grupo   =   567 linhas</text>')
    out += linhas_svg
    out += corpo
    out.append(svg_f)
    leg_y = H - 22
    out.append(f'<rect x="40" y="{leg_y-10}" width="11" height="11" fill="{COR_CONF_H}"/>')
    out.append(f'<text x="57" y="{leg_y}" font-family="{FONTE}" font-size="11" fill="#5A6472">'
               f'dimensao conforme (partilhada)</text>')
    out.append(f'<rect x="265" y="{leg_y-10}" width="11" height="11" fill="{COR_DIM_H}"/>')
    out.append(f'<text x="282" y="{leg_y}" font-family="{FONTE}" font-size="11" fill="#5A6472">'
               f'dimensao local deste star</text>')
    out.append(f'<rect x="480" y="{leg_y-10}" width="11" height="11" fill="{COR_FACT_H}"/>')
    out.append(f'<text x="497" y="{leg_y}" font-family="{FONTE}" font-size="11" fill="#5A6472">'
               f'tabela de factos    FK chave estrangeira    DD dimensao degenerada    M medida</text>')
    if agrega:
        out.append(f'<rect x="40" y="{leg_y-30}" width="11" height="11" fill="{COR_AGG_H}"/>')
        out.append(f'<text x="57" y="{leg_y-20}" font-family="{FONTE}" font-size="11" '
                   f'fill="{COR_AGG_H}" font-weight="700">tabela AGREGADA: nao le a Silver, '
                   f'resume linhas de outros factos da Gold e sobe o grao</text>')
    out.append('</svg>')
    os.makedirs(os.path.dirname(caminho), exist_ok=True)
    with open(caminho, "w", encoding="utf-8") as f:
        f.write("\n".join(out))
    print("escrito", caminho)


D_DATA = {"nome": "dim_data", "conforme": True, "cols": [
    ("PK", "sk_data"), ("", "data"), ("", "dia"), ("", "dia_semana"),
    ("", "mes"), ("", "ano"), ("", "fim_semana")]}
D_HORA = {"nome": "dim_hora", "conforme": True, "cols": [
    ("PK", "sk_hora"), ("", "hora_label"), ("", "periodo_dia")]}
D_DADOR = {"nome": "dim_dador  (SCD2)", "conforme": True, "cols": [
    ("PK", "sk_dador"), ("BK", "cod_dador"), ("", "data_nascimento"), ("", "sexo"),
    ("", "grupo_sanguineo  (tipo 0)"), ("", "grupo_abo"), ("", "fator_rh"),
    ("", "concelho   (tipo 2)"), ("", "distrito   (tipo 2)"), ("", "regiao   (tipo 2)"),
    ("", "estado_elegibilidade   (tipo 2)"), ("", "data_inicio"), ("", "data_fim"),
    ("", "is_current")]}
D_GRUPO = {"nome": "dim_grupo_sanguineo", "conforme": True, "cols": [
    ("PK", "sk_grupo_sanguineo"), ("", "grupo"), ("", "grupo_abo"), ("", "fator_rh")]}
D_PONTO = {"nome": "dim_ponto_recolha", "conforme": True, "cols": [
    ("PK", "sk_ponto_recolha"), ("", "nome"), ("", "tipo  (fixo / movel)"),
    ("", "concelho"), ("", "distrito"), ("", "regiao")]}
D_PROF = {"nome": "dim_profissional", "cols": [
    ("PK", "sk_profissional"), ("BK", "cod_profissional"), ("", "funcao")]}
D_RTRI = {"nome": "dim_resultado_triagem  (junk)", "cols": [
    ("PK", "sk_resultado_triagem"), ("", "apto"), ("", "motivo_inaptidao")]}
D_EDAD = {"nome": "dim_estado_dadiva  (junk)", "cols": [
    ("PK", "sk_estado_dadiva"), ("", "completa"), ("", "classificacao")]}
D_CONF = {"nome": "dim_conformidade  (junk)", "cols": [
    ("PK", "sk_conformidade"), ("", "conforme"), ("", "motivo_nao_conformidade")]}
D_RATE = {"nome": "dim_resultado_atendimento (junk)", "cols": [
    ("PK", "sk_resultado_atendimento"), ("", "resultado"), ("", "deu_sangue"), ("", "descricao")]}
D_MSUS = {"nome": "dim_motivo_suspensao  (junk)", "cols": [
    ("PK", "sk_motivo_suspensao"), ("", "tipo"), ("", "motivo")]}


def papel(d, texto):
    c = dict(d)
    c["papel"] = texto
    return c


STARS = [
 {"id": "cadeia-dadiva/principal",
  "titulo": "Tabela principal  -  fact_dadiva  (snapshot acumulado)",
  "fact": "fact_dadiva", "tipo": "snapshot acumulado  |  construida a partir dos 5 factos de detalhe",
  "grao": "a visita completa de um dador a uma sessao, do check-in ao check-out  (66 775 linhas)",
  "origem": "nao le das fontes: une os factos de detalhe pelo num_atendimento",
  "dims": [papel(D_DATA, "entra 5 vezes: chegada, triagem, colheita, saida, rececao"),
           D_HORA, D_DADOR, D_PONTO, D_GRUPO,
           D_RTRI, D_EDAD, D_CONF, D_RATE],
  "cols": [("FK", "sk_data_chegada"), ("FK", "sk_hora_chegada"), ("FK", "sk_data_triagem"),
           ("FK", "sk_data_colheita"), ("FK", "sk_data_saida"), ("FK", "sk_data_rececao"),
           ("FK", "sk_dador"), ("FK", "sk_ponto_recolha"), ("FK", "sk_grupo_sanguineo"),
           ("FK", "sk_resultado_triagem"), ("FK", "sk_estado_dadiva"),
           ("FK", "sk_conformidade"), ("FK", "sk_resultado_atendimento"),
           ("DD", "num_atendimento  (PK)"), ("DD", "num_sessao"), ("DD", "num_dadiva"),
           ("M", "qtd_atendimentos = 1"), ("M", "passou_triagem   funil"),
           ("M", "deu_sangue       funil"), ("M", "dadiva_completa  funil"),
           ("M", "saco_conforme    funil"), ("M", "volume_ml"),
           ("M", "min_chegada_triagem"), ("M", "min_triagem_colheita"),
           ("M", "min_colheita_saida"), ("M", "min_visita_total"),
           ("M", "horas_colheita_rececao")]},

 {"id": "cadeia-dadiva/detalhe-1-check-in", "titulo": "Detalhe 1  -  Check-in",
  "fact": "fact_check_in", "tipo": "transacional  |  tabela de factos sem factos",
  "grao": "a chegada de um dador a uma sessao de colheita  (66 775 linhas)",
  "origem": "sgdd.atendimentos (data_hora_chegada)",
  "dims": [papel(D_DATA, "papel: data de chegada"), papel(D_HORA, "papel: hora de chegada"),
           D_DADOR, D_PONTO],
  "cols": [("FK", "sk_data_chegada"), ("FK", "sk_hora_chegada"), ("FK", "sk_dador"),
           ("FK", "sk_ponto_recolha"),
           ("DD", "num_atendimento"), ("DD", "num_sessao"),
           ("M", "qtd_check_ins   = 1")]},

 {"id": "cadeia-dadiva/detalhe-2-triagem", "titulo": "Detalhe 2  -  Triagem",
  "fact": "fact_triagem", "tipo": "transacional",
  "grao": "a triagem clinica feita a um dador num atendimento  (66 775 linhas)",
  "origem": "sgdd.triagens  +  atendimentos.data_hora_chegada (tempo de espera)",
  "dims": [papel(D_DATA, "papel: data da triagem"), papel(D_HORA, "papel: hora da triagem"),
           D_DADOR, D_PONTO, D_PROF, D_RTRI],
  "cols": [("FK", "sk_data_triagem"), ("FK", "sk_hora_triagem"), ("FK", "sk_dador"),
           ("FK", "sk_ponto_recolha"), ("FK", "sk_profissional"),
           ("FK", "sk_resultado_triagem"), ("DD", "num_atendimento"),
           ("M", "qtd_triagens = 1"), ("M", "apto  (0 / 1)"), ("M", "tempo_espera_min"),
           ("M", "peso_kg            nao aditiva"), ("M", "hemoglobina_g_dl   nao aditiva"),
           ("M", "tensao_sistolica   nao aditiva"), ("M", "tensao_diastolica  nao aditiva")]},

 {"id": "cadeia-dadiva/detalhe-3-colheita", "titulo": "Detalhe 3  -  Colheita",
  "fact": "fact_colheita", "tipo": "transacional",
  "grao": "a colheita de sangue feita a um dador num atendimento  (58 216 linhas)",
  "origem": "sgdd.dadivas",
  "dims": [papel(D_DATA, "papel: data da colheita"), papel(D_HORA, "papel: hora de inicio"),
           D_DADOR, D_GRUPO, D_PONTO, D_EDAD],
  "cols": [("FK", "sk_data_colheita"), ("FK", "sk_hora_inicio"), ("FK", "sk_dador"),
           ("FK", "sk_grupo_sanguineo"), ("FK", "sk_ponto_recolha"), ("FK", "sk_estado_dadiva"),
           ("DD", "num_dadiva"), ("DD", "num_atendimento"),
           ("M", "qtd_colheitas = 1"), ("M", "volume_ml"), ("M", "duracao_min"),
           ("M", "dadiva_completa  (0 / 1)"), ("M", "volume_em_falta_ml")]},

 {"id": "cadeia-dadiva/detalhe-4-check-out", "titulo": "Detalhe 4  -  Check-out",
  "fact": "fact_check_out", "tipo": "transacional",
  "grao": "a saida de um dador no fim do atendimento  (66 775 linhas)",
  "origem": "sgdd.atendimentos (updated_at, instante em que o atendimento fecha)",
  "dims": [papel(D_DATA, "papel: data de saida"), papel(D_HORA, "papel: hora de saida"),
           D_DADOR, D_PONTO, D_RATE],
  "cols": [("FK", "sk_data_saida"), ("FK", "sk_hora_saida"), ("FK", "sk_dador"),
           ("FK", "sk_ponto_recolha"), ("FK", "sk_resultado_atendimento"),
           ("DD", "num_atendimento"),
           ("M", "qtd_check_outs = 1"), ("M", "duracao_visita_min")]},

 {"id": "cadeia-dadiva/detalhe-5-suspensao", "titulo": "Detalhe 5  -  Suspensao do dador",
  "fact": "fact_suspensao", "tipo": "transacional com dois marcos de data",
  "grao": "uma suspensao de um dador  (8 841 linhas)",
  "origem": "sgdd.suspensoes",
  "dims": [papel(D_DATA, "papel: data de inicio"), papel(D_DATA, "papel 2: data de fim"),
           D_DADOR, D_MSUS],
  "cols": [("FK", "sk_data_inicio"), ("FK", "sk_data_fim"), ("FK", "sk_dador"),
           ("FK", "sk_motivo_suspensao"),
           ("DD", "num_suspensao"), ("DD", "num_atendimento"),
           ("M", "qtd_suspensoes = 1"), ("M", "definitiva  (0 / 1)"), ("M", "dias_suspensao")]},
]


D_TPROD = {"nome": "dim_tipo_produto", "conforme": True, "cols": [
    ("PK", "sk_tipo_produto"), ("BK", "cod_componente"), ("", "tipo_produto"), ("", "categoria")]}
D_LOCAL = {"nome": "dim_local", "conforme": True, "cols": [
    ("PK", "sk_local"), ("", "nome"), ("", "tipo_local"), ("", "localidade")]}
D_TESTE = {"nome": "dim_teste  (junk)", "cols": [
    ("PK", "sk_teste"), ("", "tipo_teste"), ("", "resultado"), ("", "reprova")]}
D_ESTUN = {"nome": "dim_estado_unidade  (junk)", "cols": [
    ("PK", "sk_estado_unidade"), ("", "estado"), ("", "motivo_rejeicao")]}
D_URG = {"nome": "dim_urgencia", "cols": [
    ("PK", "sk_urgencia"), ("", "nivel"), ("", "descricao"), ("", "prioritario")]}
D_ESTLIN = {"nome": "dim_estado_linha  (junk)", "cols": [
    ("PK", "sk_estado_linha"), ("", "estado"), ("", "fechada"), ("", "satisfeita")]}
D_TMOV = {"nome": "dim_tipo_movimento  (junk)", "cols": [
    ("PK", "sk_tipo_movimento"), ("", "tipo_movimento"), ("", "sentido"),
    ("", "motivo"), ("", "desperdicio")]}


STARS_PRODUTO = [
 {"id": "cadeia-produto/principal", "titulo": "Cadeia do produto  -  tabela principal  -  fact_processamento_produto",
  "fact": "fact_processamento_produto", "tipo": "snapshot acumulado  |  construida a partir dos 6 factos de detalhe",
  "grao": "uma unidade de componente, do envio do saco ate ao registo em stock  (125 011 linhas)",
  "origem": "nao le das fontes: une os detalhes pelo cod_unidade e pelo num_dadiva",
  "dims": [papel(D_DATA, "entra 8 vezes: colheita, envio, chegada, analise, producao, liberacao, stock, validade"),
           D_HORA, D_TPROD, D_GRUPO, D_PONTO, D_LOCAL, D_CONF, D_ESTUN],
  "cols": [("FK", "sk_data_colheita"), ("FK", "sk_data_envio"), ("FK", "sk_data_chegada"),
           ("FK", "sk_data_analise"), ("FK", "sk_data_producao"), ("FK", "sk_data_liberacao"),
           ("FK", "sk_data_entrada_stock"), ("FK", "sk_data_validade"), ("FK", "sk_hora_producao"),
           ("FK", "sk_tipo_produto"), ("FK", "sk_grupo_sanguineo"), ("FK", "sk_ponto_recolha"),
           ("FK", "sk_local"), ("FK", "sk_conformidade"), ("FK", "sk_estado_unidade"),
           ("DD", "cod_unidade  (PK)"), ("DD", "num_dadiva"),
           ("M", "qtd_unidades = 1"), ("M", "chegou_conforme   funil"),
           ("M", "analise_aprovada  funil"), ("M", "foi_liberada      funil"),
           ("M", "entrou_em_stock   funil"), ("M", "volume_ml"), ("M", "dadivas_origem"),
           ("M", "dias_validade"), ("M", "horas_colheita_chegada"), ("M", "horas_chegada_analise"),
           ("M", "horas_analise_producao"), ("M", "horas_producao_liberacao"),
           ("M", "horas_liberacao_stock"), ("M", "horas_colheita_stock")]},

 {"id": "cadeia-produto/detalhe-1-envio", "titulo": "Produto 1  -  Envio",
  "fact": "fact_envio", "tipo": "transacional  |  instante DERIVADO, ver pressuposto",
  "grao": "o envio do saco de uma dadiva, do posto para o laboratorio  (58 216 linhas)",
  "origem": "pressuposto: sai no fim da sessao (sgdd.sessoes_colheita.hora_fim)",
  "dims": [papel(D_DATA, "papel: data de envio"), D_HORA, papel(D_DATA, "papel 2: data de colheita"),
           D_GRUPO, D_PONTO],
  "cols": [("FK", "sk_data_envio"), ("FK", "sk_hora_envio"), ("FK", "sk_data_colheita"),
           ("FK", "sk_grupo_sanguineo"), ("FK", "sk_ponto_recolha"),
           ("DD", "num_dadiva"), ("DD", "num_sessao"),
           ("M", "qtd_envios = 1"), ("M", "volume_ml"), ("M", "horas_desde_colheita")]},

 {"id": "cadeia-produto/detalhe-2-chegada", "titulo": "Produto 2  -  Chegada ao laboratorio",
  "fact": "fact_chegada", "tipo": "transacional",
  "grao": "a chegada ao laboratorio do saco de uma dadiva  (58 216 linhas)",
  "origem": "sil.rececoes  +  sgdd.dadivas",
  "dims": [papel(D_DATA, "papel: data de chegada"), D_HORA, papel(D_DATA, "papel 2: data de colheita"),
           D_GRUPO, papel(D_PONTO, "papel: posto de origem"), D_CONF],
  "cols": [("FK", "sk_data_chegada"), ("FK", "sk_hora_chegada"), ("FK", "sk_data_colheita"),
           ("FK", "sk_grupo_sanguineo"), ("FK", "sk_ponto_recolha"), ("FK", "sk_conformidade"),
           ("DD", "num_dadiva"),
           ("M", "qtd_chegadas = 1"), ("M", "volume_colhido_ml"), ("M", "volume_recebido_ml"),
           ("M", "volume_perdido_ml"), ("M", "conforme"), ("M", "horas_transporte")]},

 {"id": "cadeia-produto/detalhe-3-analise", "titulo": "Produto 3  -  Analise de despiste",
  "fact": "fact_analise", "tipo": "transacional",
  "grao": "um teste de despiste feito ao sangue de uma dadiva  (281 575 linhas = 56 315 x 5)",
  "origem": "sil.analises",
  "dims": [papel(D_DATA, "papel: data do resultado"), D_HORA, D_TESTE,
           papel(D_PROF, "papel: tecnico de laboratorio"), D_GRUPO],
  "cols": [("FK", "sk_data_resultado"), ("FK", "sk_hora_resultado"), ("FK", "sk_teste"),
           ("FK", "sk_profissional"), ("FK", "sk_grupo_sanguineo"),
           ("DD", "num_analise"), ("DD", "num_dadiva"),
           ("M", "qtd_analises = 1"), ("M", "reprovou"), ("M", "horas_desde_chegada")]},

 {"id": "cadeia-produto/detalhe-4-reparticao", "titulo": "Produto 4  -  Reparticao em componentes  (AQUI MUDA O GRAO)",
  "fact": "fact_reparticao", "tipo": "transacional",
  "grao": "uma unidade de componente produzida  (125 011: 56 421 GV, 56 421 plasma, 12 169 pools)",
  "origem": "sil.unidades  +  sil.pool_plaquetas",
  "dims": [papel(D_DATA, "papel: data de producao"), D_HORA, papel(D_DATA, "papel 2: data de colheita"),
           papel(D_DATA, "papel 3: data de validade"), D_TPROD, D_GRUPO],
  "cols": [("FK", "sk_data_producao"), ("FK", "sk_hora_producao"), ("FK", "sk_data_colheita"),
           ("FK", "sk_data_validade"), ("FK", "sk_tipo_produto"), ("FK", "sk_grupo_sanguineo"),
           ("DD", "cod_unidade"), ("DD", "num_dadiva  (vazia nas plaquetas)"),
           ("M", "qtd_unidades = 1"), ("M", "volume_ml"), ("M", "dadivas_origem  1 ou 4"),
           ("M", "dias_validade"), ("M", "horas_desde_chegada")]},

 {"id": "cadeia-produto/detalhe-5-embalagem", "titulo": "Produto 5  -  Embalagem e libertacao",
  "fact": "fact_embalagem", "tipo": "transacional  |  instante DERIVADO, ver pressuposto",
  "grao": "uma unidade embalada e libertada da quarentena  (123 295 linhas)",
  "origem": "sil.unidades.data_liberacao; a embalagem nao e registada em separado",
  "dims": [papel(D_DATA, "papel: data de libertacao"), D_HORA, papel(D_DATA, "papel 2: data de producao"),
           D_TPROD, D_GRUPO, D_ESTUN],
  "cols": [("FK", "sk_data_liberacao"), ("FK", "sk_hora_liberacao"), ("FK", "sk_data_producao"),
           ("FK", "sk_tipo_produto"), ("FK", "sk_grupo_sanguineo"), ("FK", "sk_estado_unidade"),
           ("DD", "cod_unidade"),
           ("M", "qtd_embalagens = 1"), ("M", "horas_em_quarentena")]},

 {"id": "cadeia-produto/detalhe-6-registo-stock", "titulo": "Produto 6  -  Registo em stock",
  "fact": "fact_registo_stock", "tipo": "transacional",
  "grao": "a entrada de uma unidade no stock de um centro  (123 295 linhas)",
  "origem": "sgi.unidades.data_entrada  +  sgi.movimentos (ENTRADA)",
  "dims": [papel(D_DATA, "papel: data de entrada"), D_HORA, papel(D_DATA, "papel 2: data de validade"),
           D_TPROD, D_GRUPO, D_LOCAL],
  "cols": [("FK", "sk_data_entrada"), ("FK", "sk_hora_entrada"), ("FK", "sk_data_validade"),
           ("FK", "sk_tipo_produto"), ("FK", "sk_grupo_sanguineo"), ("FK", "sk_local"),
           ("DD", "cod_unidade"),
           ("M", "qtd_entradas = 1"), ("M", "dias_ate_expirar"), ("M", "horas_desde_producao")]},
]


STARS_PEDIDO = [
 {"id": "cadeia-pedido/principal", "titulo": "Cadeia do pedido  -  tabela principal  -  fact_gestao_pedidos",
  "fact": "fact_gestao_pedidos", "tipo": "snapshot acumulado  |  construida a partir dos factos de detalhe",
  "grao": "uma linha de pedido de um hospital, do pedido a chegada  (45 549 linhas)",
  "origem": "nao le das fontes: une os detalhes pelo id_linha",
  "dims": [papel(D_DATA, "entra 4 vezes: pedido, 1a expedicao, ultima expedicao, chegada"),
           D_HORA, papel(D_LOCAL, "entra 2 vezes: hospital e centro de origem"),
           D_TPROD, D_GRUPO, D_URG, D_ESTLIN],
  "cols": [("FK", "sk_data_pedido"), ("FK", "sk_data_primeira_expedicao"),
           ("FK", "sk_data_ultima_expedicao"), ("FK", "sk_data_chegada"), ("FK", "sk_hora_pedido"),
           ("FK", "sk_local"), ("FK", "sk_local_origem"), ("FK", "sk_tipo_produto"),
           ("FK", "sk_grupo_sanguineo"), ("FK", "sk_urgencia"), ("FK", "sk_estado_linha"),
           ("DD", "num_pedido"), ("DD", "num_linha"), ("DD", "id_linha  (PK)"),
           ("M", "qtd_linhas_pedido = 1"), ("M", "foi_expedida    funil"),
           ("M", "foi_satisfeita  funil"), ("M", "foi_cancelada   funil"),
           ("M", "qtd_pedida"), ("M", "unidades_entregues"), ("M", "qtd_em_falta"),
           ("M", "num_expedicoes"), ("M", "horas_pedido_expedicao"),
           ("M", "horas_pedido_chegada"), ("M", "horas_em_transito")]},

 {"id": "cadeia-pedido/detalhe-1-pedido-hospital", "titulo": "Pedido 1  -  Pedido do hospital",
  "fact": "fact_pedido_hospital", "tipo": "transacional",
  "grao": "uma linha de pedido feita por um hospital  (45 549 linhas em 8 056 pedidos)",
  "origem": "sgph.pedidos  +  sgph.linhas_pedido",
  "dims": [papel(D_DATA, "papel: data do pedido"), D_HORA, papel(D_LOCAL, "papel: hospital"),
           D_TPROD, D_GRUPO, D_URG],
  "cols": [("FK", "sk_data_pedido"), ("FK", "sk_hora_pedido"), ("FK", "sk_local"),
           ("FK", "sk_tipo_produto"), ("FK", "sk_grupo_sanguineo"), ("FK", "sk_urgencia"),
           ("DD", "num_pedido"), ("DD", "num_linha"), ("DD", "id_linha"),
           ("M", "qtd_linhas_pedido = 1"), ("M", "qtd_pedida")]},

 {"id": "cadeia-pedido/detalhe-2-snapshot-pedidos", "titulo": "Pedido 2  -  Snapshot diario dos pedidos em aberto",
  "fact": "fact_snapshot_pedidos", "tipo": "snapshot periodico  |  medida SEMI-ADITIVA",
  "grao": "uma linha de pedido ainda por satisfazer, num dia",
  "origem": "derivada de fact_pedido_hospital e das expedicoes ja feitas",
  "dims": [papel(D_DATA, "papel: dia da fotografia"), papel(D_DATA, "papel 2: data do pedido"),
           papel(D_LOCAL, "papel: hospital"), D_TPROD, D_GRUPO, D_URG, D_ESTLIN],
  "cols": [("FK", "sk_data"), ("FK", "sk_data_pedido"), ("FK", "sk_local"),
           ("FK", "sk_tipo_produto"), ("FK", "sk_grupo_sanguineo"), ("FK", "sk_urgencia"),
           ("FK", "sk_estado_linha"), ("DD", "num_pedido"), ("DD", "id_linha"),
           ("M", "qtd_pedida"), ("M", "qtd_ja_entregue"),
           ("M", "qtd_por_satisfazer  SEMI-ADITIVA"), ("M", "dias_em_espera")]},

 {"id": "cadeia-pedido/detalhe-3-distribuicao-envio", "titulo": "Pedido 3  -  Distribuicao: envio",
  "fact": "fact_distribuicao_envio", "tipo": "transacional",
  "grao": "uma unidade expedida de um centro para um hospital  (86 355 linhas em 7 902 expedicoes)",
  "origem": "sgi.expedicoes  +  sgi.expedicao_unidades",
  "dims": [papel(D_DATA, "papel: data de expedicao"), D_HORA, papel(D_DATA, "papel 2: data de validade"),
           papel(D_LOCAL, "entra 2 vezes: centro de origem e hospital de destino"), D_TPROD, D_GRUPO],
  "cols": [("FK", "sk_data_expedicao"), ("FK", "sk_hora_expedicao"), ("FK", "sk_data_validade"),
           ("FK", "sk_local_origem"), ("FK", "sk_local_destino"), ("FK", "sk_tipo_produto"),
           ("FK", "sk_grupo_sanguineo"),
           ("DD", "cod_unidade"), ("DD", "num_expedicao"), ("DD", "num_pedido"), ("DD", "id_linha"),
           ("M", "qtd_unidades = 1"), ("M", "dias_ate_expirar"), ("M", "horas_desde_pedido")]},

 {"id": "cadeia-pedido/detalhe-4-atualizacao-stock", "titulo": "Pedido 4  -  Distribuicao: atualizar stock",
  "fact": "fact_atualizacao_stock", "tipo": "transacional",
  "grao": "um movimento de stock de uma unidade num centro  (238 415 linhas)",
  "origem": "sgi.movimentos",
  "dims": [papel(D_DATA, "papel: data do movimento"), D_HORA, D_LOCAL, D_TPROD, D_GRUPO, D_TMOV],
  "cols": [("FK", "sk_data_movimento"), ("FK", "sk_hora_movimento"), ("FK", "sk_local"),
           ("FK", "sk_tipo_produto"), ("FK", "sk_grupo_sanguineo"), ("FK", "sk_tipo_movimento"),
           ("DD", "num_movimento"), ("DD", "cod_unidade"), ("DD", "num_expedicao"),
           ("M", "qtd_movimentos = 1"), ("M", "delta_unidades  +1 / -1"), ("M", "desperdicio")]},

 {"id": "cadeia-pedido/detalhe-5-chegada-hospital", "titulo": "Pedido 5  -  Distribuicao: chegada ao hospital",
  "fact": "fact_chegada_hospital", "tipo": "transacional  |  instante DERIVADO, ver pressuposto",
  "grao": "a chegada de uma expedicao a um hospital  (7 902 linhas)",
  "origem": "nenhuma fonte regista a entrega; prazo combinado por urgencia",
  "dims": [papel(D_DATA, "papel: data de chegada"), D_HORA, papel(D_DATA, "papel 2: data de expedicao"),
           papel(D_LOCAL, "entra 2 vezes: centro e hospital"), D_URG],
  "cols": [("FK", "sk_data_chegada"), ("FK", "sk_hora_chegada"), ("FK", "sk_data_expedicao"),
           ("FK", "sk_local_origem"), ("FK", "sk_local_destino"), ("FK", "sk_urgencia"),
           ("DD", "num_expedicao"), ("DD", "num_pedido"),
           ("M", "qtd_chegadas = 1"), ("M", "unidades_entregues"), ("M", "horas_em_transito")]},
]

STARS_PEDIDO.insert(1, {"id": "cadeia-pedido/detalhe-0-snapshot-stock",
  "titulo": "Pedido 0  -  Snapshot diario de stock  (tabela que ja existe)",
  "fact": "fact_stock_diario", "tipo": "snapshot periodico  |  medida SEMI-ADITIVA",
  "grao": "o stock de um produto, grupo e validade, num local, num dia",
  "origem": "sgi.unidades e sgi.movimentos, mais os ficheiros diarios dos hospitais",
  "dims": [papel(D_DATA, "papel: dia da fotografia"), papel(D_DATA, "papel 2: data de validade"),
           D_TPROD, D_GRUPO, D_LOCAL],
  "cols": [("FK", "sk_data"), ("FK", "sk_data_validade"), ("FK", "sk_tipo_produto"),
           ("FK", "sk_grupo_sanguineo"), ("FK", "sk_local"),
           ("M", "qtd_sacos_stock  SEMI-ADITIVA"), ("M", "sacos_expedidos"),
           ("M", "sacos_expirados")]})


def desenha_cadeia(caminho, titulo, subtitulo, principal, passos, conformes, locais, nota=None):
    """Desenho de uma cadeia: tabela principal em cima, passos em baixo, dimensoes."""
    n = len(passos)
    bw = 240 if n <= 5 else 205
    gap, x0, bh = 28, 40, 104
    W = x0 * 2 + bw * n + gap * (n - 1)
    W = max(W, 1180)
    topo_y, y0 = 112, 292
    pw = bw * n + gap * (n - 1)
    o = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="790" viewBox="0 0 {W} 790">',
         f'<rect width="{W}" height="790" fill="#FFFFFF"/>',
         f'<defs><marker id="seta" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" '
         f'markerHeight="7" orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="{COR_LINHA}"/>'
         f'</marker></defs>',
         f'<text x="40" y="42" font-family="{FONTE}" font-size="21" font-weight="700" '
         f'fill="{COR_TXT}">{esc(titulo)}</text>']
    for i, lin in enumerate(subtitulo):
        o.append(f'<text x="40" y="{68 + i*18}" font-family="{FONTE}" font-size="12.5" '
                 f'fill="#5A6472">{esc(lin)}</text>')

    o.append(f'<rect x="{x0}" y="{topo_y}" width="{pw}" height="112" rx="9" fill="{COR_FACT_B}" '
             f'stroke="{COR_FACT_H}" stroke-width="2.6"/>')
    o.append(f'<text x="{x0+18}" y="{topo_y+30}" font-family="{FONTE}" font-size="17" '
             f'font-weight="700" fill="{COR_FACT_H}">{esc(principal[0])}</text>')
    for i, lin in enumerate(principal[1:]):
        o.append(f'<text x="{x0+18}" y="{topo_y+54+i*20}" font-family="{FONTE}" font-size="12.5" '
                 f'fill="#5A6472">{esc(lin)}</text>')

    for i, (nome, tabela, cont, desc) in enumerate(passos):
        x = x0 + i * (bw + gap)
        o.append(f'<rect x="{x}" y="{y0}" width="{bw}" height="{bh}" rx="8" fill="{COR_FACT_B}" '
                 f'stroke="{COR_FACT_H}" stroke-width="1.8"/>')
        o.append(f'<text x="{x+13}" y="{y0+25}" font-family="{FONTE}" font-size="13.5" '
                 f'font-weight="700" fill="{COR_FACT_H}">{esc(nome)}</text>')
        o.append(f'<text x="{x+13}" y="{y0+46}" font-family="{FONTE}" font-size="12" '
                 f'fill="{COR_TXT}">{esc(tabela)}</text>')
        o.append(f'<text x="{x+13}" y="{y0+68}" font-family="{FONTE}" font-size="10.5" '
                 f'fill="#5A6472">{esc(desc)}</text>')
        o.append(f'<text x="{x+13}" y="{y0+89}" font-family="{FONTE}" font-size="11" '
                 f'fill="#5A6472">{esc(cont)}</text>')
        if i < n - 1:
            o.append(f'<line x1="{x+bw+3}" y1="{y0+bh/2}" x2="{x+bw+gap-6}" y2="{y0+bh/2}" '
                     f'stroke="{COR_LINHA}" stroke-width="2" marker-end="url(#seta)"/>')
        o.append(f'<line x1="{x+bw/2}" y1="{y0-4}" x2="{x+bw/2}" y2="{topo_y+118}" '
                 f'stroke="{COR_FACT_H}" stroke-width="1.5" stroke-dasharray="5 4" '
                 f'marker-end="url(#seta)"/>')

    dy = y0 + bh + 76
    o.append(f'<text x="40" y="{dy-18}" font-family="{FONTE}" font-size="13.5" font-weight="600" '
             f'fill="{COR_TXT}">Dimensoes conformes</text>')
    for i, d in enumerate(conformes):
        x = x0 + i * (bw + gap)
        o.append(f'<rect x="{x}" y="{dy}" width="{bw}" height="38" rx="7" fill="{COR_CONF_B}" '
                 f'stroke="{COR_CONF_H}" stroke-width="1.6"/>')
        o.append(f'<text x="{x+13}" y="{dy+24}" font-family="{FONTE}" font-size="12" '
                 f'fill="{COR_TXT}">{esc(d)}</text>')
    ly = dy + 80
    o.append(f'<text x="40" y="{ly}" font-family="{FONTE}" font-size="13.5" font-weight="600" '
             f'fill="{COR_TXT}">Dimensoes locais desta cadeia</text>')
    for i, (d, s) in enumerate(locais):
        x = x0 + i * (bw + gap)
        o.append(f'<rect x="{x}" y="{ly+14}" width="{bw}" height="40" rx="7" fill="{COR_DIM_B}" '
                 f'stroke="{COR_DIM_H}" stroke-width="1.6"/>')
        o.append(f'<text x="{x+13}" y="{ly+32}" font-family="{FONTE}" font-size="11.5" '
                 f'fill="{COR_TXT}">{esc(d)}</text>')
        o.append(f'<text x="{x+13}" y="{ly+47}" font-family="{FONTE}" font-size="10.5" '
                 f'fill="#5A6472">{esc(s)}</text>')
    if nota:
        o.append(f'<text x="40" y="{ly+96}" font-family="{FONTE}" font-size="12" '
                 f'fill="{COR_FACT_H}">{esc(nota)}</text>')
    o.append('</svg>')
    os.makedirs(os.path.dirname(caminho), exist_ok=True)
    with open(caminho, "w", encoding="utf-8") as f:
        f.write("\n".join(o))
    print("escrito", caminho)



# A unica tabela AGREGADA do armazem. Nao pertence a nenhuma cadeia: cruza duas.
# Nao le a Silver, le a propria Gold, e sobe o grao de unidade para mes.
STARS_AGREGADA = [{
  "id": "agregada/cobertura-mensal",
  "titulo": "Agregada  -  Cobertura mensal  (oferta contra procura)",
  "fact": "fact_cobertura_mensal",
  "tipo": "AGREGADA  |  GROUP BY mes, produto e grupo  |  medidas ADITIVAS",
  "grao": "um mes, um produto e um grupo sanguineo   (567 linhas, 26 meses)",
  "origem": "gold.fact_processamento_produto e gold.fact_pedido_hospital   (NAO le a Silver)",
  "agrega": [("fact_processamento_produto", "grao: uma unidade   (125 019 linhas)",
              [("count", "unidades_aprovadas"), ("count", "unidades_rejeitadas")]),
             ("fact_pedido_hospital", "grao: uma linha de pedido   (45 552 linhas)",
              [("sum", "qtd_pedida")])],
  "dims": [papel(D_DATA, "papel: primeiro dia do mes"), D_TPROD, D_GRUPO],
  "cols": [("FK", "sk_data"), ("FK", "sk_tipo_produto"), ("FK", "sk_grupo_sanguineo"),
           ("M", "unidades_aprovadas"), ("M", "unidades_rejeitadas"),
           ("M", "qtd_pedida")]}]


if __name__ == "__main__":
    os.makedirs(SAIDA, exist_ok=True)
    for s in STARS + STARS_PRODUTO + STARS_PEDIDO + STARS_AGREGADA:
        desenha_star(s, os.path.join(SAIDA, s["id"] + ".svg"))

    desenha_cadeia(
        os.path.join(SAIDA, "cadeia-dadiva/visao-geral.svg"),
        "Cadeia 1, a dadiva: cinco factos de detalhe e uma tabela principal",
        ["Cada passo e um acontecimento proprio, com o seu instante, as suas medidas e a sua populacao.",
         "O fact_dadiva nao le das fontes: e montado a partir dos factos de detalhe, unidos pelo num_atendimento.",
         "Contagens com os dados atuais (2024-11 a 2026-11)."],
        ["fact_dadiva   -   tabela principal",
         "Snapshot acumulado. Uma linha = a visita completa de um dador, do check-in ao check-out. 66 775 linhas.",
         "Funil: passou_triagem, deu_sangue, dadiva_completa, saco_conforme.  Tempos: espera, colheita, visita total.",
         "Os marcos que nao aconteceram apontam para a linha 0 da dim_data, \"Nao aplicavel\"."],
        [("1. Check-in", "fact_check_in", "66 775 linhas", "chegada do dador"),
         ("2. Triagem", "fact_triagem", "66 775 linhas", "avaliacao clinica"),
         ("3. Colheita", "fact_colheita", "58 216 linhas", "o sangue e colhido"),
         ("4. Check-out", "fact_check_out", "66 775 linhas", "saida do dador"),
         ("5. Suspensao", "fact_suspensao", "8 841 linhas", "dador impedido de dar")],
        ["dim_data", "dim_hora", "dim_dador (SCD2)", "dim_grupo_sanguineo", "dim_ponto_recolha"],
        [("dim_profissional", "triagem"), ("dim_resultado_triagem", "triagem"),
         ("dim_estado_dadiva", "colheita"), ("dim_resultado_atendimento", "check-out"),
         ("dim_motivo_suspensao", "suspensao")],
        "O envio do saco para o laboratorio passou para a cadeia 2, o produto.")

    desenha_cadeia(
        os.path.join(SAIDA, "cadeia-produto/visao-geral.svg"),
        "Cadeia 2, o produto: seis factos de detalhe e uma tabela principal",
        ["Do saco que sai do posto ate a unidade de componente registada em stock.",
         "ATENCAO ao passo 4: ate la conta-se por dadiva, a partir dali conta-se por unidade. Uma dadiva da 2 unidades;",
         "4 dadivas dao 1 pool de plaquetas. Por isso a tabela principal tem de ser ao grao da unidade."],
        ["fact_processamento_produto   -   tabela principal",
         "Snapshot acumulado. Uma linha = uma unidade de componente, do envio ao registo em stock. 125 011 linhas.",
         "Funil: chegou_conforme, analise_aprovada, foi_liberada, entrou_em_stock.  Tempos entre os seis marcos.",
         "Nas plaquetas nao ha dadiva de origem unica: num_dadiva fica vazio e dadivas_origem vale 4."],
        [("1. Envio", "fact_envio", "58 216 linhas", "sai do posto  (derivado)"),
         ("2. Chegada", "fact_chegada", "58 216 linhas", "entra no laboratorio"),
         ("3. Analise", "fact_analise", "281 575 linhas", "5 testes por dadiva"),
         ("4. Reparticao", "fact_reparticao", "125 011 linhas", "MUDA O GRAO: unidades"),
         ("5. Embalagem", "fact_embalagem", "123 295 linhas", "libertacao  (derivado)"),
         ("6. Registo stock", "fact_registo_stock", "123 295 linhas", "entra no centro")],
        ["dim_data", "dim_hora", "dim_tipo_produto", "dim_grupo_sanguineo", "dim_ponto_recolha", "dim_local"],
        [("dim_teste", "analise"), ("dim_estado_unidade", "embalagem"),
         ("dim_conformidade", "chegada"), ("dim_profissional", "analise")],
        "Os passos 1 e 5 nao tem instante nas fontes: sao derivados. Ver os pressupostos na documentacao.")

    desenha_cadeia(
        os.path.join(SAIDA, "cadeia-pedido/visao-geral.svg"),
        "Cadeia 3, o pedido: seis factos de detalhe e uma tabela principal",
        ["Do pedido do hospital ate a entrega. Inclui os dois snapshots periodicos, de stock e de pedidos em aberto:",
         "um diz o que ha, o outro diz o que esta prometido. Esses dois nao entram na linha da tabela principal,",
         "porque tem grao diario; cruzam-se com ela por drill-across pelas dimensoes conformes."],
        ["fact_gestao_pedidos   -   tabela principal",
         "Snapshot acumulado. Uma linha = uma linha de pedido de um hospital, do pedido a chegada. 45 549 linhas.",
         "Funil: foi_expedida, foi_satisfeita, foi_cancelada.  Quantidades: pedida, entregues, em falta.",
         "A distribuicao acontece por unidade e entra aqui somada ao nivel da linha de pedido."],
        [("0. Snapshot stock", "fact_stock_diario", "ja existe", "fotografia diaria do stock"),
         ("1. Pedido hospital", "fact_pedido_hospital", "45 549 linhas", "o hospital pede"),
         ("2. Snapshot pedidos", "fact_snapshot_pedidos", "diario", "carteira em aberto"),
         ("3. Envio", "fact_distribuicao_envio", "86 355 linhas", "unidades expedidas"),
         ("4. Atualizar stock", "fact_atualizacao_stock", "238 415 linhas", "movimentos de stock"),
         ("5. Chegada", "fact_chegada_hospital", "7 902 linhas", "entrega  (derivado)")],
        ["dim_data", "dim_hora", "dim_local", "dim_tipo_produto", "dim_grupo_sanguineo"],
        [("dim_urgencia", "pedido"), ("dim_estado_linha", "pedido"),
         ("dim_tipo_movimento", "atualizar stock")],
        "O passo 5 nao tem instante nas fontes: e a maior fragilidade desta cadeia. Ver pressupostos.")
