# ADR018: Clientes únicos como contagem distinta não aditiva

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [3. Camada semântica](README.md)
- **Implementação:** métrica `unique_customers` ([`semantic/metrics.yml`](../../semantic/metrics.yml))
- **Origem no laboratório:** [0007](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0007-camada-semantica-metricflow.md)

## Contexto

A pergunta 5 pede os clientes únicos no trimestre. O mesmo cliente compra em vários merchants
e em vários meses.

## Decisão

`count distinct` de `customer_id` entre as capturadas, com aviso, na métrica e no
SEMANTIC_NOTES, de que não soma entre merchants nem entre períodos.

## Motivo

Por merchant dá de 75 a 116 clientes; a soma passaria do total de 1.483 do trimestre.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Somar os clientes por merchant | Conta o mesmo cliente várias vezes |

## Impactos

**Positivos.**
- O total do trimestre e o recorte por merchant saem certos, cada um na sua consulta.

**Negativos e riscos.**
- O agente precisa recalcular para cada recorte; não pode somar resultados parciais.
- Em BigQuery, `count distinct` exato em volume alto custa mais que uma estimativa aproximada.
