# ADR-06: Etapa 6 — Extra: custo do BigQuery (e a orquestração de que a Parte 4 depende)

- **Status:** Custo: aceita e implementada. Orquestração: desenho aceito, jobs não criados.
- **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Entrega:** [README](../../README.md#parte-6-extra--custo-do-bigquery) (Parte 6), [`orchestration/`](../../orchestration/README.md), [`scripts/medir_slo.py`](../../scripts/medir_slo.py)
- **Origem no laboratório:** Parte 6 do README do laboratório; ADRs [0008](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0008-orquestracao-e-slo-de-15-minutos.md) (substituído) e [0018](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0018-orquestracao-dbt-cloud-e-slo.md)

## O que a etapa pede

Escolher um extra: custo (por que a conta triplicou, olhando só o código legado) ou orquestração
(Prefect, Airflow ou dbt Cloud, conciliando a carga de 15 min com o rebuild diário).

## Regra de decisão

> **Fazer o extra que sai direto da leitura do legado e que as Partes 2 e 4 já resolvem: custo.**
> A orquestração entra só no que a Parte 4 depende (o limite de 35 dias do MERGE e a reconciliação
> diária precisam de um job diário), registrada aqui como decisão, sem virar uma segunda entrega.

## Decisões

### D6.1 — Extra escolhido: custo

| Escolha | Descartada | Por quê |
|---|---|---|
| Custo | Os dois extras completos (estado do laboratório até a revisão) | O enunciado pede um |

### D6.2 — Causas prováveis do custo, em ordem de impacto

1. **Rebuild completo do `revenue_report` a cada execução.** Custo proporcional ao histórico
   inteiro, que cresce todo mês; se passou a rodar mais vezes para a "receita do dia", multiplica.
   É a explicação mais provável para triplicar.
2. **Join `IN UNNEST` sem igualdade.** Sem hash join, cada transação contra cada repasse: 16 mil ×
   2,9 mil = 47 milhões de comparações já no lote 1.
3. **`stg_transactions` como view com `SELECT *`.** Relê o raw inteiro, incluindo o JSON `metadata`.
4. **Partição em data UTC e sem clustering.** Consulta por merchant lê todas as partições do período.
5. **Analistas consultando o raw** para conferir números que "nunca batem".

**Implementado:** incremental com marca d'água e MERGE só nas transações afetadas
([ADR-04](04-etapa-4-incremental-near-real-time.md)); ponte com join por igualdade e taxas lidas
de `fct_settlements`; staging com colunas explícitas (o JSON vira 3 colunas tipadas); fato
particionado por `created_date_brt` e clusterizado pelos filtros da Parte 3; camada semântica no
lugar de SQL livre. **Falta:** `require_partition_filter` no raw, cotas por usuário e labels de
custo por modelo.

Estimativa (1 milhão de transações por dia, 6 meses): a leitura do raw numa execução de 15 min
cai de ~90 GB (histórico inteiro) para ≤ 1 GB (partição de hoje e de ontem pela margem).

### D6.3 — Orquestração: dbt Cloud, três jobs e SLO em duas partes

**Escolha.** dbt Cloud, com os jobs como código (`orchestration/dbt_cloud/jobs.yml`, formato
dbt-jobs-as-code): job de 15 min (freshness como portão + `dbt build` com `limit_merge_days: 35`,
sem testes `full_scan`), job diário às 3h (sem limite, lookback de 27h, reconciliação com
severidade `error`) e job de correção disparado quando o diário falha (full refresh da cadeia).

SLO: execução de 15 min e defasagem raw → fato ≤ 15 min em 95% (dono: analytics engineering);
ponta a ponta ≤ 45 min em 95% (hoje 40,5 min, compartilhado com o ingestor).

| Cadência | Execuções/dia | p95 evento → agente | Custo estimado |
|---|---|---|---|
| **15 min** | 96 | 40,5 min | ~US$ 6/mês |
| 10 min | 144 | 36,6 min | ~US$ 9/mês |
| 5 min | 288 | 33,1 min | ~US$ 17/mês |

| Descartada | Por quê |
|---|---|
| Três cadências com full refresh semanal (lab 0008) | Escrito antes da reconciliação diária e da intermediate; deixava o relógio fora do job de 15 min |
| Airflow (Cosmos) | Mais infraestrutura; seria a escolha se o ingestor já fosse orquestrado lá |
| Cadência de 10 ou 5 min | −3,9 min de p95 por +50% de execuções; o atraso dominante é o do ingestor (p95 29 min) |
| SLO único de 30 min ponta a ponta | Nasceria violado e sem dono |
| Streaming | Latência de segundos que ninguém pediu |

dbt Cloud foi escolha do Leonardo, que domina dbt e consegue sustentar a operação. Origem: lab
0008 → 0018.

## Critério de sucesso

Custo: as soluções implementadas estão no código e a prova da invariante cobre o cenário com
limite. Orquestração, em produção, depois de 7 dias: p95 da duração ≤ 15 min, p95 da defasagem do
dbt ≤ 15 min, p95 ponta a ponta ≤ 45 min (`medir_slo.py`).

## Suposições

- Custos e duração por execução são estimativas sobre o cenário ilustrativo; medir no primeiro mês.
- A FinLend usa ou pode usar dbt Cloud com encadeamento de jobs por status.
