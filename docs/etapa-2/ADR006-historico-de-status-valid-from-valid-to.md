# ADR006: Histórico de status com intervalos `valid_from` / `valid_to`

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [2. Refatoração seletiva](README.md)
- **Implementação:** [`int_transaction_status_history`](../../models/intermediate/int_transaction_status_history.sql), [`fct_transaction_status_history`](../../models/marts/fct_transaction_status_history.sql)
- **Testes:** [`assert_status_history_valid_interval`](../../tests/assert_status_history_valid_interval.sql), [`assert_status_history_current_matches_fact`](../../tests/assert_status_history_current_matches_fact.sql)
- **Origem no laboratório:** [0012](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0012-historico-de-status-com-valid-from-valid-to.md), pedido do Leonardo na discussão do grão

## Contexto

O fato de transações guarda só o estado atual ([ADR005](ADR005-grao-e-status-atual.md)).
Perguntas como "qual era o status em 01/10" ou "quanto tempo ficou autorizada" exigiriam
reprocessar o raw.

## Decisão

`fct_transaction_status_history`: uma linha por (transação, status, início), intervalo meio
aberto `[valid_from, valid_to)`, `valid_to` nulo e `is_current` na linha atual. No
incremental, a transação com evento novo tem todas as suas linhas recalculadas.

## Motivo

Os intervalos vêm do tempo do evento, não do tempo em que o dbt viu a mudança, e recalcular a
transação inteira aguenta eventos fora de ordem. Conferido: status em 01/10/2026 00:00
(Brasília) = 4.596 captured, 380 failed, 244 refunded, 169 authorized e 54 chargeback, igual à
conta direto no raw. Mediana de 2h46 em `authorized`.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Snapshot do dbt | Grava quando o dbt viu, não quando aconteceu; com 15 min, duas mudanças na janela viram uma |
| Fechar só a última linha aberta | Funciona para os 22 casos do lote 2, mas falha com os **153** eventos fora de ordem do lote 1 |
| `valid_to = 9999-12-31` | Esconde que a linha está aberta |
| Intervalo fechado | O instante da troca cairia em duas linhas |

## Impactos

**Positivos.**
- Responde perguntas "na data X" e de duração sem reprocessar o raw.
- O teste confere que a linha atual do histórico bate com o status do fato.

**Negativos e riscos.**
- Mais uma cadeia incremental para manter e reconciliar (16.332 linhas no fato do histórico
  depois do lote 2, cerca de duas por transação).
- Recalcular todas as linhas de uma transação com evento novo lê mais do que fechar só a linha
  aberta.
- A camada semântica não usa o histórico para a pergunta 4; ele é para análise.
