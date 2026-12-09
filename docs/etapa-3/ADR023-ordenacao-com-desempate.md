# ADR023: Ordenação com desempate por merchant

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [3. Camada semântica](README.md)
- **Implementação:** `--order -chargeback_rate,merchant` em [`scripts/perguntas_semanticas.sh`](../../scripts/perguntas_semanticas.sh)
- **Origem no laboratório:** [0007](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0007-camada-semantica-metricflow.md)

## Contexto

Ordenando só pela taxa, merchants empatados trocavam de posição a cada execução, e os
arquivos de [`resultados/`](../../resultados/) mudavam sem mudar nenhum número.

## Decisão

Ordenar pela métrica e desempatar pelo merchant (`--order -chargeback_rate,merchant`).

## Motivo

Saída reproduzível: reexecutar o script não muda `resultados/`.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Ordenar só pela taxa | Empates mudavam a ordem a cada execução |

## Impactos

**Positivos.**
- Diferença em `resultados/` passa a significar mudança de número.

**Negativos e riscos.**
- Regra a lembrar em cada consulta ordenada; o MetricFlow não a aplica sozinho.
