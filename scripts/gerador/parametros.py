"""Pressupostos do gerador. Explicados em docs/gerador-pressupostos.md.

Mudar um valor aqui muda os dados gerados. A semente fixa garante que, com os mesmos
parâmetros, saem sempre exatamente os mesmos dados.
"""
from datetime import date

SEMENTE = 2026

# Período do histórico (a carga inicial). O dia seguinte, 2026-12-01, fica para a demo de CDC.
# Nov. e dez. de 2024 são o arranque: o inventário começa vazio e a procura sobe aos poucos
# até o stock estabilizar. As análises usam DATA_INICIO_ANALISE em diante.
DATA_INICIO = date(2024, 11, 1)
DATA_INICIO_ANALISE = date(2025, 1, 1)
DATA_FIM = date(2026, 11, 30)
RAMPA_PROCURA_DIAS = 30                 # a procura começa a 50% e chega a 100% ao fim de 30 dias

# ---------------------------------------------------------------- dadores
# 30 000 registados no fim do período: ~21 000 já existiam, os restantes entram durante o período.
DADORES_INICIAIS = 21_000
PROB_DADOR_NOVO_NO_ATENDIMENTO = 0.14   # parte dos atendimentos que são de pessoas a registar-se nesse dia
PROB_DADOR_ADORMECIDO = 0.25            # registados que quase nunca aparecem (explica 60% ativos)
INTERVALO_MIN_DIAS = {"M": 90, "F": 120}  # intervalo legal entre dádivas (4 por ano homens, 3 mulheres)

# Distribuição dos grupos na população (= nos dadores).
GRUPOS = ["O+", "A+", "B+", "AB+", "O-", "A-", "B-", "AB-"]
PROB_GRUPOS = [0.36, 0.40, 0.069, 0.029, 0.06, 0.065, 0.012, 0.005]

# ---------------------------------------------------------------- colheita
# Capacidade: 4 postos fixos × 14 atendimentos por dia útil + 12 sessões móveis por semana × 32.
ATENDIMENTOS_POSTO_FIXO = 14
ATENDIMENTOS_SESSAO_MOVEL = 32
# Dias da semana das 12 sessões móveis (0 = segunda): mais ao fim de semana.
SESSOES_MOVEIS_POR_DIA_SEMANA = {1: 1, 2: 1, 3: 2, 4: 2, 5: 3, 6: 3}
PROB_SESSAO_CANCELADA = 0.01
# Sazonalidade das dádivas (férias): julho -15%, agosto -25%, 1 a 15 de setembro -10%,
# quinzena do Natal (15 dez a 6 jan) -25%. A procura não baixa.
FATOR_EPOCA = {"julho": 0.85, "agosto": 0.75, "inicio_setembro": 0.90, "natal": 0.75}
PROB_DADOR_FORA_DA_REGIAO = 0.15        # peso relativo de quem doa fora da sua região

# Triagem: 12% de suspensões no total (mais em mulheres e em quem doa pela primeira vez).
PROB_SUSPENSAO = {"M": 0.09, "F": 0.15}
FATOR_SUSPENSAO_PRIMEIRA_VEZ = 1.4
# motivo: (peso em homens, peso em mulheres, tipo, dias de suspensão; None = definitiva)
MOTIVOS_SUSPENSAO = {
    "Hemoglobina baixa":              (0.20, 0.55, "TEMPORARIA", 90),
    "Tensão arterial fora do limite": (0.20, 0.10, "TEMPORARIA", 30),
    "Medicação":                      (0.18, 0.12, "TEMPORARIA", 30),
    "Viagem a zona de risco":         (0.15, 0.08, "TEMPORARIA", 180),
    "Tatuagem ou piercing recente":   (0.12, 0.08, "TEMPORARIA", 120),
    "Comportamento de risco":         (0.10, 0.04, "TEMPORARIA", 365),
    "Doença crónica":                 (0.05, 0.03, "DEFINITIVA", None),
}
PROB_DADIVA_INCOMPLETA = 0.03           # volume abaixo do mínimo: o laboratório não a processa

# ---------------------------------------------------------------- laboratório
# Taxa de resultado positivo por teste (por dádiva). Em quem doa pela primeira vez é 5× maior.
PROB_POSITIVO = {"VIH": 0.0001, "VHB": 0.001, "VHC": 0.0005, "SIFILIS": 0.0015}
FATOR_POSITIVO_PRIMEIRA_VEZ = 5
PROB_DISCREPANCIA_ABO = 0.0005          # o laboratório tipa um grupo diferente do declarado
COMPONENTES = {  # código: (descrição, validade em dias, conservação)
    "GV": ("Concentrado de glóbulos vermelhos", 42, "2 a 6 ºC"),
    "PLAS": ("Plasma fresco congelado", 365, "-25 ºC ou menos"),
    "PLQ": ("Pool de plaquetas (4 dádivas)", 5, "20 a 24 ºC em agitação"),
}
PROB_FALHA_PRODUCAO = {"GV": 0.006, "PLAS": 0.004, "PLQ": 0.01}
DADIVAS_POR_POOL_PLAQUETAS = 4

# ---------------------------------------------------------------- inventário
PROB_DANO_ARMAZENAMENTO = 0.002         # unidades descartadas por dano ou falha de temperatura
PLASMA_DIAS_ATE_INDUSTRIA = 60          # plasma com mais de 60 dias vai para a indústria (1.º dia útil do mês)

# ---------------------------------------------------------------- pedidos
# A procura de cada grupo é a oferta desse grupo × um fator. Acima de 1 há rutura, abaixo há sobra.
# O-: 1.03 porque se usa em urgências sem tipagem (e há mais no verão, ver abaixo). AB+: 0.82, daí o desperdício.
FATOR_PROCURA_GV = {"O-": 1.03, "A-": 1.03, "O+": 0.97, "A+": 0.96,
                    "B+": 0.95, "B-": 0.95, "AB-": 0.90, "AB+": 0.82}
FATOR_PROCURA_PLQ = 0.88                # quase tudo pedido, mas só em dias úteis: as do fim de semana expiram
FATOR_PROCURA_PLAS = 0.45               # o resto vai para a indústria
# Hospitais: pedidos por semana e peso no consumo, por tipo.
PEDIDOS_SEMANA = {"CENTRAL": 6, "DISTRITAL": 3.5, "PRIVADO": 2}
PESO_CONSUMO = {"CENTRAL": 10, "DISTRITAL": 4, "PRIVADO": 1}
PESO_CONSUMO_PLQ = {"CENTRAL": 10, "DISTRITAL": 2, "PRIVADO": 0}
FATOR_DIA_SEMANA = [1.2, 1.2, 1.2, 1.2, 1.2, 0.6, 0.4]   # segunda a domingo (média 1)
PROB_URGENCIA = {1: 0.80, 2: 0.15, 3: 0.05}              # 1 rotina, 2 urgente, 3 emergente
PROB_URGENCIA_VERAO = {1: 0.77, 2: 0.15, 3: 0.08}        # julho a setembro: mais acidentes, mais O- emergente
QTD_MEDIA_EMERGENTE_O_NEG = 2           # pedido emergente = só glóbulos vermelhos O-, 1 a 3 unidades
PROB_PEDIDO_CANCELADO = 0.02
