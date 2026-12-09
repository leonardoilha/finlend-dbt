# ADR007: Receita da FinLend = taxas, no grão do repasse

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [2. Refatoração seletiva](README.md)
- **Implementação:** [`fct_settlements`](../../models/marts/fct_settlements.sql), ponte [`stg_settlement_transactions`](../../models/staging/raw/stg_settlement_transactions.sql), métrica `fee_revenue_brl` ([`semantic/`](../../semantic/))
- **Testes:** [`assert_fees_not_fanned_out`](../../tests/assert_fees_not_fanned_out.sql), [`assert_settlement_amounts_balance`](../../tests/assert_settlement_amounts_balance.sql)
- **Origem no laboratório:** [0004](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0004-receita-de-taxas-no-grao-do-repasse.md)

## Contexto

Cada repasse cobre uma ou mais transações e traz uma taxa (`fee_amount`) só no nível do
repasse. O legado faz join da transação com o repasse e soma a taxa em cada transação
(problema 2, fan-out). O antigo `revenue_impact` era TPV chamado de receita (problema 4).

## Decisão

Receita = soma de `fee_amount` dos repasses, reconhecida na `settlement_date`, paga ou não
(`is_paid` filtra). `fct_settlements` é a única fonte de taxas; a ligação transação → repasse
é uma ponte com join por igualdade. O antigo `revenue_impact` virou `net_tpv`, com
`llm_hint` dizendo que não é receita.

## Motivo

O enunciado diz que a taxa é retida pela FinLend; é a receita dela. **1.947** repasses cobrem
mais de uma transação (até 8): somar a taxa por transação dá **2,93x** a receita real
(R$ 29.534,43 no legado contra R$ 10.069,83). A `settlement_date` é quando a taxa é retida.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Taxa em cada transação (legado) | 2,93x a receita real |
| Ratear a taxa pelo valor | Inventa um número que a fonte não tem |
| `in unnest()` + `distinct` | Cross join no BigQuery; o `distinct` em valor some com dois repasses de mesma taxa |
| Reconhecer em `paid_at` | `paid_at` é o pagamento ao merchant; deixaria de fora 19 repasses agendados |

## Impactos

**Positivos.**
- Receita correta e sem duplicação; o teste confere fonte = fato = resumo.
- Join por igualdade, que também tira o cross join do custo ([ADR034](../etapa-6/ADR034-estimativa-de-custo-por-modelo.md)).

**Negativos e riscos.**
- Não há receita por transação nem por meio de pagamento: a fonte só tem a taxa por repasse.
- Não há receita "de hoje": a taxa só existe quando o repasse é gerado (D+1 ou mais).
- Supõe que `settlement_date` já é data de Brasília (é `DATE`).
