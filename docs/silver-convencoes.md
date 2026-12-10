# Silver: convenções

## 1. Princípios
A Silver conforma formatos, valida a qualidade e guarda o histórico completo de cada
tabela, separada por sistema de origem. Não integra sistemas: isso é trabalho da Gold.

## 2. Nomes
- Tabelas da Silver: `silver.<sistema>_<tabela>`, igual à Bronze (ex.: `silver.sgph_linhas_pedido`).
- Tabelas auxiliares: `silver._controlo` e `silver._rejeitados`.

## 3. Colunas técnicas (acrescentadas a todas as tabelas)
| Coluna | Tipo | Significado |
|---|---|---|
| sk_versao | BIGINT identity | Identifica cada versão de uma linha |
| _hash | CHAR(32) | Resumo do conteúdo, para detetar alterações |
| _valido_de | TIMESTAMP | `_extraido_em` da fotografia em que esta versão foi detetada |
| _valido_ate | TIMESTAMP | Fotografia em que deixou de ser a atual; NULL = versão atual |
| _operacao | CHAR(1) | I = primeira vez que a chave aparece; U = alteração |
| _removido | BOOLEAN | TRUE se a linha deixou de existir na fonte |

## 4. Regras de versão
- Chave nova na fotografia: nova versão, `_operacao = 'I'`.
- Chave existente com `_hash` diferente: fecha a versão atual (`_valido_ate` = fotografia) e cria outra com `_operacao = 'U'`.
- Chave atual que não vem na fotografia: fecha a versão e marca `_removido = TRUE`.
- Chave removida que reaparece: nova versão, `_operacao = 'U'`.
- Chave igual: não se faz nada.
- `_valido_de` é o momento em que a mudança foi detetada, não quando aconteceu na fonte. A hora real fica no `updated_at` da fonte, que é um atributo como os outros.

## 5. Hash
md5 das colunas de negócio, depois da limpeza, sem `created_at` e `updated_at`. Cada valor entra como
`COALESCE(col::text, '<NULL>')`, separados por `|`. O `concat_ws` sozinho ignora os NULL e daria o
mesmo hash a ('a', NULL, 'b') e ('a', 'b', NULL).

## 6. Fotografias
- Cada fotografia da Bronze é identificada pelo `_extraido_em` (em UTC).
- Processam-se por ordem cronológica, uma de cada vez, numa transação por tabela.
- `silver._controlo(tabela, extraido_em)` regista as já processadas.
- Repetir uma fotografia já processada não altera nada.

## 7. Chaves de negócio
| Tabela | Chave |
|---|---|
| sgdd_concelhos | cod_concelho |
| sgdd_postos_colheita | id_posto |
| sgdd_dadores | id_dador |
| sgdd_sessoes_colheita | id_sessao |
| sgdd_atendimentos | id_atendimento |
| sgdd_triagens | id_triagem |
| sgdd_suspensoes | id_suspensao |
| sgdd_dadivas | id_dadiva |
| sil_componentes | cod_componente |
| sil_rececoes | id_rececao |
| sil_analises | id_analise |
| sil_unidades | cod_unidade |
| sil_pool_plaquetas | cod_unidade, num_dadiva |
| sgi_centros | id_centro |
| sgi_unidades | cod_unidade |
| sgi_movimentos | id_movimento |
| sgi_expedicoes | id_expedicao |
| sgi_expedicao_unidades | id_expedicao, cod_unidade |
| sgph_localidades | id_localidade |
| sgph_hospitais | cod_hospital |
| sgph_pedidos | num_pedido |
| sgph_linhas_pedido | id_linha |

Nota: em `sil_unidades` a chave primária da fonte é `id_unidade`, mas usamos `cod_unidade`, que é o código que liga o laboratório ao inventário.

## 8. Decisões
- Dados pessoais dos dadores (nome, NIF, telefone, email, morada): ficam na Silver, porque o CDC do dador C precisa do telefone, e nunca passam para a Gold.
- Formatos: conformados na Silver (grupo sanguíneo `A+`, booleanos, nulos). Os códigos de cada sistema mantêm-se (CE/PFC/CP e GV/PLAS/PLQ); a correspondência entre sistemas faz-se na Gold.
- Linhas que falham regras de qualidade vão para `silver._rejeitados` com o motivo, em vez de desaparecerem.