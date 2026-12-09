# ADR005: Uma linha por transação, com status atual pelo evento mais recente

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [2. Refatoração seletiva](README.md)
- **Implementação:** [`int_transactions`](../../models/intermediate/int_transactions.sql), [`fct_transactions`](../../models/marts/fct_transactions.sql), macro `status_rank` ([`macros/status.sql`](../../macros/status.sql))
- **Teste:** [`assert_current_status_follows_event_time`](../../tests/assert_current_status_follows_event_time.sql)
- **Origem no laboratório:** [0003](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0003-grao-e-status-atual-por-updated-at.md)

## Contexto

`raw.transactions` é um log de eventos de status: cada mudança chega como linha nova, há
reentregas exatas e a ordem de chegada (`_ingested_at`) não é a ordem dos eventos. O legado
escolhe a linha com `row_number` por `_ingested_at desc`, sem desempate. É o problema 1 do
diagnóstico (R$ 81,7 mil de oscilação no TPV líquido entre execuções).

## Decisão

`fct_transactions` tem uma linha por transação (sem as de teste). Status atual =
`arg_max(status, (updated_at, precedência))`, com precedência
`authorized < captured/failed < refunded < chargeback` (macro `status_rank`). O momento de cada
status vira coluna. A deduplicação acontece na dobra dos eventos, não no staging.

## Motivo

`updated_at` é o relógio do evento; `_ingested_at` é o relógio da ingestão. Pela última linha
que chegou, **212** transações ficariam com o status errado (126 capturadas e 86 falhas
apareceriam como `authorized`). A precedência resolve empate de forma determinística. Fazer o
dedup na dobra deixa o mesmo código servir ao incremental
([ADR024](../etapa-4/ADR024-merge-com-dobra-idempotente.md)).

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Última linha que chegou (`row_number` por `_ingested_at desc`) | Erra 212 transações. Foi a primeira proposta da IA |
| Dedup no staging | O incremental teria de reler o histórico inteiro ou deduplicar duas vezes |
| Tabela de eventos como fato principal | Correta, mas toda pergunta viraria um dedup no agente |

## Impactos

**Positivos.**
- TPV líquido determinístico (R$ 571.443,93 no lote 1) e chargebacks visíveis (85, contra 0
  no legado).
- O agente responde "qual o status" sem deduplicar nada.
- O teste recalcula o status por outro caminho (`row_number` sobre a fonte) e compara
  transação a transação.

**Negativos e riscos.**
- Depende de `updated_at` ser o relógio do evento (vem do adquirente). Se dois status
  diferentes chegarem com o mesmo `updated_at`, decide a precedência, que é uma regra nossa;
  nos lotes isso não acontece.
- Perguntas sobre o passado ("qual era o status na data X") não saem deste fato; por isso o
  histórico ([ADR006](ADR006-historico-de-status-valid-from-valid-to.md)).
