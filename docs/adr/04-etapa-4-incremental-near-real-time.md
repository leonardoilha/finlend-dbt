# ADR-04: Etapa 4 — Near real time (incremental)

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Entrega:** [`int_transactions`](../../models/intermediate/int_transactions.sql), [`int_transaction_status_history`](../../models/intermediate/int_transaction_status_history.sql), [`fct_transactions`](../../models/marts/fct_transactions.sql), [`scripts/provar_invariante.py`](../../scripts/provar_invariante.py), [`tests/reconciliation/`](../../tests/reconciliation/), [`scripts/reconciliar.py`](../../scripts/reconciliar.py), [`scripts/validar_bigquery.py`](../../scripts/validar_bigquery.py); resumo no [README](../../README.md#parte-4--near-real-time)
- **Origem no laboratório:** ADRs [0006](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0006-incremental-por-ingested-at.md), [0013](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0013-escopo-de-compatibilidade-com-bigquery.md), [0016](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0016-reconciliacao-diaria-do-incremental.md), [0018](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0018-orquestracao-dbt-cloud-e-slo.md) (parte do MERGE limitado)

## O que a etapa pede

Tornar incremental o fato principal (estratégia, chave única, janela), com uma forma reproduzível
de provar que lote 1 → incremental com lote 2 é idêntico ao full refresh dos dois lotes. No
README: como ficaria no BigQuery, o que acontece com uma linha que chega depois da janela e o
impacto na pergunta 4.

## Regra de decisão

> **O estado de uma transação é uma dobra dos seus eventos com agregações associativas e
> idempotentes.** Dobrar (estado salvo + eventos novos) dá o mesmo que dobrar tudo desde o
> começo, e reler um evento não muda nada. Então incremental = full refresh **por construção**,
> e a prova só confirma. O que escapa da janela é acusado por um teste e corrigido em até 24h.

## Como foi resolvida

O que o lote 2 traz e como cada caso entra:

| Caso | Quantidade | Tratamento |
|---|---|---|
| Transações novas | 328 | eventos novos pela marca d'água |
| Captura que vira estorno ou chargeback | 22 transações | estado salvo + evento novo |
| Linhas atrasadas (`created_at` de dias antes) | 63 linhas | entram porque o `_ingested_at` é novo |
| Repasses de transações que já existiam | 88 transações | marca d'água própria de repasses |
| Repasse que chegou antes da transação (lote 1) | 17 | busca na ponte inteira quando a transação chega |
| Nome de merchant alterado | 3 merchants | nome só em `dim_merchants` (table) |

## Mapa de decisões

```mermaid
flowchart TD
    E{"Estratégia"} -->|"append + dedup na leitura"| X1["dedup em toda consulta"]
    E -->|"insert_overwrite<br/>por partição"| X2["status antigo reescreve<br/>partição inteira"]
    E -->|"microbatch por event_time"| X3["volta o problema<br/>das linhas atrasadas"]
    E -->|"merge por transaction_id,<br/>dobra idempotente"| OK1["D4.1"]
    W{"Janela de<br/>reprocessamento"} -->|"N dias de created_at"| X4["3 dias perdem 43 transações;<br/>7 dias perdem 12"]
    W -->|"_ingested_at - 3h"| OK2["D4.2"]
    OK1 --> P{"Como provar?"}
    P -->|"teste dbt único"| X5["vê só um banco"]
    P -->|"script com dois bancos<br/>e EXCEPT ALL"| OK3["D4.3"]
    OK2 --> R{"E a linha que chega<br/>antes da margem?"}
    R -->|"full refresh semanal às cegas"| X6["caro e até 7 dias errado"]
    R -->|"reconciliação diária +<br/>full refresh só se divergir"| OK4["D4.4"]
    OK1 --> L{"Limite do MERGE<br/>na execução de 15 min"}
    L -->|"30 dias"| X7["403 repasses de crédito<br/>esperam o diário"]
    L -->|"35 dias"| OK5["D4.5: 0 repasses adiados"]
    B{"DuckDB e BigQuery"} -->|"só DuckDB + README"| X8["semana de domingo mudaria<br/>a pergunta 3 sem erro"]
    B -->|"mesmo código, macros<br/>com dispatch, validado na CI"| OK6["D4.6"]
    class OK1,OK2,OK3,OK4,OK5,OK6 escolhida
    class X1,X2,X3,X4,X5,X6,X7,X8 descartada
    classDef escolhida fill:#d4edda,stroke:#2e7d32,color:#1b5e20
    classDef descartada fill:#fde2e1,stroke:#c62828,color:#b71c1c
```

Verde: escolha (com a decisão deste ADR). Vermelho: alternativa descartada, com o número que a descartou.

## Decisões

### D4.1 — Estratégia: merge por `transaction_id` com dobra idempotente

**Escolha.** `int_transactions` é incremental com `unique_key = transaction_id`: `delete+insert`
no DuckDB, `merge` no BigQuery, `on_schema_change = fail`. Campos imutáveis com `min()`, status
com `arg_max(status, (updated_at, precedência))`, momentos com `min(updated_at)` filtrado e
`max(_ingested_at)` como marca d'água. `fct_transactions` também é incremental e só traduz as
linhas da int que mudaram.

| Descartada | Por quê |
|---|---|
| `append` + dedup na leitura | Joga o dedup para cada consulta e para o agente |
| `insert_overwrite` por partição de `created_date` | Um estorno de uma venda de 3 meses atrás reescreveria a partição inteira |
| Microbatch (`event_time`) | Recorta pelo tempo do evento e volta ao problema das linhas atrasadas |
| Snapshot do dbt | Feito para dimensão lenta; 96 execuções por dia com histórico completo |

Origem: lab 0006.

### D4.2 — Janela em `_ingested_at` com margem de 3 horas

**Escolha.** Cada execução lê os eventos com `_ingested_at > max(_last_ingested_at) − 3h` (var
`incremental_lookback_hours`). A margem cobre commits do ingestor fora de ordem; como a dobra é
idempotente, ela só custa leitura.

| Descartada | Por quê |
|---|---|
| N dias de `created_at` | Medido no lote 2 (`_ingested_at − created_at`): 1 dia perderia **53** transações, 3 dias **43**, 7 dias **12**. Atraso de negócio não tem limite. Foi a primeira proposta da IA |

A primeira versão do ADR no laboratório trazia 29 e 10 para 3 e 7 dias; a recontagem (lab 0016)
deu 43 e 12. A conclusão não mudou. Atraso do ingestor nos lotes: mediana 16 min, p95 29 min; 3h
é cerca de 6x o p95. Origem: lab 0006 e 0016.

### D4.3 — Prova da invariante por script com bancos independentes

**Escolha.** `provar_invariante.py` monta (A) lote 1 → build → lote 2 → build incremental → build
sem dados novos; (B) lote 1 + lote 2 → `build --full-refresh`; (C) o cenário de produção, com a
execução de 15 min limitada (D4.5) seguida da diária. Compara intermediate e marts linha a linha
com `EXCEPT ALL` nos dois sentidos e sai com código 1 se houver diferença. Roda na CI.

| Descartada | Por quê |
|---|---|
| Um teste dbt | O teste vê um banco só; a invariante compara dois caminhos |

Resultado: 9 tabelas, A e C contra B, 0 linhas de diferença (`fct_transactions` 8.058 linhas,
`fct_transaction_status_history` 16.332). 426 transações tocadas pelo lote 2. Origem: lab 0006.

### D4.4 — Linha que chega antes da margem: reconciliação diária

**Contexto.** Só perde dado uma linha com `_ingested_at` **anterior** à marca d'água − 3h (backfill
que grava o horário original, por exemplo).

**Escolha.** Testes em `tests/reconciliation/` (severidade `warn`) recalculam o estado direto do
staging, sem marca d'água e com implementação independente (`row_number` em vez de `arg_max`),
e comparam com o que os incrementais salvaram. Se acusarem, `scripts/reconciliar.py` faz
full refresh **só da cadeia afetada** e confere que zerou. Cadência diária.

| Descartada | Por quê |
|---|---|
| Full refresh semanal às cegas (primeira versão, lab 0008) | Paga o rebuild sem erro e deixa o número errado até 7 dias |
| Full refresh diário às cegas | ~156 GB por dia só na cadeia de estado (estimativa) e trava a execução de 15 min durante o rebuild |
| Lookback de 24h | Lê 8x mais a cada 15 min e ainda não cobre backfill de dias atrás |
| Teste com severidade `error` na execução de 15 min | Pararia o pipeline; o certo é corrigir e alertar só se a correção falhar |

Custo estimado da reconciliação, sem medição: os 4 testes leem a fonte, a prata e o ouro inteiros, ~313 GB por dia, ~US$ 53/mês com 180 dias de histórico. O full refresh da cadeia, quando acusa, custa ~156 GB (~US$ 0,90) por vez ([`IMPACTO_E_ROI.md`](../../IMPACTO_E_ROI.md)). A primeira estimativa (~66 GB, ~US$ 12/mês) contava menos tabelas. Prova:
`demonstrar_reconciliacao.py` injeta um estorno 5h antes da marca d'água, os testes acusam 1
divergência cada, a correção leva a T000001 de `captured` a `refunded` e a reconciliação volta a 0.
Origem: lab 0016, proposta do Leonardo (teste + full refresh condicional).

### D4.5 — MERGE do fato limitado a 35 dias na execução de 15 min

**Escolha.** Com `--vars '{limit_merge_days: 35}'`, `fct_transactions` usa `incremental_predicates`
em `created_date_brt >= hoje − 35` (poda de partição no BigQuery). A execução diária, sem limite e
com lookback de 27h, aplica o resto em no máximo 24h. A origem também é filtrada; sem isso o MERGE
inseriria de novo as vendas antigas (erro pego ao escrever o cenário C da prova).

| Limite | Repasses adiados para o diário | Eventos adiados |
|---|---|---|
| 30 dias | **403** (~6% dos repasses, todos crédito) | 47 |
| **35 dias** | **0** | 36 |

O crédito repassa em D+30 e o vínculo chega com 30 ou 31 dias. Os dias 32 a 35 são margem para dia
útil (suposição). Custo: 5 partições a mais por MERGE. Descartados: 30 dias (tabela acima); sem limite
(MERGE em partições antigas 96 vezes por dia); limitar a int (não é particionada). Origem: lab
0018, depois de o Leonardo perguntar "por que não 30?". Revisto no
[ADR-06 D6.4](06-etapa-6-extra-custo-e-orquestracao.md): a int passou a ser particionada e a mesma
janela vale para a prata, o histórico e os repasses.

### D4.6 — Mesmo código para DuckDB e BigQuery

**Escolha.** Cada diferença de dialeto é uma macro com `adapter.dispatch` (12 tipos de trecho, em
`macros/cross_db.sql`, `timezone.sql` e `status.sql`). `validar_bigquery.py` compila o projeto
para o adaptador bigquery sem conexão e valida o SQL com o sqlglot; roda na CI.

Duas diferenças mudariam número **sem erro** numa tradução literal: `date_trunc(d, week)` começa no
domingo no BigQuery (a última semana viraria 08 a 14/11 e a pergunta 3 mudaria) e `md5()` devolve
bytes no BigQuery.

| Descartada | Por quê |
|---|---|
| Só DuckDB, BigQuery só no README (recomendação inicial da IA) | Atende o enunciado ao pé da letra, mas a produção é BigQuery; o Leonardo preferiu o código pronto |
| `if target.type` dentro dos modelos | Espalha dialeto; o dispatch concentra em macros |
| Dois projetos | Divergência garantida |

Configs de partição e cluster do BigQuery ficam nos modelos, condicionados ao adaptador. Origem:
lab 0013, escolha do Leonardo.

## Critério de sucesso (verificado em 2026-12-07)

`provar_invariante.py` com `INVARIANTE OK` (A e C contra B, 0 diferença, segunda execução sem dados
novos idêntica); `demonstrar_reconciliacao.py` OK; `validar_bigquery.py` com 0 problemas.

## Suposições

- 3 horas cobrem os commits fora de ordem do ingestor, e `_ingested_at` não é reescrito em
  reprocessamentos.
- Eventos nunca são apagados do raw.
- Os custos são estimativas sobre um cenário ilustrativo (1 milhão de transações por dia, 6 meses
  de histórico); o lote é pequeno demais para medir. A validação BigQuery é de sintaxe, não de
  execução.
