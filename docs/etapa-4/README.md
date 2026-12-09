# Etapa 4: Near real time (incremental)

- **Entrega:** [`int_transactions`](../../models/intermediate/int_transactions.sql), [`int_transaction_status_history`](../../models/intermediate/int_transaction_status_history.sql), [`fct_transactions`](../../models/marts/fct_transactions.sql), [`scripts/provar_invariante.py`](../../scripts/provar_invariante.py), [`tests/reconciliation/`](../../tests/reconciliation/), [`scripts/reconciliar.py`](../../scripts/reconciliar.py), [`scripts/validar_bigquery.py`](../../scripts/validar_bigquery.py); resumo no [README](../../README.md#parte-4--near-real-time)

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

## Decisões

| ADR | Decisão |
|---|---|
| [ADR024](ADR024-merge-com-dobra-idempotente.md) | Incremental por merge em `transaction_id`, com dobra idempotente dos eventos |
| [ADR025](ADR025-janela-ingested-at-3h.md) | Janela incremental em `_ingested_at` com margem de 3 horas |
| [ADR026](ADR026-prova-da-invariante-por-script.md) | Provar a invariante por script, com bancos independentes |
| [ADR027](ADR027-reconciliacao-diaria.md) | Reconciliação diária, com full refresh só da cadeia que divergir |
| [ADR028](ADR028-merge-limitado-a-35-dias.md) | MERGE limitado a 35 dias na execução de 15 min |
| [ADR029](ADR029-mesmo-codigo-duckdb-bigquery.md) | Mesmo código para DuckDB e BigQuery |

## Mapa de decisões

```mermaid
flowchart TD
    E{"Estratégia"} -->|"append + dedup na leitura"| X1["dedup em toda consulta"]
    E -->|"insert_overwrite<br/>por partição"| X2["status antigo reescreve<br/>partição inteira"]
    E -->|"microbatch por event_time"| X3["volta o problema<br/>das linhas atrasadas"]
    E -->|"merge por transaction_id,<br/>dobra idempotente"| OK1["ADR024"]
    W{"Janela de<br/>reprocessamento"} -->|"N dias de created_at"| X4["3 dias perdem 43 transações;<br/>7 dias perdem 12"]
    W -->|"_ingested_at - 3h"| OK2["ADR025"]
    OK1 --> P{"Como provar?"}
    P -->|"teste dbt único"| X5["vê só um banco"]
    P -->|"script com dois bancos<br/>e EXCEPT ALL"| OK3["ADR026"]
    OK2 --> R{"E a linha que chega<br/>antes da margem?"}
    R -->|"full refresh semanal às cegas"| X6["caro e até 7 dias errado"]
    R -->|"reconciliação diária +<br/>full refresh só se divergir"| OK4["ADR027"]
    OK1 --> L{"Limite do MERGE<br/>na execução de 15 min"}
    L -->|"30 dias"| X7["403 repasses de crédito<br/>esperam o diário"]
    L -->|"35 dias"| OK5["ADR028: 0 repasses adiados"]
    B{"DuckDB e BigQuery"} -->|"só DuckDB + README"| X8["semana de domingo mudaria<br/>a pergunta 3 sem erro"]
    B -->|"mesmo código, macros<br/>com dispatch, validado na CI"| OK6["ADR029"]
    class OK1,OK2,OK3,OK4,OK5,OK6 escolhida
    class X1,X2,X3,X4,X5,X6,X7,X8 descartada
    classDef escolhida fill:#d4edda,stroke:#2e7d32,color:#1b5e20
    classDef descartada fill:#fde2e1,stroke:#c62828,color:#b71c1c
```

Verde: escolha (com o ADR). Vermelho: alternativa descartada, com o número que a descartou.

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
