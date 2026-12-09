# ADR022: Aplicar o corte de 2% sobre o resultado, não no filtro de métrica

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [3. Camada semântica](README.md)
- **Implementação:** pergunta 2 em [`scripts/perguntas_semanticas.sh`](../../scripts/perguntas_semanticas.sh); armadilha 6 do [SEMANTIC_NOTES](../../SEMANTIC_NOTES.md)
- **Origem no laboratório:** [0007](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0007-camada-semantica-metricflow.md)

## Contexto

A pergunta 2 pede os merchants acima de 2%. O MetricFlow aceita filtrar por métrica
(`--where "{{ Metric('chargeback_rate', ...) }} > 0.02"`).

## Decisão

Pedir a métrica por merchant no trimestre e aplicar o corte sobre as 20 linhas do resultado.

## Motivo

O filtro de métrica rodou sem erro e devolveu um merchant errado: calcula a métrica sobre a
história inteira, ignorando o intervalo. Só apareceu na conferência com SQL independente.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Filtro de métrica do MetricFlow | Ignora o intervalo e devolve merchant errado, sem erro |

## Impactos

**Positivos.**
- Resposta correta e conferida contra o raw; a armadilha fica registrada para o agente.

**Negativos e riscos.**
- O agente recebe todas as linhas e filtra depois; com milhares de merchants, a resposta fica
  maior.
- Depende de o agente seguir a regra; o MetricFlow não impede o filtro errado.
