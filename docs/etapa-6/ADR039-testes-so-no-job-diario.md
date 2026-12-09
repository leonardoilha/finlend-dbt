# ADR039: Testes só no job diário; o job de 15 min roda sem testes

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [6. Extra](README.md)
- **Implementação:** [`orchestration/dbt_cloud/jobs.yml`](../../orchestration/dbt_cloud/jobs.yml); tag `full_scan` nos testes que varrem a tabela inteira
- **Origem:** decidida neste repositório, depois da consolidação; sem ADR no laboratório

## Contexto

Na estimativa modelo a modelo ([ADR034](ADR034-estimativa-de-custo-por-modelo.md)), ~110
testes genéricos a cada 15 min, cada um lendo uma coluna da tabela inteira, somavam 272 dos
655 GB de cada execução.

## Decisão

O job de 15 min roda `dbt run`, sem testes. Todos os testes rodam no job diário, junto com a
reconciliação ([ADR027](../etapa-4/ADR027-reconciliacao-diaria.md)). Teste que varre a tabela
inteira leva a tag `full_scan`.

## Motivo

−272 GB por execução. Nenhum teste genérico é barato no BigQuery, e a reconciliação diária pega
o que importa: divergência entre o estado incremental e o recálculo da fonte.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Rodar testes `severity: error` baratos no job de 15 min | Nenhum genérico é barato no BigQuery (varre a coluna inteira) |
| Todos os testes a cada 15 min (estado anterior) | 272 GB por execução, ~40% do custo |

## Impactos

**Positivos.**
- O job de 15 min fica rápido e barato, e o SLO do dbt
  ([ADR037](ADR037-slo-em-duas-partes.md)) fica mais folgado.

**Negativos e riscos.**
- Dados do job de 15 min sem teste por até 24h; a reconciliação diária corrige e alerta.
- Um erro de lógica introduzido num deploy pode ficar visível ao agente até o diário; a CI
  ([ADR031](../etapa-5/ADR031-ci-com-build-invariante-e-dialeto.md)) é a barreira antes disso.
