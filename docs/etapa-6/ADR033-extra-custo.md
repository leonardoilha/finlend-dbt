# ADR033: Extra escolhido: custo do BigQuery

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [6. Extra](README.md)
- **Implementação:** [README](../../README.md#parte-6-extra--custo-do-bigquery) (Parte 6)
- **Origem no laboratório:** Parte 6 do README do laboratório

## Contexto

A Parte 6 pede um extra: custo (por que a conta triplicou, olhando só o código legado) ou
orquestração (Prefect, Airflow ou dbt Cloud, conciliando a carga de 15 min com o rebuild
diário). O laboratório tinha feito os dois.

## Decisão

Entregar o extra de custo. A orquestração entra só no que a Parte 4 depende (o limite de 35
dias do MERGE e a reconciliação diária precisam de um job diário), registrada como decisão
([ADR035](ADR035-orquestracao-dbt-cloud.md) a [ADR037](ADR037-slo-em-duas-partes.md)), sem
virar uma segunda entrega.

## Motivo

O enunciado pede um. Custo sai direto da leitura do legado e já é resolvido pelas Partes 2 e 4.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Os dois extras completos (estado do laboratório até a revisão) | O enunciado pede um; volume sem ganho de avaliação |
| Só orquestração | Deixaria sem resposta a queixa de custo que abre o enunciado, que as Partes 2 e 4 já atacam |

## Impactos

**Positivos.**
- Foco num extra só, com estimativa por modelo ([ADR034](ADR034-estimativa-de-custo-por-modelo.md)).

**Negativos e riscos.**
- A orquestração fica como desenho: os jobs estão como código, mas não foram criados numa
  conta da dbt Cloud.
