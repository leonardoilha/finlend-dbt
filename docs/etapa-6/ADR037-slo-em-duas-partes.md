# ADR037: SLO em duas partes, separando o dbt do ingestor

- **Status:** Aceita (desenho) · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [6. Extra](README.md)
- **Implementação:** [`scripts/medir_slo.py`](../../scripts/medir_slo.py), [`orchestration/README.md`](../../orchestration/README.md)
- **Origem no laboratório:** [0018](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0018-orquestracao-dbt-cloud-e-slo.md)

## Contexto

O near real time precisa de um compromisso mensurável. O atraso de um evento até o agente soma
o ingestor (p95 29 min nos lotes) e o dbt.

## Decisão

- **dbt:** duração da execução de 15 min e defasagem raw → fato ≤ 15 min em 95% das execuções.
  Dono: analytics engineering.
- **Ponta a ponta:** evento → agente ≤ 45 min em 95% (hoje 40,5 min, estimado), compartilhado
  com o ingestor.

## Motivo

Cada parte do SLO tem um dono que controla o que é medido. Um SLO único de 30 min nasceria
violado, porque só o ingestor já chega a 29 min no p95.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| SLO único de 30 min ponta a ponta | Nasceria violado e sem dono |

## Impactos

**Positivos.**
- Quando o SLO falha, sabe-se de quem é a parte que falhou.
- Critério de sucesso objetivo para os 7 primeiros dias em produção.

**Negativos e riscos.**
- 45 min ponta a ponta é mais frouxo do que "near real time" sugere; depende de conversa com o
  negócio.
- Os números atuais são estimativas; o SLO só vale depois de medido com `medir_slo.py`.
