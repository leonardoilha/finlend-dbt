# ADR035: Orquestração na dbt Cloud, com três jobs como código

- **Status:** Aceita (desenho; jobs não criados numa conta) · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [6. Extra](README.md)
- **Implementação:** [`orchestration/dbt_cloud/jobs.yml`](../../orchestration/dbt_cloud/jobs.yml), [`orchestration/README.md`](../../orchestration/README.md)
- **Origem no laboratório:** [0008](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0008-orquestracao-e-slo-de-15-minutos.md) (substituído) → [0018](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0018-orquestracao-dbt-cloud-e-slo.md)

## Contexto

A Parte 4 depende de um job diário: o MERGE de 15 min é limitado a 35 dias
([ADR028](../etapa-4/ADR028-merge-limitado-a-35-dias.md)) e a reconciliação é diária
([ADR027](../etapa-4/ADR027-reconciliacao-diaria.md)). Falta decidir quem dispara o quê.

## Decisão

dbt Cloud, com os jobs como código (formato dbt-jobs-as-code):

- **15 min:** freshness como portão + `dbt run` com `limit_merge_days: 35`, sem testes e sem
  `merchant_summary` ([ADR039](ADR039-testes-so-no-job-diario.md)).
- **Diário, às 3h:** sem limite, lookback de 27h, todos os testes e reconciliação com
  severidade `error`.
- **Correção:** disparado quando o diário falha; full refresh da cadeia.

## Motivo

O Leonardo domina dbt e consegue sustentar a operação; os jobs ficam revisados por PR.
Encadeamento por status de job resolve o fluxo diário → correção sem outra ferramenta.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Três cadências com full refresh semanal (lab 0008) | Escrito antes da reconciliação diária e da intermediate; deixava o relógio fora do job de 15 min |
| Airflow (Cosmos) | Mais infraestrutura; seria a escolha se o ingestor já fosse orquestrado lá |

## Impactos

**Positivos.**
- Os jobs são versionados e revisados como o resto do código.
- O job de correção fecha o ciclo da reconciliação sem intervenção manual.

**Negativos e riscos.**
- Dependência de licença da dbt Cloud; suposição de que a FinLend usa ou pode usar, com
  encadeamento de jobs por status.
- O ingestor fica fora da orquestração: o portão de freshness detecta o atraso, mas não o
  resolve.
