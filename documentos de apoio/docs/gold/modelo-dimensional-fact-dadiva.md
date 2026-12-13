# Modelo dimensional da fact\_dadiva

O star principal da Hemora modela o atendimento do dador num centro de colheita, com os quatro passos de Kimball e a aditividade de cada medida. A única dimensão SCD2 é a `dim_dador`.

## Passo 1. Processo de negócio

O star modela o atendimento do dador num centro de colheita, desde o check-in até ao check-out. Cada atendimento passa por até cinco momentos: check-in, triagem, colheita, check-out e, se for caso disso, suspensão. É o ponto em que o sangue entra na rede da Hemora, e por isso a base para planear as recolhas e perceber porque falta sangue de certos grupos.

## Passo 2. Granularidade

Uma linha por **atendimento de um dador**, ou seja, uma visita completa ao centro de colheita, do check-in ao check-out. A chave é o `num_atendimento`, uma dimensão degenerada que liga a tabela aos cinco factos de detalhe (`fact_check_in`, `fact_triagem`, `fact_colheita`, `fact_check_out`, `fact_suspensao`). É um *accumulating snapshot*: a linha reúne os cinco marcos da visita lado a lado, cada um com a sua data.

**Casos limite**

- Dador que chega e não é triado (previsto no modelo, mas não ocorre nos dados atuais): os marcos que não aconteceram apontam para a linha 0 da `dim_data`, "Não aplicável".
- Dador triado como inapto: tem triagem, mas não tem colheita.
- Colheita interrompida: aparece nas medidas do funil (`deu_sangue`, `dadiva_completa`) e na `dim_estado_dadiva` como "Interrompida".
- O mesmo dador volta mais tarde: é outro atendimento, com outro `num_atendimento`, e por isso outra linha.
- Dador suspenso: a suspensão é registada em `fact_suspensao`, ligada ao atendimento.

**Alternativas consideradas**

| Grão | Vantagem | Problema |
| --- | --- | --- |
| Um por acontecimento (check-in, triagem, colheita...) | Máximo detalhe | Para responder a uma pergunta sobre a visita toda é preciso juntar várias tabelas |
| Um por dador e por mês | Resposta rápida para totais | Perde-se a sequência da visita e o motivo de inaptidão de cada atendimento |
| Um por saco de sangue colhido | Liga ao produto | Deixa de fora os dadores inaptos ou que não chegaram a doar, e é o início de outra cadeia |

**Justificação.** O atendimento é a menor unidade que descreve a visita inteira, incluindo as que não resultam em dádiva. Isso permite medir o funil (chegou, foi triado, apto, doou, dádiva completa) numa só linha e agregar por qualquer dimensão. Os acontecimentos individuais continuam disponíveis nos cinco factos de detalhe.

## Passo 3. Dimensões

| Dimensão | O que descreve | Hierarquia | Chave | Notas |
| --- | --- | --- | --- | --- |
| `dim_data` (5 papéis) | Chegada, triagem, colheita, saída e receção do saco | dia, mês, ano | `sk_data` (AAAAMMDD) | Linha 0 "Não aplicável" e linha -1 "Ainda não entregue" |
| `dim_hora` | Hora de chegada | hora, período do dia | `sk_hora` | 24 linhas |
| `dim_dador` | O dador | concelho, distrito, região; grupo ABO e Rh | `sk_dador` (sequência), chave de negócio `cod_dador` | **SCD tipo 2**: concelho, distrito, região e elegibilidade criam versão nova. Linha 0 "DESCONHECIDO" |
| `dim_ponto_recolha` | Onde se doou | ponto, concelho, distrito, região | `sk_ponto_recolha` (igual ao `id_posto` da origem) | **SCD tipo 1**: as mudanças sobrepõem o valor antigo. As colunas de validade existem mas não guardam histórico. Linha 0 "Não aplicável" (pools de plaquetas) |
| `dim_grupo_sanguineo` | Grupo do dador | grupo, grupo ABO e fator Rh | `sk_grupo_sanguineo` | 8 grupos, conforme com as outras cadeias |
| `dim_resultado_triagem` | Apto ou inapto, com motivo | n/a | `sk_resultado_triagem` | Dimensão *junk*. Linha 0 "Não triado" |
| `dim_estado_dadiva` | Sem colheita, completa ou interrompida | n/a | `sk_estado_dadiva` | Dimensão *junk*. Linha 0 "Sem colheita" |
| `dim_conformidade` | O saco estava conforme à chegada ao laboratório? | n/a | `sk_conformidade` | Dimensão *junk*. Linha 0: o saco nunca deu entrada |
| `dim_resultado_atendimento` | Como acabou a visita e se deu sangue | n/a | `sk_resultado_atendimento` | Fixa |

**Dimensões degeneradas** (sem tabela própria, ficam no facto): `num_atendimento`, `num_sessao`, `num_dadiva`.

**Role-playing.** A `dim_data` é usada cinco vezes na mesma tabela, uma por marco da visita.

**SCD2 da `dim_dador`.** A validade é ao dia: uma mudança a meio do dia vale para o dia inteiro. Quando um atributo de tipo 2 muda, a versão antiga fecha com `data_fim` e `is_current = 0`, e abre-se uma nova. Os atributos de tipo 1 (como o telefone) sobrepõem-se e nem entram no Gold. Exemplo da demonstração: o dador 110247 passa da Região de Coimbra para a Região de Leiria a 2026-12-01, e fica com duas versões.

## Passo 4. Factos e medidas

Origem comum: os factos de detalhe `fact_check_in`, `fact_triagem`, `fact_colheita` e `fact_check_out`, juntos por `num_atendimento`. A Silver (`sgdd_triagens`, `sgdd_dadivas`, `sil_rececoes`) fornece só os instantes que os detalhes não guardam.

| Medida | Unidade | Regra de cálculo | Tipo |
| --- | --- | --- | --- |
| `qtd_atendimentos` | contagem | 1 por linha | Aditiva |
| `passou_triagem` | 0 ou 1 | 1 se a triagem deu apto, 0 se inapto ou não triado | Aditiva |
| `deu_sangue` | 0 ou 1 | 1 se existe colheita para o atendimento | Aditiva |
| `dadiva_completa` | 0 ou 1 | 1 se a colheita terminou completa | Aditiva |
| `saco_conforme` | 0 ou 1 | 1 se o saco chegou conforme ao laboratório | Aditiva |
| `volume_ml` | ml | Volume colhido, 0 se não houve colheita | Aditiva |
| `min_chegada_triagem` | minutos | Espera entre a chegada e a triagem. Vazio se não houve triagem | Não aditiva na prática (usa-se a média) |
| `min_triagem_colheita` | minutos | Da triagem ao início da colheita. Vazio se um dos marcos não aconteceu | Idem |
| `min_colheita_saida` | minutos | Duração da colheita mais 15 minutos | Idem |
| `min_visita_total` | minutos | Duração da visita, do check-in ao check-out | Idem |
| `horas_colheita_rececao` | horas | Da colheita à receção no laboratório. Vazio se o saco não chegou | Idem |

## Aditividade

Todas as medidas de contagem e de funil (0 ou 1) somam-se em qualquer dimensão: data, hora, dador, ponto de recolha, grupo, resultados. As durações só fazem sentido como média, e a média tem de ignorar os vazios (a função `avg` já o faz; não se deve dividir por `qtd_atendimentos`). Não há medidas semi-aditivas nesta tabela.

Um indicador que é uma taxa nunca se soma. Calcula-se como a divisão de duas somas, já agregadas.

| Indicador | Cálculo | Componentes aditivas |
| --- | --- | --- |
| Taxa de aproveitamento | soma(`saco_conforme`) / contagem de atendimentos | `saco_conforme`, `qtd_atendimentos` |
| Taxa de inaptidão | atendimentos com `passou_triagem` = 0 / atendimentos | `passou_triagem`, `qtd_atendimentos` |
| Taxa de interrupção | atendimentos com `deu_sangue` = 1 e `dadiva_completa` = 0 / soma(`deu_sangue`) | `deu_sangue`, `dadiva_completa` |
| Volume médio por dádiva | soma(`volume_ml`) / soma(`deu_sangue`) | `volume_ml`, `deu_sangue` |
| Espera média até à triagem | média de `min_chegada_triagem` | n/a |
| Duração média da visita | média de `min_visita_total` | n/a |

## Dicionário de dados

Tipos tal como estão em `dw/04_gold.sql`. PK = chave primária, FK = chave estrangeira.

| Tabela | Coluna | Tipo | Descrição |
| --- | --- | --- | --- |
| `fact_dadiva` | `sk_data_chegada` | INT, FK `dim_data` | Dia da chegada ao centro |
| `fact_dadiva` | `sk_hora_chegada` | INT, FK `dim_hora` | Hora da chegada |
| `fact_dadiva` | `sk_data_triagem` | INT, FK `dim_data` | Dia da triagem. 0 se não houve |
| `fact_dadiva` | `sk_data_colheita` | INT, FK `dim_data` | Dia da colheita. 0 se não houve |
| `fact_dadiva` | `sk_data_saida` | INT, FK `dim_data` | Dia do check-out. 0 se não houve |
| `fact_dadiva` | `sk_data_rececao` | INT, FK `dim_data` | Dia em que o saco foi rececionado no laboratório. 0 se não chegou |
| `fact_dadiva` | `sk_dador` | INT, FK `dim_dador` | Versão do dador válida na data do atendimento |
| `fact_dadiva` | `sk_ponto_recolha` | INT, FK `dim_ponto_recolha` | Posto onde decorreu a visita |
| `fact_dadiva` | `sk_grupo_sanguineo` | INT, FK `dim_grupo_sanguineo` | Grupo sanguíneo do dador |
| `fact_dadiva` | `sk_resultado_triagem` | INT, FK `dim_resultado_triagem` | Apto ou inapto, com motivo. 0 se não triado |
| `fact_dadiva` | `sk_estado_dadiva` | INT, FK `dim_estado_dadiva` | Estado da dádiva. 0 se não houve colheita |
| `fact_dadiva` | `sk_conformidade` | INT, FK `dim_conformidade` | Conformidade do saco à chegada ao laboratório. 0 se nunca deu entrada |
| `fact_dadiva` | `sk_resultado_atendimento` | INT, FK `dim_resultado_atendimento` | Como acabou a visita |
| `fact_dadiva` | `num_atendimento` | BIGINT, PK | Número do atendimento na origem (dimensão degenerada) |
| `fact_dadiva` | `num_sessao` | INT | Número da sessão de colheita (dimensão degenerada) |
| `fact_dadiva` | `num_dadiva` | VARCHAR(12) | Número da dádiva. Vazio se não houve colheita (dimensão degenerada) |
| `fact_dadiva` | `qtd_atendimentos` | INT | Contagem de atendimentos: 1 por linha |
| `fact_dadiva` | `passou_triagem` | INT (0 ou 1) | 1 se a triagem deu apto |
| `fact_dadiva` | `deu_sangue` | INT (0 ou 1) | 1 se houve colheita |
| `fact_dadiva` | `dadiva_completa` | INT (0 ou 1) | 1 se a colheita terminou completa |
| `fact_dadiva` | `saco_conforme` | INT (0 ou 1) | 1 se o saco chegou conforme ao laboratório |
| `fact_dadiva` | `volume_ml` | SMALLINT | Volume colhido em ml. 0 se não houve colheita |
| `fact_dadiva` | `min_chegada_triagem` | NUMERIC(6,1) | Espera entre a chegada e a triagem, em minutos |
| `fact_dadiva` | `min_triagem_colheita` | NUMERIC(6,1) | Minutos entre a triagem e o início da colheita |
| `fact_dadiva` | `min_colheita_saida` | NUMERIC(6,1) | Duração da colheita mais 15 minutos, em minutos |
| `fact_dadiva` | `min_visita_total` | NUMERIC(6,1) | Duração total da visita, em minutos |
| `fact_dadiva` | `horas_colheita_rececao` | NUMERIC(6,1) | Horas entre a colheita e a receção no laboratório |
| `dim_data` | `sk_data` | INT, PK | Data no formato AAAAMMDD. 0 = não aplicável, -1 = ainda não entregue |
| `dim_data` | `data` | DATE | Data do calendário |
| `dim_data` | `dia` | INT | Dia do mês |
| `dim_data` | `dia_semana` | VARCHAR(20) | Nome do dia da semana |
| `dim_data` | `mes_num` | INT | Número do mês |
| `dim_data` | `mes` | VARCHAR(20) | Nome do mês |
| `dim_data` | `ano` | INT | Ano |
| `dim_data` | `fim_semana` | BOOLEAN | Verdadeiro se for fim de semana |
| `dim_hora` | `sk_hora` | INT, PK | Hora do dia |
| `dim_hora` | `hora_label` | VARCHAR(13) | Etiqueta da hora |
| `dim_hora` | `periodo_dia` | VARCHAR(10) | Período do dia |
| `dim_grupo_sanguineo` | `sk_grupo_sanguineo` | INT, PK | Chave da dimensão |
| `dim_grupo_sanguineo` | `grupo` | VARCHAR(3), único | Grupo sanguíneo completo |
| `dim_grupo_sanguineo` | `grupo_abo` | VARCHAR(2) | Parte ABO do grupo |
| `dim_grupo_sanguineo` | `fator_rh` | CHAR(1) | Fator Rh |
| `dim_ponto_recolha` | `sk_ponto_recolha` | INT, PK | Igual ao `id_posto` do sistema de origem. 0 = não aplicável |
| `dim_ponto_recolha` | `nome` | VARCHAR(100) | Nome do posto |
| `dim_ponto_recolha` | `tipo` | VARCHAR(10) | Posto fixo ou móvel |
| `dim_ponto_recolha` | `concelho` | VARCHAR(60) | Concelho do posto |
| `dim_ponto_recolha` | `distrito` | VARCHAR(30) | Distrito do posto |
| `dim_ponto_recolha` | `regiao` | VARCHAR(40) | Região do posto |
| `dim_ponto_recolha` | `data_inicio` | DATE | Início da validade (data de criação do posto) |
| `dim_ponto_recolha` | `data_fim` | DATE | Fim da validade. Vazio |
| `dim_ponto_recolha` | `is_current` | INT (0 ou 1) | Sempre 1: não há histórico de versões |
| `dim_dador` | `sk_dador` | INT, PK | Chave da versão do dador, gerada por sequência. 0 = desconhecido |
| `dim_dador` | `cod_dador` | VARCHAR(20) | Chave de negócio: identificador do dador na origem |
| `dim_dador` | `data_nascimento` | DATE | Data de nascimento |
| `dim_dador` | `sexo` | CHAR(1) | Sexo |
| `dim_dador` | `grupo_sanguineo` | VARCHAR(3) | Grupo sanguíneo completo |
| `dim_dador` | `grupo_abo` | VARCHAR(2) | Parte ABO do grupo |
| `dim_dador` | `fator_rh` | CHAR(1) | Fator Rh |
| `dim_dador` | `concelho` | VARCHAR(60) | Concelho de residência (SCD2) |
| `dim_dador` | `distrito` | VARCHAR(30) | Distrito de residência (SCD2) |
| `dim_dador` | `regiao` | VARCHAR(40) | Região de residência (SCD2) |
| `dim_dador` | `estado_elegibilidade` | VARCHAR(20) | Estado de elegibilidade para doar (SCD2) |
| `dim_dador` | `data_inicio` | DATE | Início da validade desta versão |
| `dim_dador` | `data_fim` | DATE | Fim da validade. Vazio na versão atual |
| `dim_dador` | `is_current` | INT (0 ou 1) | 1 na versão atual do dador |
| `dim_resultado_triagem` | `sk_resultado_triagem` | INT, PK | Chave da dimensão. 0 = não triado |
| `dim_resultado_triagem` | `apto` | BOOLEAN | Verdadeiro se o dador foi considerado apto |
| `dim_resultado_triagem` | `motivo_inaptidao` | VARCHAR(60) | Motivo da inaptidão, ou "Não aplicável" |
| `dim_estado_dadiva` | `sk_estado_dadiva` | INT, PK | Chave da dimensão. 0 = sem colheita |
| `dim_estado_dadiva` | `completa` | BOOLEAN | Verdadeiro se a dádiva foi completa |
| `dim_estado_dadiva` | `classificacao` | VARCHAR(20) | Sem colheita, completa ou interrompida |
| `dim_conformidade` | `sk_conformidade` | INT, PK | Chave da dimensão. 0 = o saco nunca deu entrada |
| `dim_conformidade` | `conforme` | BOOLEAN | Verdadeiro se o saco chegou conforme |
| `dim_conformidade` | `motivo_nao_conformidade` | VARCHAR(120) | Motivo registado na receção, ou "Não aplicável" |
| `dim_resultado_atendimento` | `sk_resultado_atendimento` | INT, PK | Chave da dimensão |
| `dim_resultado_atendimento` | `resultado` | VARCHAR(10) | Código do resultado da visita |
| `dim_resultado_atendimento` | `deu_sangue` | BOOLEAN | Verdadeiro se a visita acabou com dádiva |
| `dim_resultado_atendimento` | `descricao` | VARCHAR(80) | Descrição do resultado |

## Mapeamento para as fontes

Os dados percorrem quatro camadas: sistema de origem, Bronze, Silver e Gold. Uma tabela do Bronze tem o nome `bronze.<sistema>_<tabela>` (por exemplo, `bronze.sgdd_dadores`, do sistema `sgdd`, tabela `dadores`). O Silver mantém o mesmo nome no schema `silver`, guarda só a última fotografia do Bronze e aplica limpezas simples: espaços aparados e uma chave de ligação sem acentos, em maiúsculas, para juntar fontes diferentes. O Gold lê sempre do Silver.

Os sistemas desta cadeia são o `sgdd` (dadores, atendimentos, triagens, dádivas, suspensões) e o `sil` (laboratório, receções de sacos).

| Tabela do DW | Vem de | Transformação |
| --- | --- | --- |
| `fact_dadiva` | Factos de detalhe `fact_check_in`, `fact_triagem`, `fact_colheita`, `fact_check_out`, e do Silver: `sgdd_triagens`, `sgdd_dadivas`, `sil_rececoes` | Junta os cinco marcos por `num_atendimento` (LEFT JOIN). Marco em falta aponta para a linha 0. Calcula as medidas do funil e os tempos entre marcos. Merge pela chave `num_atendimento` |
| `fact_check_in` | `sgdd_atendimentos`, `sgdd_sessoes_colheita` | Uma linha por chegada. Procura a versão do dador válida na data |
| `fact_triagem` | `sgdd_triagens`, `sgdd_atendimentos`, `sgdd_sessoes_colheita` | Liga ao médico (`dim_profissional`) e ao resultado (`dim_resultado_triagem`) |
| `fact_colheita` | `sgdd_dadivas`, `sgdd_atendimentos`, `sgdd_sessoes_colheita`, `sgdd_dadores` | Liga ao grupo sanguíneo do dador (versão atual) |
| `fact_check_out` | `sgdd_atendimentos`, `sgdd_sessoes_colheita`, `sgdd_triagens`, `sgdd_dadivas` | Calcula a duração da visita e o resultado do atendimento |
| `fact_suspensao` | `sgdd_suspensoes` | Liga ao motivo (`dim_motivo_suspensao`) e à versão do dador válida na data de início |
| `dim_dador` | `sgdd_dadores`, `sgdd_concelhos` | Reconstrói as versões SCD2 a partir das mudanças de concelho e de elegibilidade. A chave vem de uma sequência |
| `dim_ponto_recolha` | `sgdd_postos_colheita`, `sgdd_concelhos` | Junta o posto ao concelho, distrito e região. Tipo FIXO passa a "fixo" e os restantes a "móvel". Chave = `id_posto` |
| `dim_resultado_triagem` | `sgdd_triagens` | Combinações distintas de apto e motivo. Sem motivo passa a "Não aplicável" |
| `dim_conformidade` | `sil_rececoes` | Combinações distintas de conforme e observações. Sem observações passa a "Não aplicável" |
| `dim_estado_dadiva` | Valores fixos | Sem colheita, completa e interrompida |
| `dim_resultado_atendimento` | Valores fixos | Tabela fixa |
| `dim_grupo_sanguineo` | Valores fixos | Os 8 grupos, no formato que o Silver já usa nas quatro fontes |
| `dim_data` | Gerada | Calendário, sem fonte. Linhas especiais 0 e -1 |
| `dim_hora` | Gerada | 24 linhas. Períodos: madrugada (0 a 6), manhã (7 a 12), tarde (13 a 19) e noite |

**Regra de remoções.** Um facto apagado na origem é apagado do Gold, porque um facto é um acontecimento e, se a origem diz que não aconteceu, não fica no armazém. Uma dimensão nunca perde membros, porque há factos antigos a apontar para eles, e os membros especiais (chave 0 ou negativa) nunca saem.

## Perfil de dados

Medido sobre a base de dados depois da demonstração do dia 2026-12-01. O perfil completo, coluna a coluna (tipo, nulos, valores distintos, mínimo e máximo), fica em anexo no ficheiro `perfil-de-dados.md`, gerado por `scripts/extracao/perfil_dados.py`.

| Tabela | Linhas | Chave primária | O que contém |
| --- | --- | --- | --- |
| `fact_dadiva` | 66780 | `num_atendimento` (1 a 66780, única) | Uma linha por visita |
| `dim_data` | 1463 | `sk_data` | Calendário de 2024-01-01 a 2027-12-31 (1461 dias) mais as linhas especiais 0 e -1 |
| `dim_hora` | 24 | `sk_hora` | Uma linha por hora |
| `dim_dador` | 30418 | `sk_dador` | 30415 dadores, 2 versões adicionais (dadores A e B) e a linha 0 |
| `dim_ponto_recolha` | 25 | `sk_ponto_recolha` | 24 postos mais a linha 0 |
| `dim_grupo_sanguineo` | 8 | `sk_grupo_sanguineo` | Os 8 grupos |
| `dim_resultado_triagem` | 9 | `sk_resultado_triagem` | Apto, motivos de inaptidão e a linha 0 |
| `dim_estado_dadiva` | 3 | `sk_estado_dadiva` | Sem colheita, completa e interrompida |
| `dim_conformidade` | 3 | `sk_conformidade` | Linha 0, conforme e não conforme |
| `dim_resultado_atendimento` | 3 | `sk_resultado_atendimento` | Os três resultados possíveis da visita |

**Observações**

- As visitas vão de 2024-11-01 a 2026-12-01 (758 dias distintos) e as chegadas acontecem entre as 8h e as 17h.
- 8560 visitas (12,8%) não têm colheita. O mesmo número (8560) de vazios aparece em `num_dadiva` e nos tempos entre a triagem e a colheita, entre a colheita e a saída e entre a colheita e a receção, o que indica que são as mesmas visitas.
- Todas as visitas têm triagem e check-out: nenhuma aponta para a linha 0 da `dim_resultado_triagem` nem para a `dim_data` nos marcos de triagem e de saída. Estes casos estão previstos no modelo, mas não ocorrem nos dados atuais.
- Nenhum atendimento aponta para o dador desconhecido (`sk_dador` 0) nem para a linha 0 da `dim_ponto_recolha`. A linha 0 do ponto de recolha existe para as pools de plaquetas, que pertencem a outra cadeia.
- Durações: a espera até à triagem varia entre 6 e 24 minutos, a visita inteira entre 11 e 86,8 minutos, e o volume colhido entre 0 e 495 ml.
- Na `dim_dador`, 30416 linhas têm `data_fim` vazia (versão atual, incluindo a linha 0) e 2 estão fechadas. A coluna `% nulos` aparece como 0,0 nos atributos da linha 0 porque são apenas 1 em 30418.
- Na `dim_ponto_recolha`, `data_fim` é sempre vazia e `is_current` é sempre 1, o que confirma que a dimensão é SCD tipo 1.
- Os mínimos e máximos da `dim_data` incluem as linhas especiais (ano 9999, dia 0, mês 0).

## Pontos a confirmar

- `min_colheita_saida` é a duração da colheita mais 15 minutos, uma constante no código. Confirmado com quem escreveu o Gold: é um pressuposto assumido de propósito, um tempo fixo entre o fim da colheita e a saída do dador.
- `saco_conforme` vale 0 tanto quando o saco não está conforme como quando nunca chegou ao laboratório. É intencional e confirmado com quem escreveu o Gold: está assim definido no KPI de taxa de aproveitamento, por isso 0 significa não conforme ou não recebido.
- `min_visita_total` está definido como 0 quando não há check-out, mas nos dados atuais o mínimo é 11 minutos, por isso esse caso não ocorre.
