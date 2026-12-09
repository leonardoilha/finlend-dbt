# Etapa 6: Extra: custo do BigQuery (e a orquestração de que a Parte 4 depende)

- **Status:** Custo: aceito e implementado. Orquestração: desenho aceito, jobs não criados.
- **Entrega:** [README](../../README.md#parte-6-extra--custo-do-bigquery) (Parte 6), [`orchestration/`](../../orchestration/README.md), [`scripts/medir_slo.py`](../../scripts/medir_slo.py), [`scripts/estimar_custo_bigquery.py`](../../scripts/estimar_custo_bigquery.py)

## O que a etapa pede

Escolher um extra: custo (por que a conta triplicou, olhando só o código legado) ou orquestração
(Prefect, Airflow ou dbt Cloud, conciliando a carga de 15 min com o rebuild diário).

## Regra de decisão

> **Fazer o extra que sai direto da leitura do legado e que as Partes 2 e 4 já resolvem: custo.**
> A orquestração entra só no que a Parte 4 depende (o limite de 35 dias do MERGE e a reconciliação
> diária precisam de um job diário), registrada como decisão, sem virar uma segunda entrega.

## Decisões

| ADR | Decisão |
|---|---|
| [ADR033](ADR033-extra-custo.md) | Extra escolhido: custo do BigQuery |
| [ADR034](ADR034-estimativa-de-custo-por-modelo.md) | Explicar o custo pelo código legado e estimar modelo a modelo |
| [ADR035](ADR035-orquestracao-dbt-cloud.md) | Orquestração na dbt Cloud, com três jobs como código |
| [ADR036](ADR036-cadencia-15-min.md) | Manter a cadência de 15 minutos |
| [ADR037](ADR037-slo-em-duas-partes.md) | SLO em duas partes, separando o dbt do ingestor |
| [ADR038](ADR038-job-15-min-le-so-a-janela.md) | Job de 15 min lê só a janela de 35 dias (marca d'água constante e prata particionada) |
| [ADR039](ADR039-testes-so-no-job-diario.md) | Testes só no job diário; o job de 15 min roda sem testes |

## Mapa de decisões

```mermaid
flowchart TD
    X{"Qual extra?"} -->|"os dois completos"| X1["o enunciado pede um"]
    X -->|"custo"| OK1["ADR033"]
    OK1 --> C{"Por que a conta<br/>triplicou?"}
    C -->|"rebuild completo, IN UNNEST,<br/>SELECT * no raw"| OK2["ADR034: legado ~US$ 1.130/mês,<br/>dobra com o histórico"]
    OK2 --> A{"O incremental<br/>já resolve?"}
    A -->|"marca d'água por subconsulta,<br/>testes a cada 15 min"| X2["655 GB por execução,<br/>~US$ 10.870/mês"]
    A -->|"marca d'água constante,<br/>prata particionada"| OK3["ADR038"]
    A -->|"testes só no diário"| OK5["ADR039: -272 GB"]
    OK3 --> T["67 GB, ~US$ 1.300/mês;<br/>2 anos: ~1.900 contra ~4.590"]
    OK5 --> T
    O{"Orquestração<br/>(o que a Parte 4 exige)"} -->|"Airflow"| X3["mais infraestrutura"]
    O -->|"dbt Cloud: 15 min,<br/>diário e correção"| OK4["ADR035"]
    K{"Cadência"} -->|"5 ou 10 min"| X4["+50% de execuções<br/>por -3,9 min de p95"]
    K -->|"15 min"| OK6["ADR036"]
    L{"SLO"} -->|"único, 30 min"| X5["nasce violado, sem dono"]
    L -->|"dbt 15 min +<br/>ponta a ponta 45 min"| OK7["ADR037"]
    class OK1,OK2,OK3,OK4,OK5,OK6,OK7 escolhida
    class X1,X2,X3,X4,X5 descartada
    classDef escolhida fill:#d4edda,stroke:#2e7d32,color:#1b5e20
    classDef descartada fill:#fde2e1,stroke:#c62828,color:#b71c1c
```

Verde: escolha (com o ADR). Vermelho: alternativa descartada, com o número que a descartou.

## Critério de sucesso

Custo: as soluções implementadas estão no código e a prova da invariante cobre o cenário com
limite. Em produção, no primeiro mês: bytes por execução de 15 min ≤ 100 GB (estimativa: 67) e
sem crescer com o histórico (`INFORMATION_SCHEMA.JOBS` por label de modelo). Orquestração, em
produção, depois de 7 dias: p95 da duração ≤ 15 min, p95 da defasagem do dbt ≤ 15 min, p95
ponta a ponta ≤ 45 min (`medir_slo.py`).

## Suposições

- Custos e duração por execução são estimativas sobre o cenário ilustrativo; medir no primeiro mês.
- A FinLend usa ou pode usar dbt Cloud com encadeamento de jobs por status.
- raw.transactions e raw.settlements são particionadas por dia de `_ingested_at` (sem isso, a
  marca d'água constante não poda o raw; vale pedir ao time do ingestor).
- O repasse nunca tem `settlement_date` anterior ao dia da venda (0 casos nos lotes); por isso a
  busca do repasse em `int_transactions` usa a janela de 35 dias com 1 dia de folga.
- O `created_at` de uma transação é o mesmo em todos os eventos (0 divergências nos lotes).
