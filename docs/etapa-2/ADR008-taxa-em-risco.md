# ADR008: Medir a taxa em risco sem mudar a receita

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [2. Refatoração seletiva](README.md)
- **Implementação:** `fee_at_risk_brl` e flags `is_reversed_before/after_settlement` em [`fct_transactions`](../../models/marts/fct_transactions.sql)
- **Testes:** [`warn_settlement_of_reversed_transactions`](../../tests/warn_settlement_of_reversed_transactions.sql), [`assert_fee_at_risk_within_settlement_fee`](../../tests/assert_fee_at_risk_within_settlement_fee.sql)
- **Origem no laboratório:** [0014](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0014-taxa-em-risco-e-repasse-de-venda-estornada.md), pedido do Leonardo para medir em vez de deixar a pergunta aberta

## Contexto

Das 426 transações repassadas que hoje estão estornadas ou contestadas, **300** foram desfeitas
depois do repasse (taxa já retida) e **115** antes, mas repassadas assim mesmo pelo valor cheio
(**R$ 9.089,78**; 114 são crédito, que repassa em D+30). Os dados não dizem se a taxa é
devolvida nem se o repasse a mais é compensado.

## Decisão

A receita não muda. `fee_at_risk_brl` estima a exposição (parte proporcional da taxa,
**R$ 662,91**, 6,6% da receita), as flags `is_reversed_before/after_settlement` marcam os
casos e um teste de aviso lista os 115.

## Motivo

Não há dado para decidir a regra; descontar afirmaria uma regra desconhecida. Medir deixa o
risco consultável pelo CFO e pelo agente, e a decisão fica com o financeiro.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Descontar a taxa em risco da receita | Afirma uma regra que nenhum dado confirma |
| Só registrar no README | O risco não fica consultável pelo CFO nem pelo agente |
| Teste com severidade `error` | Travaria a execução de 15 min por algo que o modelo não corrige |
| Receita estimada para vendas ainda não repassadas | Um segundo número de "receita" competindo com o oficial |

## Impactos

**Positivos.**
- O financeiro vê o tamanho da pergunta em aberto (R$ 662,91) e os 115 repasses a conferir.
- O agente pode responder "quanto da receita está em risco" sem mudar a receita oficial.

**Negativos e riscos.**
- A estimativa supõe taxa proporcional ao valor das vendas e estorno integral; se a regra real
  for outra, o número muda.
- O build tem um aviso permanente enquanto houver casos, que pode ser ignorado com o tempo.
