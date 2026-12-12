"""Gera a carga inicial dos 4 sistemas operacionais do Hemora (2025-01-01 a 2026-11-30).

Como correr, na pasta Hemora-dw:
    python scripts/gerador/gerar_historico.py

Escreve dados/fontes/<sistema>/<tabela>.csv e imprime um resumo para conferir os números.
A semente é fixa (parametros.SEMENTE): correr duas vezes dá exatamente os mesmos ficheiros.

A simulação segue a ordem real dos acontecimentos:
  1. Dadores e Dádivas: em cada dia há sessões; os dadores chegam, fazem triagem e doam (ou são suspensos).
  2. Laboratório: cada dádiva é recebida, analisada e separada em componentes (unidades).
  3. Pedidos: os hospitais pedem; a procura de cada grupo é calibrada pela oferta (parametros.FATOR_PROCURA_*).
  4. Inventário: as unidades liberadas entram em stock e saem por expedição, expiração, descarte ou indústria.
"""
import heapq
import sys
import unicodedata
from collections import Counter, defaultdict
from datetime import date, datetime, time, timedelta
from pathlib import Path

import numpy as np
import pandas as pd

sys.path.insert(0, str(Path(__file__).parent))
import parametros as P  # noqa: E402
import referencias as R  # noqa: E402

rng = np.random.default_rng(P.SEMENTE)
PASTA_SAIDA = Path(__file__).resolve().parent.parent.parent / "dados" / "fontes"
DIAS = [P.DATA_INICIO + timedelta(days=i) for i in range((P.DATA_FIM - P.DATA_INICIO).days + 1)]
ORD_FIM = P.DATA_FIM.toordinal()
# Momento da fotografia das fontes: nada do que acontece depois disto pode existir nos dados.
LIMITE = datetime.combine(P.DATA_FIM + timedelta(days=1), time())


# --------------------------------------------------------------------------- utilitários
def momento(dia, horas):
    """Data e hora a partir de um dia e de um número de horas (pode passar das 24)."""
    return (datetime.combine(dia, time()) + timedelta(hours=float(horas))).replace(microsecond=0)


def mais_horas(instante, horas):
    return (instante + timedelta(hours=float(horas))).replace(microsecond=0)


def fator_epoca(dia):
    """Quanto da afluência normal de dadores aparece neste dia (férias de verão e Natal)."""
    if dia.month == 7:
        return P.FATOR_EPOCA["julho"]
    if dia.month == 8:
        return P.FATOR_EPOCA["agosto"]
    if dia.month == 9 and dia.day <= 15:
        return P.FATOR_EPOCA["inicio_setembro"]
    if (dia.month == 12 and dia.day >= 15) or (dia.month == 1 and dia.day <= 6):
        return P.FATOR_EPOCA["natal"]
    return 1.0


def verao(dia):
    return dia.month in (7, 8, 9)


def sem_acentos(texto):
    return unicodedata.normalize("NFKD", texto).encode("ascii", "ignore").decode()


def escolher(lista):
    return lista[int(rng.integers(len(lista)))]


def formato_lab(grupo):
    """'A+' -> 'A POS' (convenção do laboratório)."""
    return grupo[:-1] + (" POS" if grupo.endswith("+") else " NEG")


def morada():
    return f"{escolher(R.RUAS)} {escolher(R.APELIDOS)}, {int(rng.integers(1, 250))}"


# --------------------------------------------------------------------------- 1. Dadores e Dádivas
regiao_do_concelho = {c[0]: c[3] for c in R.CONCELHOS}
indice_regiao = {r: i for i, r in enumerate(R.REGIOES)}
codigos_concelho = [c[0] for c in R.CONCELHOS]
peso_populacao = np.array([c[4] for c in R.CONCELHOS], float)
peso_populacao /= peso_populacao.sum()
concelhos_da_regiao = {r: [c[0] for c in R.CONCELHOS if c[3] == r] for r in R.REGIOES}

t_concelhos = [dict(cod_concelho=c, nome=n, distrito=d, regiao=r) for c, n, d, r, _ in R.CONCELHOS]

t_postos = []
for nome, conc in R.POSTOS_FIXOS:
    t_postos.append(dict(id_posto=len(t_postos) + 1, nome=nome, tipo="FIXO", morada=morada(),
                         cod_concelho=conc, ativo=True, created_at=datetime(2014, 3, 3, 9, 0)))
for nome, conc in R.LOCAIS_MOVEIS:
    criado = momento(date(2016, 1, 1) + timedelta(days=int(rng.integers(0, 3000))), 10)
    t_postos.append(dict(id_posto=len(t_postos) + 1, nome=nome, tipo="MOVEL", morada=morada(),
                         cod_concelho=conc, ativo=True, created_at=criado))
concelho_do_posto = {p["id_posto"]: p["cod_concelho"] for p in t_postos}
posto_movel = {p["id_posto"]: p["tipo"] == "MOVEL" for p in t_postos}

# Estado de cada dador durante a simulação (arrays para escolher depressa quem vem a cada sessão).
CAPACIDADE = 60_000
d_sexo = np.empty(CAPACIDADE, dtype="<U1")
d_regiao = np.zeros(CAPACIDADE, np.int8)
d_propensao = np.zeros(CAPACIDADE)
d_proximo = np.zeros(CAPACIDADE, np.int64)        # dia (ordinal) a partir do qual pode voltar
d_definitivo = np.zeros(CAPACIDADE, bool)
d_primeira_vez = np.ones(CAPACIDADE, bool)        # ainda nunca doou
d_suspenso_ate = np.zeros(CAPACIDADE, np.int64)
d_grupo = []
d_ultima_alteracao = []
t_dadores = []
ID_DADOR_INICIAL = 100_001


def criar_dador(dia_registo, cod_concelho, criado_em, adormecido=False):
    i = len(t_dadores)
    sexo = "F" if rng.random() < 0.5 else "M"
    idade = 18 + rng.beta(1.6, 2.4) * 47
    nascimento = dia_registo - timedelta(days=int(idade * 365.25))
    grupo = str(rng.choice(P.GRUPOS, p=P.PROB_GRUPOS))
    primeiro = escolher(R.NOMES_F if sexo == "F" else R.NOMES_M)
    apelido1, apelido2 = escolher(R.APELIDOS), escolher(R.APELIDOS)
    nome = f"{primeiro} {apelido1} {apelido2}"
    sorteio = rng.random()
    if sorteio < 0.02:
        nome = nome.upper()                       # erros de digitação típicos de um sistema real
    elif sorteio < 0.04:
        nome = nome.replace(" ", "  ", 1)
    numero = f"9{escolher([1, 2, 3, 6])}{int(rng.integers(0, 10**7)):07d}"
    formato = rng.random()
    if formato < 0.7:
        telefone = numero
    elif formato < 0.9:
        telefone = f"+351 {numero[:3]} {numero[3:6]} {numero[6:]}"
    else:
        telefone = f"{numero[:3]} {numero[3:6]} {numero[6:]}"
    email = None
    if rng.random() < 0.75:
        email = (f"{sem_acentos(primeiro).lower()}.{sem_acentos(apelido2).lower()}"
                 f"{int(rng.integers(1, 99))}@{escolher(R.DOMINIOS_EMAIL)}")
        if rng.random() < 0.03:
            email = email.upper()
    nif = None if rng.random() < 0.08 else f"{escolher([1, 2])}{int(rng.integers(0, 10**8)):08d}"
    t_dadores.append(dict(
        id_dador=ID_DADOR_INICIAL + i, nome=nome, data_nascimento=nascimento, sexo=sexo,
        grupo_abo=grupo[:-1], fator_rh=grupo[-1], nif=nif, telefone=telefone, email=email,
        morada=morada(), cod_concelho=cod_concelho, estado_elegibilidade="ATIVO",
        data_registo=dia_registo, created_at=criado_em, updated_at=criado_em))
    d_sexo[i] = sexo
    d_regiao[i] = indice_regiao[regiao_do_concelho[cod_concelho]]
    d_propensao[i] = rng.gamma(1.2, 1.0) * (0.04 if adormecido else 1.0)
    d_proximo[i] = dia_registo.toordinal()
    d_grupo.append(grupo)
    d_ultima_alteracao.append(criado_em)
    return i


# Dadores que já existiam antes de 2025.
for _ in range(P.DADORES_INICIAIS):
    registo = date(2008, 1, 1) + timedelta(days=int(rng.integers(0, (P.DATA_INICIO - date(2008, 1, 1)).days)))
    conc = str(rng.choice(codigos_concelho, p=peso_populacao))
    i = criar_dador(registo, conc, momento(registo, rng.uniform(9, 18)),
                    adormecido=rng.random() < P.PROB_DADOR_ADORMECIDO)
    d_primeira_vez[i] = rng.random() < 0.10
    d_proximo[i] = P.DATA_INICIO.toordinal() + int(rng.integers(-150, 120))

t_sessoes, t_atendimentos, t_triagens, t_suspensoes, t_dadivas = [], [], [], [], []
dadivas_para_lab = []
sequencia_dadiva = Counter()
nomes_motivos = list(P.MOTIVOS_SUSPENSAO)
pesos_motivo = {s: np.array([P.MOTIVOS_SUSPENSAO[m][0 if s == "M" else 1] for m in nomes_motivos]) for s in "MF"}
for s in pesos_motivo:
    pesos_motivo[s] = pesos_motivo[s] / pesos_motivo[s].sum()


def suspender(i, dia, motivo, tipo, dias, id_atendimento, criado_em):
    if criado_em >= LIMITE:
        return
    data_fim = None if dias is None else dia + timedelta(days=dias)
    t_suspensoes.append(dict(id_suspensao=len(t_suspensoes) + 1, id_dador=ID_DADOR_INICIAL + i,
                             id_atendimento=id_atendimento, tipo=tipo, motivo=motivo,
                             data_inicio=dia, data_fim=data_fim, created_at=criado_em))
    if dias is None:
        d_definitivo[i] = True
    else:
        d_proximo[i] = max(d_proximo[i], data_fim.toordinal())
        d_suspenso_ate[i] = max(d_suspenso_ate[i], data_fim.toordinal())
    d_ultima_alteracao[i] = max(d_ultima_alteracao[i], criado_em)


def atender(i, id_sessao, dia, hora, id_posto):
    id_at = len(t_atendimentos) + 1
    sexo, primeira = d_sexo[i], bool(d_primeira_vez[i])
    chegada = momento(dia, hora)
    h_triagem = mais_horas(chegada, rng.uniform(0.1, 0.4))
    homem = sexo == "M"
    peso = round(float(np.clip(rng.normal(79 if homem else 65, 11), 51, 140)), 1)
    hb = round(float(np.clip(rng.normal(15.2 if homem else 13.8, 0.9), 13.6 if homem else 12.6, 18.5)), 1)
    sist, diast = int(np.clip(rng.normal(126, 11), 100, 175)), int(np.clip(rng.normal(78, 8), 60, 99))
    p_susp = P.PROB_SUSPENSAO[sexo] * (P.FATOR_SUSPENSAO_PRIMEIRA_VEZ if primeira else 1)

    if rng.random() < p_susp:
        motivo = str(rng.choice(nomes_motivos, p=pesos_motivo[sexo]))
        _, _, tipo, dias = P.MOTIVOS_SUSPENSAO[motivo]
        if motivo == "Hemoglobina baixa":
            hb = round(float(rng.uniform(10.5, 13.4 if homem else 12.4)), 1)
        elif motivo == "Tensão arterial fora do limite":
            sist = int(rng.uniform(181, 200)) if rng.random() < 0.7 else int(rng.uniform(85, 94))
        suspender(i, dia, motivo, tipo, dias, id_at, h_triagem)
        resultado, apto, fim = "SUSPENSA", False, mais_horas(h_triagem, 0.25)
    else:
        motivo, apto = None, True
        incompleta = rng.random() < P.PROB_DADIVA_INCOMPLETA
        inicio = mais_horas(h_triagem, rng.uniform(0.2, 0.5))
        if incompleta:
            volume, duracao = int(rng.uniform(180, 400)), round(float(rng.uniform(12, 20)), 1)
        else:
            volume = int(np.clip(rng.normal(465, 10), 430, 495))
            duracao = round(float(np.clip(rng.normal(9, 1.5), 5, 14)), 1)
        sequencia_dadiva[dia.year] += 1
        num_dadiva = f"HM{dia.year % 100:02d}{sequencia_dadiva[dia.year]:06d}"
        fim = mais_horas(inicio, duracao / 60 + 0.2)
        t_dadivas.append(dict(id_dadiva=len(t_dadivas) + 1, num_dadiva=num_dadiva, id_atendimento=id_at,
                              data_hora_inicio=inicio, duracao_min=duracao, volume_ml=volume,
                              completa=not incompleta, created_at=fim))
        resultado = "INCOMPLETA" if incompleta else "COMPLETA"
        d_proximo[i] = dia.toordinal() + P.INTERVALO_MIN_DIAS[sexo]
        d_primeira_vez[i] = False
        positivo = None
        if not incompleta:
            for teste, prob in P.PROB_POSITIVO.items():
                if rng.random() < prob * (P.FATOR_POSITIVO_PRIMEIRA_VEZ if primeira else 1):
                    positivo = teste
                    break
        if positivo:  # o laboratório avisa e o dador fica suspenso para sempre
            dia_aviso = dia + timedelta(days=3)
            suspender(i, dia_aviso, "Resultado analítico positivo", "DEFINITIVA", None, None,
                      momento(dia_aviso, rng.uniform(9, 17)))
        dadivas_para_lab.append(dict(num_dadiva=num_dadiva, dia=dia, fim=fim, completa=not incompleta,
                                     volume=volume, grupo=d_grupo[i], positivo=positivo,
                                     regiao=regiao_do_concelho[concelho_do_posto[id_posto]],
                                     movel=posto_movel[id_posto]))

    t_atendimentos.append(dict(id_atendimento=id_at, id_sessao=id_sessao, id_dador=ID_DADOR_INICIAL + i,
                               data_hora_chegada=chegada, resultado=resultado, created_at=chegada,
                               updated_at=fim))
    t_triagens.append(dict(id_triagem=id_at, id_atendimento=id_at, data_hora_triagem=h_triagem,
                           cod_medico=escolher(R.MEDICOS), peso_kg=None if rng.random() < 0.01 else peso,
                           hemoglobina_g_dl=hb, tensao_sistolica=sist, tensao_diastolica=diast,
                           apto=apto, motivo_inaptidao=motivo))


for dia in DIAS:
    ordinal, dia_semana = dia.toordinal(), dia.weekday()
    fator = fator_epoca(dia)
    sessoes_do_dia = []
    if dia_semana < 5 and dia not in R.FERIADOS:
        for id_posto in range(1, len(R.POSTOS_FIXOS) + 1):
            sessoes_do_dia.append((id_posto, 8.0, 15.0, P.ATENDIMENTOS_POSTO_FIXO))
    for _ in range(P.SESSOES_MOVEIS_POR_DIA_SEMANA.get(dia_semana, 0)):
        id_posto = len(R.POSTOS_FIXOS) + 1 + int(rng.integers(len(R.LOCAIS_MOVEIS)))
        inicio = 9.0 if rng.random() < 0.5 else 14.0
        sessoes_do_dia.append((id_posto, inicio, inicio + 4.5, P.ATENDIMENTOS_SESSAO_MOVEL))

    for id_posto, h_ini, h_fim, media in sessoes_do_dia:
        id_sessao = len(t_sessoes) + 1
        cancelada = rng.random() < P.PROB_SESSAO_CANCELADA
        t_sessoes.append(dict(id_sessao=id_sessao, id_posto=id_posto, data_sessao=dia,
                              hora_inicio=time(int(h_ini), int(h_ini % 1 * 60)),
                              hora_fim=time(int(h_fim), int(h_fim % 1 * 60)),
                              estado="CANCELADA" if cancelada else "REALIZADA"))
        if cancelada:
            continue
        n = int(rng.poisson(media * fator))
        n_novos = int(rng.binomial(n, P.PROB_DADOR_NOVO_NO_ATENDIMENTO))
        regiao_sessao = indice_regiao[regiao_do_concelho[concelho_do_posto[id_posto]]]
        total = len(t_dadores)
        candidatos = np.flatnonzero((d_proximo[:total] <= ordinal) & ~d_definitivo[:total])
        pesos = d_propensao[candidatos] * np.where(d_regiao[candidatos] == regiao_sessao, 1.0,
                                                   P.PROB_DADOR_FORA_DA_REGIAO)
        k = min(n - n_novos, len(candidatos))
        vem = list(rng.choice(candidatos, size=k, replace=False, p=pesos / pesos.sum())) if k else []
        regiao_nome = R.REGIOES[regiao_sessao]
        for _ in range(n_novos):
            conc = concelho_do_posto[id_posto] if rng.random() < 0.7 else escolher(concelhos_da_regiao[regiao_nome])
            vem.append(criar_dador(dia, conc, momento(dia, h_ini)))
        horas = np.sort(rng.uniform(h_ini, h_fim - 0.5, size=len(vem)))
        for i, hora in zip(rng.permutation(vem), horas):
            atender(int(i), id_sessao, dia, hora, id_posto)

# Estado final de cada dador no último dia (o sistema operacional só guarda o estado atual).
for i, dador in enumerate(t_dadores):
    if d_definitivo[i]:
        dador["estado_elegibilidade"] = "SUSPENSO_DEF"
    elif d_suspenso_ate[i] > ORD_FIM:
        dador["estado_elegibilidade"] = "SUSPENSO_TEMP"
    elif d_suspenso_ate[i]:  # a suspensão acabou: o sistema reativou-o na noite desse dia
        d_ultima_alteracao[i] = max(d_ultima_alteracao[i],
                                    momento(date.fromordinal(int(d_suspenso_ate[i])), 0.1))
    dador["updated_at"] = d_ultima_alteracao[i]

# --------------------------------------------------------------------------- 2. Laboratório
t_componentes = [dict(cod_componente=c, descricao=d, validade_dias=v, temperatura_conservacao=t)
                 for c, (d, v, t) in P.COMPONENTES.items()]
t_rececoes, t_analises, t_unidades_lab, t_pool = [], [], [], []
para_pools = defaultdict(list)
unidades_liberadas = []   # vão para o inventário: (cod, componente, grupo, validade, liberação, região)


def nova_unidade_lab(cod, comp, num_dadiva, grupo, volume, dia_colheita, producao, estado, motivo, liberacao, atualizado):
    t_unidades_lab.append(dict(
        id_unidade=len(t_unidades_lab) + 1, cod_unidade=cod, cod_componente=comp, num_dadiva=num_dadiva,
        grupo_sanguineo=formato_lab(grupo), volume_ml=volume, data_colheita=dia_colheita,
        data_producao=producao, data_validade=dia_colheita + timedelta(days=P.COMPONENTES[comp][1]),
        estado=estado, motivo_rejeicao=motivo, data_liberacao=liberacao, updated_at=atualizado))


for x in dadivas_para_lab:
    if x["movel"]:  # as sessões móveis só chegam ao laboratório na manhã seguinte
        rececao = momento(x["dia"] + timedelta(days=1), rng.uniform(8, 10))
    else:
        rececao = mais_horas(x["fim"], rng.uniform(1, 4))
    if rececao >= LIMITE:   # colhida no último dia, ainda a caminho do laboratório
        continue
    t_rececoes.append(dict(id_rececao=len(t_rececoes) + 1, num_dadiva=x["num_dadiva"],
                           data_hora_rececao=rececao, volume_ml=x["volume"], conforme=x["completa"],
                           observacoes=None if x["completa"] else "Volume insuficiente - não processada"))
    if not x["completa"]:
        continue
    grupo_lab = x["grupo"]
    if rng.random() < P.PROB_DISCREPANCIA_ABO:
        grupo_lab = escolher([g for g in P.GRUPOS if g != x["grupo"]])
    resultados = mais_horas(rececao, rng.uniform(18, 30))
    ultimo = resultados
    for teste in ["ABO_RH", "VIH", "VHB", "VHC", "SIFILIS"]:
        quando = mais_horas(resultados, rng.uniform(0, 1.5))
        ultimo = max(ultimo, quando)
        if quando >= LIMITE:   # resultado ainda não saiu
            continue
        resultado = formato_lab(grupo_lab) if teste == "ABO_RH" else (
            "POSITIVO" if x["positivo"] == teste else "NEGATIVO")
        t_analises.append(dict(id_analise=len(t_analises) + 1, num_dadiva=x["num_dadiva"], tipo_teste=teste,
                               resultado=resultado, data_hora_resultado=quando, cod_tecnico=escolher(R.TECNICOS)))
    liberacao = mais_horas(ultimo, rng.uniform(1, 3))
    producao = mais_horas(rececao, rng.uniform(2, 6))
    for comp, sufixo, vol in [("GV", "-GV", rng.normal(280, 15)), ("PLAS", "-PF", rng.normal(250, 20))]:
        cod = x["num_dadiva"] + sufixo
        if producao >= LIMITE:
            continue
        if x["positivo"] and ultimo >= LIMITE:   # positivo, mas o resultado ainda não saiu
            estado, motivo, lib, atualizado = "QUARENTENA", None, None, producao
        elif x["positivo"]:
            estado, motivo, lib, atualizado = "REJEITADA", f"Serologia positiva ({x['positivo']})", None, ultimo
        elif rng.random() < P.PROB_FALHA_PRODUCAO[comp]:
            motivo = "Hemólise" if comp == "GV" else escolher(["Lipémia", "Volume fora de especificação"])
            estado, lib, atualizado = "REJEITADA", None, producao
        elif liberacao >= LIMITE:
            estado, motivo, lib, atualizado = "QUARENTENA", None, None, producao
        else:
            estado, motivo, lib, atualizado = "LIBERADA", None, liberacao, liberacao
            unidades_liberadas.append((cod, comp, grupo_lab, x["dia"] + timedelta(days=P.COMPONENTES[comp][1]),
                                       liberacao, x["regiao"]))
        nova_unidade_lab(cod, comp, x["num_dadiva"], grupo_lab, int(vol), x["dia"], producao,
                         estado, motivo, lib, atualizado)
    para_pools[(x["dia"], grupo_lab)].append((x["num_dadiva"], x["positivo"], liberacao, ultimo, x["regiao"]))

# Plaquetas: juntam-se 4 dádivas do mesmo dia e do mesmo grupo. As que sobram não dão plaquetas.
sequencia_pool = Counter()
for (dia, grupo), dadivas in sorted(para_pools.items()):
    ordem = rng.permutation(len(dadivas))
    for inicio in range(0, len(ordem) - P.DADIVAS_POR_POOL_PLAQUETAS + 1, P.DADIVAS_POR_POOL_PLAQUETAS):
        membros = [dadivas[j] for j in ordem[inicio:inicio + P.DADIVAS_POR_POOL_PLAQUETAS]]
        sequencia_pool[dia.year] += 1
        cod = f"PQ{dia.year % 100:02d}{sequencia_pool[dia.year]:05d}"
        producao = momento(dia + timedelta(days=1), rng.uniform(10, 14))
        if producao >= LIMITE:
            continue
        pronto = max(producao, max(m[3] for m in membros))
        if pronto >= LIMITE:   # ainda faltam resultados de alguma dádiva do pool
            estado, motivo, lib, atualizado = "QUARENTENA", None, None, producao
        elif any(m[1] for m in membros):
            estado, motivo, lib = "REJEITADA", "Dádiva do pool com serologia positiva", None
            atualizado = max(producao, max(m[3] for m in membros))
        elif rng.random() < P.PROB_FALHA_PRODUCAO["PLQ"]:
            estado, motivo, lib, atualizado = "REJEITADA", "Contagem plaquetária baixa", None, producao
        elif mais_horas(pronto, 2) >= LIMITE:
            estado, motivo, lib, atualizado = "QUARENTENA", None, None, producao
        else:
            lib = mais_horas(pronto, 2)
            estado, motivo, atualizado = "LIBERADA", None, lib
            unidades_liberadas.append((cod, "PLQ", grupo, dia + timedelta(days=P.COMPONENTES["PLQ"][1]),
                                       lib, membros[0][4]))
        nova_unidade_lab(cod, "PLQ", None, grupo, int(rng.normal(300, 20)), dia, producao, estado, motivo, lib, atualizado)
        t_pool.extend(dict(cod_unidade=cod, num_dadiva=m[0]) for m in membros)

# --------------------------------------------------------------------------- 3. Pedidos Hospitalares
# A procura de cada (componente, grupo) é a oferta liberada desse par × o fator de procura.
oferta_por_dia = Counter()
for _, comp, grupo, *_ in unidades_liberadas:
    oferta_por_dia[(comp, grupo)] += 1 / len(DIAS)
procura_por_dia = {}
for (comp, grupo), oferta in oferta_por_dia.items():
    fator = {"GV": P.FATOR_PROCURA_GV.get(grupo, 1.0), "PLQ": P.FATOR_PROCURA_PLQ, "PLAS": P.FATOR_PROCURA_PLAS}[comp]
    procura_por_dia[(comp, grupo)] = oferta * fator

hospitais = [dict(cod=c, nome=n, tipo=t, concelho=conc, ritmo=P.PEDIDOS_SEMANA[t] / 7) for c, n, t, conc in R.HOSPITAIS]
soma_peso = sum(P.PESO_CONSUMO[h["tipo"]] for h in hospitais)
soma_peso_plq = sum(P.PESO_CONSUMO_PLQ[h["tipo"]] for h in hospitais)
p_emergente = P.PROB_URGENCIA[3]
for h in hospitais:
    quota = P.PESO_CONSUMO[h["tipo"]] / soma_peso
    quota_plq = P.PESO_CONSUMO_PLQ[h["tipo"]] / soma_peso_plq
    pedidos_normais_dia = h["ritmo"] * (1 - p_emergente)
    h["lambda"] = {}
    for (comp, grupo), procura in procura_por_dia.items():
        alvo = procura * (quota_plq if comp == "PLQ" else quota)
        if (comp, grupo) == ("GV", "O-"):  # parte do O- já chega pelos pedidos emergentes
            alvo -= h["ritmo"] * p_emergente * P.QTD_MEDIA_EMERGENTE_O_NEG
        if alvo > 0:
            h["lambda"][(comp, grupo)] = alvo / pedidos_normais_dia

CODIGO_PRODUTO = {"GV": "CE", "PLAS": "PFC", "PLQ": "CP"}
COMPONENTE_DO_PRODUTO = {v: k for k, v in CODIGO_PRODUTO.items()}
pedidos_do_dia = defaultdict(list)
t_pedidos, t_linhas = [], []
urgencias = list(P.PROB_URGENCIA)
for dia in DIAS:
    novos = []
    rampa = min(1.0, 0.5 + 0.5 * (dia - P.DATA_INICIO).days / P.RAMPA_PROCURA_DIAS)
    for h in hospitais:
        for _ in range(int(rng.poisson(h["ritmo"] * P.FATOR_DIA_SEMANA[dia.weekday()] * rampa))):
            probs = P.PROB_URGENCIA_VERAO if verao(dia) else P.PROB_URGENCIA
            urgencia = int(rng.choice(urgencias, p=[probs[u] for u in urgencias]))
            hora = rng.uniform(8, 16) if urgencia == 1 else rng.uniform(0, 24)
            if urgencia == 3:
                linhas = [("GV", "O-", int(rng.integers(1, 4)))]
            else:
                linhas = [(c, g, int(q)) for (c, g), lam in h["lambda"].items() if (q := rng.poisson(lam)) > 0]
            if linhas:
                novos.append((momento(dia, hora), h["cod"], urgencia, linhas))
    for instante, cod_hospital, urgencia, linhas in sorted(novos):
        num_pedido = len(t_pedidos) + 1
        cancelado = urgencia == 1 and rng.random() < P.PROB_PEDIDO_CANCELADO
        pedido = dict(num_pedido=num_pedido, cod_hospital=cod_hospital, data_hora_pedido=instante,
                      urgencia=urgencia, estado="CANCELADO" if cancelado else None,
                      observacoes=escolher(R.OBSERVACOES_PEDIDO) if rng.random() < 0.08 else None,
                      created_at=instante, updated_at=instante)
        t_pedidos.append(pedido)
        for n_linha, (comp, grupo, qtd) in enumerate(linhas, start=1):
            t_linhas.append(dict(id_linha=len(t_linhas) + 1, num_pedido=num_pedido, num_linha=n_linha,
                                 produto=CODIGO_PRODUTO[comp], grupo=grupo, quantidade=qtd,
                                 estado_linha="CANCELADA" if cancelado else None))
        pedidos_do_dia[instante.date().toordinal()].append(
            (pedido, t_linhas[len(t_linhas) - len(linhas):]))

# --------------------------------------------------------------------------- 4. Inventário
t_centros = [dict(id_centro=i + 1, nome=n, concelho=c, capacidade=cap) for i, (n, c, cap, _) in enumerate(R.CENTROS)]
centro_da_regiao = {r: i + 1 for i, (*_, regioes) in enumerate(R.CENTROS) for r in regioes}

COMPATIVEIS_GV = {"O-": ["O-"], "O+": ["O+", "O-"], "A-": ["A-", "O-"], "A+": ["A+", "A-", "O+", "O-"],
                  "B-": ["B-", "O-"], "B+": ["B+", "B-", "O+", "O-"], "AB-": ["AB-", "A-", "B-", "O-"],
                  "AB+": ["AB+", "AB-", "A+", "A-", "B+", "B-", "O+", "O-"]}
ABO_PLASMA = {"O": ["O", "A", "B", "AB"], "A": ["A", "AB"], "B": ["B", "AB"], "AB": ["AB"]}


def substitutos(comp, grupo, urgencia):
    """Grupos que podem ser expedidos para um pedido, por ordem de preferência."""
    if comp == "GV":
        lista = COMPATIVEIS_GV[grupo]
        if urgencia == 1 and grupo != "O-":   # o O- guarda-se para urgências
            lista = [g for g in lista if g != "O-"]
        return lista
    mesmo_abo = [grupo, grupo[:-1] + ("-" if grupo.endswith("+") else "+")]
    if comp == "PLAS":
        return mesmo_abo + [abo + rh for abo in ABO_PLASMA[grupo[:-1]] if abo != grupo[:-1] for rh in "+-"]
    return mesmo_abo + [g for g in P.GRUPOS if g not in mesmo_abo]   # plaquetas


u_cod, u_comp, u_grupo, u_validade, u_centro, u_entrada, u_dano = [], [], [], [], [], [], []
u_estado, u_atualizado = [], []
entradas_do_dia = defaultdict(list)
t_movimentos, t_expedicoes, t_exp_unidades = [], [], []


def movimento(u, tipo, instante, id_expedicao=None, motivo=None):
    t_movimentos.append(dict(id_movimento=len(t_movimentos) + 1, cod_unidade=u_cod[u], tipo_movimento=tipo,
                             data_hora=instante, id_centro=u_centro[u], id_expedicao=id_expedicao, motivo=motivo))
    u_estado[u] = {"ENTRADA": "DISPONIVEL", "EXPEDICAO": "EXPEDIDA", "EXPIRACAO": "EXPIRADA",
                   "DESCARTE": "DESCARTADA", "ENVIO_INDUSTRIA": "ENVIADA_INDUSTRIA"}[tipo]
    u_atualizado[u] = instante


def descartar(u):
    movimento(u, "DESCARTE", momento(date.fromordinal(u_dano[u]), rng.uniform(8, 20)),
              motivo=escolher(["Saco danificado", "Falha de temperatura na câmara"]))


for cod, comp, grupo, validade, liberacao, regiao in sorted(unidades_liberadas, key=lambda x: x[4]):
    u = len(u_cod)
    u_cod.append(cod); u_comp.append(comp); u_grupo.append(grupo); u_validade.append(validade)
    u_centro.append(centro_da_regiao[regiao]); u_entrada.append(liberacao)
    dano = None
    if rng.random() < P.PROB_DANO_ARMAZENAMENTO:
        dano = liberacao.date().toordinal() + int(rng.integers(1, max(2, (validade - liberacao.date()).days + 1)))
    u_dano.append(dano); u_estado.append(None); u_atualizado.append(None)
    entradas_do_dia[liberacao.date().toordinal()].append(u)

stock = defaultdict(list)   # (componente, grupo) -> heap de (validade, unidade): sai primeiro o que expira primeiro
ATRASO_EXPEDICAO = {1: (3, 20), 2: (1, 4), 3: (0.5, 1.5)}
ja_enviou_industria = set()
for dia in DIAS:
    ordinal = dia.toordinal()
    # Pedidos do dia: primeiro os mais urgentes.
    for pedido, linhas in sorted(pedidos_do_dia[ordinal], key=lambda p: (-p[0]["urgencia"], p[0]["data_hora_pedido"])):
        if pedido["estado"] == "CANCELADO":
            pedido["updated_at"] = min(mais_horas(pedido["created_at"], rng.uniform(0.5, 3)),
                                       LIMITE - timedelta(seconds=1))
            continue
        expedicao = mais_horas(pedido["data_hora_pedido"], rng.uniform(*ATRASO_EXPEDICAO[pedido["urgencia"]]))
        if expedicao >= LIMITE:   # pedido do último dia que só é expedido amanhã
            pedido["estado"] = "PENDENTE"
            for linha in linhas:
                linha["estado_linha"] = "PENDENTE"
            continue
        enviadas, fora_de_prazo = [], []
        dia_expedicao = expedicao.date().toordinal()
        for linha in linhas:
            comp, falta = COMPONENTE_DO_PRODUTO[linha["produto"]], linha["quantidade"]
            for grupo in substitutos(comp, linha["grupo"], pedido["urgencia"]):
                monte = stock[(comp, grupo)]
                while falta and monte:
                    _, u = heapq.heappop(monte)
                    if u_dano[u] is not None and u_dano[u] <= ordinal:
                        descartar(u)
                        continue
                    if u_validade[u].toordinal() < dia_expedicao:   # expira antes de sair: fica para hoje
                        fora_de_prazo.append(u)
                        continue
                    enviadas.append((u, linha["id_linha"]))
                    falta -= 1
                if not falta:
                    break
            linha["estado_linha"] = ("SATISFEITA" if falta == 0 else
                                     "NAO_SATISFEITA" if falta == linha["quantidade"] else "PARCIAL")
        for u in fora_de_prazo:
            heapq.heappush(stock[(u_comp[u], u_grupo[u])], (u_validade[u].toordinal(), u))
        estados = {lin["estado_linha"] for lin in linhas}
        pedido["estado"] = ("SATISFEITO" if estados == {"SATISFEITA"} else
                            "NAO_SATISFEITO" if estados == {"NAO_SATISFEITA"} else "PARCIAL")
        pedido["updated_at"] = expedicao
        if enviadas:
            id_exp = len(t_expedicoes) + 1
            centro = Counter(u_centro[u] for u, _ in enviadas).most_common(1)[0][0]
            t_expedicoes.append(dict(id_expedicao=id_exp, cod_hospital=pedido["cod_hospital"],
                                     num_pedido=pedido["num_pedido"], id_centro=centro, data_hora_expedicao=expedicao))
            for u, id_linha in enviadas:
                t_exp_unidades.append(dict(id_expedicao=id_exp, cod_unidade=u_cod[u], id_linha_pedido=id_linha))
                movimento(u, "EXPEDICAO", expedicao, id_expedicao=id_exp)

    # Plasma antigo vai para a indústria no 1.º dia útil de cada mês.
    if dia.weekday() < 5 and (dia.year, dia.month) not in ja_enviou_industria:
        ja_enviou_industria.add((dia.year, dia.month))
        limite = ordinal - P.PLASMA_DIAS_ATE_INDUSTRIA + P.COMPONENTES["PLAS"][1]
        for (comp, _), monte in stock.items():
            while comp == "PLAS" and monte and monte[0][0] <= limite:
                _, u = heapq.heappop(monte)
                if u_dano[u] is not None and u_dano[u] <= ordinal:
                    descartar(u)
                else:
                    movimento(u, "ENVIO_INDUSTRIA", momento(dia, rng.uniform(9, 11)), motivo="Excedente para fracionamento")

    # Fim do dia: o que expira hoje sai; o que foi liberado hoje fica disponível a partir de amanhã.
    for monte in stock.values():
        while monte and monte[0][0] <= ordinal:
            validade, u = heapq.heappop(monte)
            if u_dano[u] is not None and u_dano[u] <= validade:
                descartar(u)
            else:
                movimento(u, "EXPIRACAO", momento(date.fromordinal(validade), 23.9), motivo="Prazo de validade ultrapassado")
    for u in entradas_do_dia[ordinal]:
        movimento(u, "ENTRADA", u_entrada[u])
        heapq.heappush(stock[(u_comp[u], u_grupo[u])], (u_validade[u].toordinal(), u))

for monte in stock.values():   # o que ficou em stock no último dia
    for _, u in monte:
        if u_dano[u] is not None and u_dano[u] <= ORD_FIM:
            descartar(u)

t_unidades_inv = [dict(cod_unidade=u_cod[u], cod_componente=u_comp[u], grupo_sanguineo=u_grupo[u],
                       data_validade=u_validade[u], id_centro=u_centro[u], data_entrada=u_entrada[u],
                       estado_atual=u_estado[u], updated_at=u_atualizado[u])
                  for u in range(len(u_cod)) if u_estado[u] is not None]
t_movimentos.sort(key=lambda m: m["data_hora"])
for n, m in enumerate(t_movimentos, start=1):
    m["id_movimento"] = n

# Sistema de pedidos: os hospitais e as localidades, com as convenções do MySQL.
t_localidades = [dict(id_localidade=i + 1, concelho=sem_acentos(n).upper(), distrito=d)
                 for i, (_, n, d, _, _) in enumerate(R.CONCELHOS)]
localidade_do_concelho = {c[0]: i + 1 for i, c in enumerate(R.CONCELHOS)}
t_hospitais = []
for h in hospitais:
    criado = momento(date(2015, 1, 1) + timedelta(days=int(rng.integers(0, 2500))), 10)
    alterado = momento(date(2025, 1, 1) + timedelta(days=int(rng.integers(0, 600))), 11) if rng.random() < 0.3 else criado
    t_hospitais.append(dict(cod_hospital=h["cod"], nome=h["nome"], tipo=h["tipo"],
                            id_localidade=localidade_do_concelho[h["concelho"]], ativo=True,
                            created_at=criado, updated_at=alterado))


# --------------------------------------------------------------------------- escrever os CSV
def gravar(sistema, tabela, linhas, mysql=False, inteiros_com_nulos=()):
    pasta = PASTA_SAIDA / sistema
    pasta.mkdir(parents=True, exist_ok=True)
    df = pd.DataFrame(linhas)
    for coluna in inteiros_com_nulos:
        df[coluna] = df[coluna].astype("Int64")
    if mysql:   # o MySQL não tem verdadeiro/falso: usa 0 e 1
        for coluna in df.columns[df.dtypes == bool]:
            df[coluna] = df[coluna].astype(int)
    df.to_csv(pasta / f"{tabela}.csv", index=False, na_rep="\\N" if mysql else "",
              lineterminator="\n", date_format="%Y-%m-%d %H:%M:%S", encoding="utf-8")
    return len(df)


contagens = {
    "dadores/concelhos": gravar("dadores", "concelhos", t_concelhos),
    "dadores/postos_colheita": gravar("dadores", "postos_colheita", t_postos),
    "dadores/dadores": gravar("dadores", "dadores", t_dadores),
    "dadores/sessoes_colheita": gravar("dadores", "sessoes_colheita", t_sessoes),
    "dadores/atendimentos": gravar("dadores", "atendimentos", t_atendimentos),
    "dadores/triagens": gravar("dadores", "triagens", t_triagens),
    "dadores/suspensoes": gravar("dadores", "suspensoes", t_suspensoes, inteiros_com_nulos=["id_atendimento"]),
    "dadores/dadivas": gravar("dadores", "dadivas", t_dadivas),
    "laboratorio/componentes": gravar("laboratorio", "componentes", t_componentes),
    "laboratorio/rececoes": gravar("laboratorio", "rececoes", t_rececoes),
    "laboratorio/analises": gravar("laboratorio", "analises", t_analises),
    "laboratorio/unidades": gravar("laboratorio", "unidades", t_unidades_lab),
    "laboratorio/pool_plaquetas": gravar("laboratorio", "pool_plaquetas", t_pool),
    "inventario/centros": gravar("inventario", "centros", t_centros),
    "inventario/unidades": gravar("inventario", "unidades", t_unidades_inv),
    "inventario/expedicoes": gravar("inventario", "expedicoes", t_expedicoes),
    "inventario/expedicao_unidades": gravar("inventario", "expedicao_unidades", t_exp_unidades),
    "inventario/movimentos": gravar("inventario", "movimentos", t_movimentos, inteiros_com_nulos=["id_expedicao"]),
    "pedidos/localidades": gravar("pedidos", "localidades", t_localidades, mysql=True),
    "pedidos/hospitais": gravar("pedidos", "hospitais", t_hospitais, mysql=True),
    "pedidos/pedidos": gravar("pedidos", "pedidos", t_pedidos, mysql=True),
    "pedidos/linhas_pedido": gravar("pedidos", "linhas_pedido", t_linhas, mysql=True),
}

print(f"CSV escritos em {PASTA_SAIDA}")
for nome, n in contagens.items():
    print(f"  {nome:32s} {n:>9,}".replace(",", " "))
