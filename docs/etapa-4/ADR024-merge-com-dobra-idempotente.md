# ADR024: Incremental por merge em `transaction_id`, com dobra idempotente dos eventos

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [4. Near real time](README.md)
- **Implementação:** [`int_transactions`](../../models/intermediate/int_transactions.sql), [`fct_transactions`](../../models/marts/fct_transactions.sql)
- **Origem no laboratório:** [0006](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0006-incremental-por-ingested-at.md)

## Contexto

O fato principal precisa ser incremental (carga a cada 15 min) e o resultado tem de ser igual
ao full refresh. O lote 2 traz 328 transações novas, 22 capturas que viram estorno ou
chargeback, 63 linhas atrasadas (`created_at` de dias antes), repasses de 88 transações que já
existiam, e o lote 1 tem 17 repasses que chegam antes da transação.

## Decisão

`int_transactions` é incremental com `unique_key = transaction_id`: `delete+insert` no DuckDB,
`merge` no BigQuery, `on_schema_change = fail`. Campos imutáveis com `min()`, status com
`arg_max(status, (updated_at, precedência))`, momentos com `min(updated_at)` filtrado e
`max(_ingested_at)` como marca d'água. `fct_transactions` também é incremental e só traduz as
linhas da int que mudaram. Repasses têm marca d'água própria; o repasse que chegou antes da
transação é buscado na ponte quando a transação chega.

## Motivo

O estado de uma transação é uma dobra dos seus eventos com agregações associativas e
idempotentes: dobrar (estado salvo + eventos novos) dá o mesmo que dobrar tudo desde o começo,
e reler um evento não muda nada. Então incremental = full refresh **por construção**; a prova
([ADR026](ADR026-prova-da-invariante-por-script.md)) só confirma.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| `append` + dedup na leitura | Joga o dedup para cada consulta e para o agente |
| `insert_overwrite` por partição de `created_date` | Um estorno de uma venda de 3 meses atrás reescreveria a partição inteira |
| Microbatch (`event_time`) | Recorta pelo tempo do evento e volta ao problema das linhas atrasadas |
| Snapshot do dbt | Feito para dimensão lenta; 96 execuções por dia com histórico completo |

## Impactos

**Positivos.**
- Os 6 casos do lote 2 entram sem tratamento especial; reexecutar uma carga não muda nada.
- `on_schema_change = fail` impede que uma mudança de coluna passe em silêncio.

**Negativos e riscos.**
- Toda coluna nova do fato precisa ser uma agregação associativa e idempotente; uma regra que
  dependa de ordem (por exemplo, "o segundo evento") quebra a garantia.
- O MERGE toca partições antigas quando chega evento de venda antiga; o custo disso é limitado
  pelo [ADR028](ADR028-merge-limitado-a-35-dias.md).
