# ADR038: Job de 15 min lê só a janela de 35 dias (marca d'água constante e prata particionada)

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [6. Extra](README.md)
- **Implementação:** macros `incremental_watermark` e `merge_window_start` ([`macros/incremental.sql`](../../macros/incremental.sql)); [`stg_settlements__deliveries`](../../models/staging/raw/stg_settlements__deliveries.sql), [`int_settlements`](../../models/intermediate/int_settlements.sql), [`fct_settlements`](../../models/marts/fct_settlements.sql); tag `daily` em [`merchant_summary`](../../models/marts/merchant_summary.sql)
- **Origem:** decidida neste repositório, depois da consolidação; sem ADR no laboratório

## Contexto

A estimativa modelo a modelo ([ADR034](ADR034-estimativa-de-custo-por-modelo.md)) mostrou
~655 GB por execução de 15 min, ~US$ 10.870/mês, cerca de 10 vezes o legado. Duas das causas
estão na leitura: (1) marca d'água por subconsulta
(`_ingested_at > (select max(...) from this)`) não poda partição no BigQuery, então cada
execução lia o raw e a prata inteiros; (2) prata sem partição, e MERGE da prata e do histórico
sem predicado, lendo o destino inteiro. A terceira causa, os testes, está no
[ADR039](ADR039-testes-so-no-job-diario.md).

## Decisão

| Mudança | Onde | Efeito por execução (estimativa) |
|---|---|---|
| Marca d'água lida antes da consulta (`run_query`) e passada como literal `timestamp '...'` | macro `incremental_watermark`, 6 modelos incrementais | Eventos novos: raw de 52 GB → ~1 GB (hoje + ontem) |
| Prata particionada (`int_transactions` pela data da venda, histórico por `valid_from_utc`, `int_settlements` por `settlement_date`) com a janela de 35 dias na leitura do estado e no MERGE | macro `merge_window_start` | Estado + MERGE: tabela inteira → 35 dias |
| Deduplicação dos repasses no estado incremental (`int_settlements`), lendo só as entregas novas de `stg_settlements__deliveries` | `stg_settlements` continua como recálculo completo para testes e reconciliação | raw.settlements inteira (2 leituras) → entregas de hoje e ontem |
| `fct_settlements` incremental; `merchant_summary` só no diário (tag `daily`) | marts | Rebuilds de 16 GB → ~3 GB |

## Motivo

Com o ADR039, 655 → ~67 GB por execução; ~US$ 1.300/mês com o diário. O job de 15 min passa a
ler só a janela de 35 dias e fica em ~US$ 1.100/mês com qualquer histórico; só o diário cresce
(~US$ 200/mês com 180 dias, ~US$ 800 com 2 anos). O legado cresce ~US$ 190/mês a cada mês de
histórico; o refatorado, ~US$ 33. Equilíbrio em ~7 meses de histórico; com 2 anos, ~US$ 1.900
contra ~US$ 4.590.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Manter o código e só documentar os ajustes (estado até esta decisão) | O próprio README admitiria custo ~10 vezes o do legado em produção |
| Particionar a prata por `_ingested_at` | A leitura do estado é por transação; a linha mudaria de partição a cada evento e a janela de 35 dias não se aplicaria |
| Marca d'água em tabela de controle | Mais um objeto para manter; `max()` na janela da própria tabela custa ~2 GB por execução |

## Impactos

**Positivos.**
- Custo do job frequente constante com o histórico.
- Validado: `provar_invariante.py` (cenário C com `dbt run`, janela de 10 dias e
  `tag:daily` fora) dá 9 tabelas iguais ao full refresh, com 89 transações adiadas e aplicadas
  pela diária; `validar_bigquery.py` compila os três modos com a marca d'água simulada.

**Negativos e riscos.**
- Mudança em venda com mais de 35 dias espera o diário, agora também na prata (já era assim no
  fato, [ADR028](../etapa-4/ADR028-merge-limitado-a-35-dias.md)).
- `merchant_summary` com até 24h de atraso; não é usado pela camada semântica.
- Suposições: raw.transactions e raw.settlements particionadas por dia de `_ingested_at` (sem
  isso a marca d'água constante não poda o raw; pedir ao time do ingestor); repasse nunca com
  `settlement_date` anterior ao dia da venda (0 casos nos lotes); `created_at` igual em todos
  os eventos da transação (0 divergências nos lotes).
- Mais código de controle (macros com `run_query`), mais difícil de ler que um `is_incremental()`
  simples.
