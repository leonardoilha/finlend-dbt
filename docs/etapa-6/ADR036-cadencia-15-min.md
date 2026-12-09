# ADR036: Manter a cadência de 15 minutos

- **Status:** Aceita (desenho) · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [6. Extra](README.md)
- **Implementação:** cron do job de 15 min em [`orchestration/dbt_cloud/jobs.yml`](../../orchestration/dbt_cloud/jobs.yml)
- **Origem no laboratório:** [0018](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0018-orquestracao-dbt-cloud-e-slo.md)

## Contexto

A carga do raw é a cada 15 min. Rodar o dbt mais vezes reduziria o atraso até o agente, a um
custo maior.

## Decisão

Manter 15 min.

## Motivo

| Cadência | Execuções/dia | p95 evento → agente | Custo do job frequente (estimativa) |
|---|---|---|---|
| **15 min** | 96 | 40,5 min | ~US$ 1.100/mês |
| 10 min | 144 | 36,6 min | ~US$ 1.650/mês |
| 5 min | 288 | 33,1 min | ~US$ 3.300/mês |

Ir para 10 min dá −3,9 min de p95 por +50% de execuções (~US$ 550/mês a mais). O atraso
dominante é o do ingestor (p95 29 min).

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Cadência de 10 ou 5 min | Ganho de minutos por custo 50% a 200% maior |
| Streaming | Latência de segundos que ninguém pediu |

## Impactos

**Positivos.**
- Custo do job frequente fixo em ~US$ 1.100/mês (estimativa), com a mesma cadência da carga.

**Negativos e riscos.**
- Tempo real abaixo de ~30 min não é possível sem mexer no ingestor.
- Os números de p95 são estimativas sobre os lotes; medir em produção com `medir_slo.py`.
