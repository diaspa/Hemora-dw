"""Dados de referência fixos: concelhos, postos, centros, hospitais, nomes e feriados.

Os concelhos são reais (dados públicos). Postos, centros, hospitais e pessoas são fictícios.
"""
from datetime import date

# código, nome, distrito, região (NUTS III), população aproximada em milhares
CONCELHOS = [
    ("0603", "Coimbra", "Coimbra", "Região de Coimbra", 140),
    ("0605", "Figueira da Foz", "Coimbra", "Região de Coimbra", 59),
    ("0602", "Cantanhede", "Coimbra", "Região de Coimbra", 35),
    ("0611", "Montemor-o-Velho", "Coimbra", "Região de Coimbra", 25),
    ("0607", "Lousã", "Coimbra", "Região de Coimbra", 17),
    ("0105", "Aveiro", "Aveiro", "Região de Aveiro", 80),
    ("0110", "Ílhavo", "Aveiro", "Região de Aveiro", 39),
    ("0101", "Águeda", "Aveiro", "Região de Aveiro", 46),
    ("0115", "Ovar", "Aveiro", "Região de Aveiro", 55),
    ("0114", "Oliveira do Bairro", "Aveiro", "Região de Aveiro", 23),
    ("1009", "Leiria", "Leiria", "Região de Leiria", 128),
    ("1010", "Marinha Grande", "Leiria", "Região de Leiria", 33),
    ("1015", "Pombal", "Leiria", "Região de Leiria", 52),
    ("1004", "Batalha", "Leiria", "Região de Leiria", 16),
    ("1013", "Porto de Mós", "Leiria", "Região de Leiria", 24),
]
REGIOES = ["Região de Coimbra", "Região de Aveiro", "Região de Leiria"]

# Postos fixos: nome, concelho
POSTOS_FIXOS = [
    ("Centro de Colheita de Coimbra", "0603"),
    ("Centro de Colheita de Aveiro", "0105"),
    ("Centro de Colheita de Leiria", "1009"),
    ("Posto Fixo da Figueira da Foz", "0605"),
]
# Locais das sessões móveis: nome, concelho
LOCAIS_MOVEIS = [
    ("Escola Secundária do Mondego", "0603"), ("Polo Universitário Norte", "0603"),
    ("Junta de Freguesia de Buarcos", "0605"), ("Quartel dos Bombeiros de Cantanhede", "0602"),
    ("Pavilhão Municipal de Montemor", "0611"), ("Centro Cultural da Lousã", "0607"),
    ("Parque Empresarial de Aveiro", "0105"), ("Universidade - Campus da Ria", "0105"),
    ("Junta de Freguesia da Gafanha", "0110"), ("Fábrica Cerâmica do Vouga", "0101"),
    ("Pavilhão Desportivo de Ovar", "0115"), ("Escola Básica de Oliveira do Bairro", "0114"),
    ("Mercado Municipal de Leiria", "1009"), ("Instituto Politécnico - Campus 2", "1009"),
    ("Vidreira da Marinha", "1010"), ("Centro Paroquial de Pombal", "1015"),
    ("Mosteiro - Salão Paroquial", "1004"), ("Junta de Freguesia de Mira de Aire", "1013"),
    ("Associação Recreativa de Esgueira", "0105"), ("Seminário de Coimbra", "0603"),
]

# Centros de armazenamento do inventário: nome, concelho, capacidade, regiões que abastece
CENTROS = [
    ("Centro de Armazenamento de Coimbra", "Coimbra", 6000, ["Região de Coimbra", "Região de Aveiro"]),
    ("Centro de Armazenamento de Leiria", "Leiria", 2500, ["Região de Leiria"]),
]

# Hospitais clientes: código, nome, tipo, concelho
HOSPITAIS = [
    ("H01", "Hospital Central do Mondego", "CENTRAL", "0603"),
    ("H02", "Hospital Central da Ria", "CENTRAL", "0105"),
    ("H03", "Hospital Central do Lis", "CENTRAL", "1009"),
    ("H04", "Hospital Distrital da Foz do Mondego", "DISTRITAL", "0605"),
    ("H05", "Hospital Distrital da Gândara", "DISTRITAL", "0602"),
    ("H06", "Hospital Distrital do Vouga", "DISTRITAL", "0101"),
    ("H07", "Hospital Distrital de Ovar Norte", "DISTRITAL", "0115"),
    ("H08", "Hospital Distrital da Gafanha", "DISTRITAL", "0110"),
    ("H09", "Hospital Distrital de Pombal Sul", "DISTRITAL", "1015"),
    ("H10", "Hospital Distrital do Pinhal", "DISTRITAL", "1010"),
    ("H11", "Hospital Distrital da Serra da Lousã", "DISTRITAL", "0607"),
    ("H12", "Clínica São Mateus", "PRIVADO", "0603"),
    ("H13", "Clínica Santa Teresa", "PRIVADO", "0603"),
    ("H14", "Hospital Particular do Choupal", "PRIVADO", "0603"),
    ("H15", "Clínica Beira-Ria", "PRIVADO", "0105"),
    ("H16", "Clínica Albuquerque", "PRIVADO", "0105"),
    ("H17", "Hospital Particular de Esgueira", "PRIVADO", "0105"),
    ("H18", "Clínica do Lis", "PRIVADO", "1009"),
    ("H19", "Clínica Nossa Senhora da Encarnação", "PRIVADO", "1009"),
    ("H20", "Hospital Particular do Castelo", "PRIVADO", "1009"),
    ("H21", "Clínica da Marinha", "PRIVADO", "1010"),
    ("H22", "Clínica Bairradina", "PRIVADO", "0114"),
    ("H23", "Clínica Montemorense", "PRIVADO", "0611"),
    ("H24", "Clínica da Batalha", "PRIVADO", "1004"),
    ("H25", "Clínica Ovarense", "PRIVADO", "0115"),
]

NOMES_M = ["João", "José", "António", "Francisco", "Manuel", "Rui", "Pedro", "Tiago", "Miguel",
           "Luís", "Carlos", "Paulo", "Nuno", "Bruno", "Ricardo", "André", "Diogo", "Gonçalo",
           "Duarte", "Rodrigo", "Martim", "Afonso", "Tomás", "Hugo", "Sérgio", "Jorge", "Vítor",
           "Fernando", "Alexandre", "Daniel", "Filipe", "Gabriel", "Henrique", "Leonardo", "Mário",
           "Rafael", "Samuel", "Vasco", "Bernardo", "Simão"]
NOMES_F = ["Maria", "Ana", "Joana", "Inês", "Beatriz", "Mariana", "Catarina", "Sofia", "Rita",
           "Carla", "Sara", "Marta", "Patrícia", "Teresa", "Helena", "Cláudia", "Filipa", "Leonor",
           "Matilde", "Carolina", "Daniela", "Raquel", "Susana", "Vera", "Andreia", "Diana",
           "Fernanda", "Isabel", "Luísa", "Mónica", "Paula", "Sónia", "Tânia", "Vanessa", "Alice",
           "Bárbara", "Clara", "Eva", "Francisca", "Lara"]
APELIDOS = ["Silva", "Santos", "Ferreira", "Pereira", "Oliveira", "Costa", "Rodrigues", "Martins",
            "Jesus", "Sousa", "Fernandes", "Gonçalves", "Gomes", "Lopes", "Marques", "Alves",
            "Almeida", "Ribeiro", "Pinto", "Carvalho", "Teixeira", "Moreira", "Correia", "Mendes",
            "Nunes", "Soares", "Vieira", "Monteiro", "Cardoso", "Rocha", "Raposo", "Neves",
            "Coelho", "Cruz", "Cunha", "Pires", "Ramos", "Reis", "Simões", "Antunes", "Matos",
            "Fonseca", "Machado", "Araújo", "Barbosa", "Tavares", "Lourenço", "Castro", "Figueiredo",
            "Azevedo", "Freitas", "Henriques", "Batista", "Faria", "Brito", "Valente", "Seabra",
            "Gaspar", "Leal", "Abreu", "Amaral", "Branco", "Campos", "Duarte", "Esteves", "Guerra",
            "Loureiro", "Miranda", "Morais", "Nogueira", "Paiva", "Quintela", "Sá", "Torres", "Vaz"]
RUAS = ["Rua", "Avenida", "Travessa", "Largo", "Rua Dr.", "Praceta"]
DOMINIOS_EMAIL = ["exemplo.pt", "exemplo.com", "correio-teste.pt"]

MEDICOS = [f"MED{i:02d}" for i in range(1, 13)]
TECNICOS = [f"TL{i:02d}" for i in range(1, 9)]

OBSERVACOES_PEDIDO = ["Cirurgia programada", "Doente oncológico", "Hemorragia digestiva",
                      "Politraumatizado", "Anemia crónica", "Parto com complicações",
                      "Reposição de stock do serviço"]

FERIADOS = {
    date(2024, 11, 1), date(2024, 12, 1), date(2024, 12, 8), date(2024, 12, 25),
    date(2025, 1, 1), date(2025, 4, 18), date(2025, 4, 25), date(2025, 5, 1), date(2025, 6, 10),
    date(2025, 6, 19), date(2025, 8, 15), date(2025, 10, 5), date(2025, 11, 1), date(2025, 12, 1),
    date(2025, 12, 8), date(2025, 12, 25),
    date(2026, 1, 1), date(2026, 4, 3), date(2026, 4, 25), date(2026, 5, 1), date(2026, 6, 4),
    date(2026, 6, 10), date(2026, 8, 15), date(2026, 10, 5), date(2026, 11, 1),
}
