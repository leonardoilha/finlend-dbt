# ADR017: Estornos de um período contados pelo momento do estorno

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [3. Camada semântica](README.md)
- **Implementação:** métrica `refunded_transactions` com tempo em `refunded_at_brt` ([`semantic/`](../../semantic/))
- **Origem no laboratório:** [0007](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0007-camada-semantica-metricflow.md)

## Contexto

A pergunta 4 pede as transações "estornadas hoje". O período pode ser aplicado à data da venda
ou à data do estorno.

## Decisão

Contar pelo tempo do estorno, `refunded_at_brt`.

## Motivo

"Estornadas hoje" é o estorno de hoje, não a venda de hoje. Pela data da venda, um estorno de
hoje sobre uma venda de semana passada ficaria de fora.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| `created_at_brt` (data da venda) | Responde "vendas de hoje que já foram estornadas", outra pergunta |

## Impactos

**Positivos.**
- A resposta acompanha o que o operador vê ao longo do dia (3 até 11:49 no lote 1; 5 depois do
  lote 2).

**Negativos e riscos.**
- A resposta do dia é provisória: cresce a cada carga de 15 min e com atrasos do ingestor.
- Cada métrica de evento precisa declarar seu tempo; misturar com métricas pela data da venda
  na mesma consulta pode confundir.
