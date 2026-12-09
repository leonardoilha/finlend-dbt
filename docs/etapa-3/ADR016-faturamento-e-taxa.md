# ADR016: "Faturou" = receita de taxas da FinLend, não TPV

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [3. Camada semântica](README.md)
- **Implementação:** métrica `fee_revenue_brl` ([`semantic/metrics.yml`](../../semantic/metrics.yml))
- **Origem no laboratório:** [0007](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0007-camada-semantica-metricflow.md)

## Contexto

A pergunta 3 pergunta quanto a FinLend "faturou" em taxas. "Faturar" pode ser lido como o
volume vendido pelos merchants (TPV).

## Decisão

"Faturou" = `fee_revenue_brl`, a receita de taxas dos repasses definida no
[ADR007](../etapa-2/ADR007-receita-taxas-no-grao-do-repasse.md).

## Motivo

O enunciado diz que a taxa é retida pela FinLend; o TPV é dinheiro do merchant.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| TPV | É o volume do merchant, não o que a FinLend fatura |

## Impactos

**Positivos.**
- Uma só leitura de "faturamento" em todas as respostas, com `llm_hint` no TPV dizendo que
  não é receita.

**Negativos e riscos.**
- Herda os limites do ADR007: não há faturamento por transação, por meio de pagamento nem "de
  hoje".
