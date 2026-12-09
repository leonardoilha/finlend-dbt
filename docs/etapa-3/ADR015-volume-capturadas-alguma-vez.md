# ADR015: "Volume" e "transacionou" = transações capturadas alguma vez

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [3. Camada semântica](README.md)
- **Implementação:** métricas `captured_transactions`, `captured_tpv_brl` e `transaction_attempts` ([`semantic/metrics.yml`](../../semantic/metrics.yml)); coluna `is_captured`
- **Origem no laboratório:** [0007](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0007-camada-semantica-metricflow.md)

## Contexto

A pergunta 1 pede o "volume" do merchant; outras falam em "transacionou". Uma transação pode
ter sido capturada e depois estornada ou contestada; outras falharam ou ficaram só autorizadas.

## Decisão

Volume = transações capturadas alguma vez (`is_captured`), incluindo as depois estornadas,
pela data da venda. Como "volume" é ambíguo, o agente responde quantidade **e** valor.
Tentativas (todas as transações, inclusive falhas) ficam numa métrica separada.

## Motivo

Uma venda estornada aconteceu; falha e autorização pendente não são venda. Contar só as que
hoje estão `captured` faria o volume de um mês cair cada vez que um estorno chega.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Só as transações hoje `captured` | Some a venda estornada; o volume passado muda com o tempo |
| Todas as tentativas | Conta falhas e autorizações pendentes como venda |

## Impactos

**Positivos.**
- O volume de um período passado fica estável.
- A mesma base serve de denominador da taxa de chargeback
  ([ADR019](ADR019-chargeback-oficial-por-evento.md)).

**Negativos e riscos.**
- Quem espera "volume líquido de estornos" precisa do TPV líquido (`net_tpv_brl`), outra métrica;
  o agente precisa deixar isso claro.
- Suposição: o negócio entende volume como venda realizada, estornada ou não.
