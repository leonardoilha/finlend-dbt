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

## Mapa de decisões

```mermaid
flowchart TD
    X{"Qual extra?"} -->|"os dois completos"| X1["o enunciado pede um"]
    X -->|"custo"| OK1["D6.1"]
    OK1 --> C{"Por que a conta<br/>triplicou?"}
    C -->|"rebuild completo, IN UNNEST,<br/>SELECT * no raw"| OK2["D6.2: legado ~US$ 1.130/mês,<br/>dobra com o histórico"]
    OK2 --> A{"O incremental<br/>já resolve?"}
    A -->|"marca d'água por subconsulta,<br/>testes a cada 15 min"| X2["655 GB por execução,<br/>~US$ 10.870/mês"]
    A -->|"marca d'água constante, prata<br/>particionada, testes no diário"| OK3["D6.4: 67 GB, ~US$ 1.300/mês;<br/>2 anos: ~1.900 contra ~4.590"]
    O{"Orquestração<br/>(o que a Parte 4 exige)"} -->|"Airflow"| X3["mais infraestrutura"]
    O -->|"cadência de 5 ou 10 min"| X4["+50% de execuções<br/>por -3,9 min de p95"]
    O -->|"dbt Cloud: 15 min,<br/>diário e correção"| OK4["D6.3"]
    class OK1,OK2,OK3,OK4 escolhida
    class X1,X2,X3,X4 descartada
    classDef escolhida fill:#d4edda,stroke:#2e7d32,color:#1b5e20
    classDef descartada fill:#fde2e1,stroke:#c62828,color:#b71c1c
```

Verde: escolha (com a decisão deste ADR). Vermelho: alternativa descartada, com o número que a descartou.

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

Estimativa sem medição, com 1 milhão de transações por dia e 180 dias
([`IMPACTO_E_ROI.md`](../../IMPACTO_E_ROI.md), `scripts/estimar_custo_bigquery.py`):

| | GB por execução de 15 min | US$/mês (com o job diário) |
|---|---|---|
| Legado | 69 | ~1.130, dobrando a cada vez que o histórico dobra |
| Refatorado sem os ajustes de D6.4 | 655 | ~10.870 |
| **Refatorado, versão final (D6.4)** | **67** | **~1.300; o job de 15 min fica em ~1.100 com qualquer histórico** |

A primeira estimativa (raw de ~90 GB para ≤ 1 GB, total de US$ 20 a 30/mês) contava só a leitura
do raw e supunha uma poda que não acontece. Refeita modelo a modelo, ela mostrou que o código
custaria cerca de 10 vezes o legado; daí a D6.4.

### D6.3 — Orquestração: dbt Cloud, três jobs e SLO em duas partes

**Escolha.** dbt Cloud, com os jobs como código (`orchestration/dbt_cloud/jobs.yml`, formato
dbt-jobs-as-code): job de 15 min (freshness como portão + `dbt run` com `limit_merge_days: 35`,
sem testes e sem `merchant_summary`, D6.4), job diário às 3h (sem limite, lookback de 27h, reconciliação com
severidade `error`) e job de correção disparado quando o diário falha (full refresh da cadeia).

SLO: execução de 15 min e defasagem raw → fato ≤ 15 min em 95% (dono: analytics engineering);
ponta a ponta ≤ 45 min em 95% (hoje 40,5 min, compartilhado com o ingestor).

| Cadência | Execuções/dia | p95 evento → agente | Custo do job frequente (estimativa) |
|---|---|---|---|
| **15 min** | 96 | 40,5 min | ~US$ 1.100/mês |
| 10 min | 144 | 36,6 min | ~US$ 1.650/mês |
| 5 min | 288 | 33,1 min | ~US$ 3.300/mês |

| Descartada | Por quê |
|---|---|
| Três cadências com full refresh semanal (lab 0008) | Escrito antes da reconciliação diária e da intermediate; deixava o relógio fora do job de 15 min |
| Airflow (Cosmos) | Mais infraestrutura; seria a escolha se o ingestor já fosse orquestrado lá |
| Cadência de 10 ou 5 min | −3,9 min de p95 por +50% de execuções (~US$ 550/mês a mais); o atraso dominante é o do ingestor (p95 29 min) |
| SLO único de 30 min ponta a ponta | Nasceria violado e sem dono |
| Streaming | Latência de segundos que ninguém pediu |

dbt Cloud foi escolha do Leonardo, que domina dbt e consegue sustentar a operação. Origem: lab
0008 → 0018.

### D6.4 — Custo constante com o histórico: marca d'água constante, prata particionada e testes no diário

**Problema.** A estimativa modelo a modelo (D6.2) mostrou ~655 GB por execução de 15 min,
~US$ 10.870/mês, cerca de 10 vezes o legado. Três causas: (1) marca d'água por subconsulta
(`_ingested_at > (select max(...) from this)`) não poda partição no BigQuery, então cada
execução lia o raw e a prata inteiros; (2) prata sem partição, e MERGE da prata e do histórico
sem predicado, lendo o destino inteiro; (3) ~110 testes genéricos a cada 15 min, cada um lendo
uma coluna da tabela inteira (272 dos 655 GB).

**Escolha.**

| Mudança | Onde | Efeito por execução (estimativa) |
|---|---|---|
| Marca d'água lida antes da consulta (`run_query`) e passada como literal `timestamp '...'` | macro `incremental_watermark` (`macros/incremental.sql`), 6 modelos incrementais | Eventos novos: raw de 52 GB → ~1 GB (hoje + ontem) |
| Prata particionada (`int_transactions` pela data da venda, histórico por `valid_from_utc`, `int_settlements` por `settlement_date`) com a janela de 35 dias na leitura do estado e no MERGE | macro `merge_window_start` | Estado + MERGE: tabela inteira → 35 dias |
| Deduplicação dos repasses no estado incremental (`int_settlements`), lendo só as entregas novas de `stg_settlements__deliveries` | `stg_settlements` continua como recálculo completo para testes e reconciliação | raw.settlements inteira (2 leituras) → entregas de hoje e ontem |
| `fct_settlements` incremental; `merchant_summary` só no diário (tag `daily`) | marts | Rebuilds de 16 GB → ~3 GB |
| Job de 15 min com `dbt run` (sem testes); todos os testes no diário, junto com a reconciliação | `orchestration/dbt_cloud/jobs.yml` | −272 GB |

Resultado: 655 → ~67 GB por execução; ~US$ 1.300/mês com o diário. O job de 15 min passa a ler
só a janela de 35 dias e fica em ~US$ 1.100/mês com qualquer histórico; só o diário cresce
(~US$ 200/mês com 180 dias, ~US$ 800 com 2 anos). O legado cresce ~US$ 190/mês a cada mês de
histórico; o refatorado, ~US$ 33. O ponto de equilíbrio fica em ~7 meses de histórico; com
2 anos, ~US$ 1.900 contra ~US$ 4.590.

| Descartada | Por quê |
|---|---|
| Manter o código e só documentar os ajustes (estado até esta decisão) | O próprio README admitiria custo ~10 vezes o do legado em produção |
| Particionar a prata por `_ingested_at` | A leitura do estado é por transação; a linha mudaria de partição a cada evento e a janela de 35 dias não se aplicaria |
| Rodar testes `severity: error` baratos no job de 15 min | Nenhum genérico é barato no BigQuery (varre a coluna inteira); a reconciliação diária pega o que importa |
| Marca d'água em tabela de controle | Mais um objeto para manter; `max()` na janela da própria tabela custa ~2 GB por execução |

**Riscos aceitos.** Dados do job de 15 min sem teste por até 24h (a reconciliação diária
corrige e alerta). Mudança em venda com mais de 35 dias espera o diário (já era assim no fato,
D4.5; agora vale também na prata). `merchant_summary` com até 24h de atraso: não é usado pela
camada semântica.

**Validação.** `provar_invariante.py` (cenário C com `dbt run`, janela de 10 dias e
`tag:daily` fora): 9 tabelas iguais ao full refresh, 89 transações adiadas e aplicadas pela
diária. Dentro da janela, a execução de 15 min já deixa o fato igual ao full refresh.
`validar_bigquery.py` compila os três modos com a marca d'água simulada.

## Critério de sucesso

Custo: as soluções implementadas estão no código e a prova da invariante cobre o cenário com
limite. Em produção, no primeiro mês: bytes por execução de 15 min ≤ 100 GB (estimativa: 67) e
sem crescer com o histórico (`INFORMATION_SCHEMA.JOBS` por label de modelo). Orquestração, em produção, depois de 7 dias: p95 da duração ≤ 15 min, p95 da defasagem do
dbt ≤ 15 min, p95 ponta a ponta ≤ 45 min (`medir_slo.py`).

## Suposições

- Custos e duração por execução são estimativas sobre o cenário ilustrativo; medir no primeiro mês.
- A FinLend usa ou pode usar dbt Cloud com encadeamento de jobs por status.
- raw.transactions e raw.settlements são particionadas por dia de `_ingested_at` (sem isso, a
  marca d'água constante não poda o raw; vale pedir ao time do ingestor).
- O repasse nunca tem `settlement_date` anterior ao dia da venda (0 casos nos lotes); por isso a
  busca do repasse em `int_transactions` usa a janela de 35 dias com 1 dia de folga.
- O `created_at` de uma transação é o mesmo em todos os eventos (0 divergências nos lotes).
