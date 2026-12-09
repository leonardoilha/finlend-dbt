# ADR028: MERGE limitado a 35 dias na execução de 15 min

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [4. Near real time](README.md)
- **Implementação:** var `limit_merge_days`, `incremental_predicates` em [`fct_transactions`](../../models/marts/fct_transactions.sql), macro `merge_window_start` ([`macros/incremental.sql`](../../macros/incremental.sql))
- **Origem no laboratório:** [0018](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0018-orquestracao-dbt-cloud-e-slo.md), depois de o Leonardo perguntar "por que não 30?"

## Contexto

Sem limite, o MERGE da execução de 15 min pode tocar partições antigas do fato 96 vezes por dia
sempre que chega evento de venda antiga. O crédito repassa em D+30 e o vínculo do repasse
chega com 30 ou 31 dias.

## Decisão

Com `--vars '{limit_merge_days: 35}'`, `fct_transactions` usa `incremental_predicates` em
`created_date_brt >= hoje − 35` (poda de partição no BigQuery). A origem também é filtrada.
A execução diária, sem limite e com lookback de 27h, aplica o resto em no máximo 24h.
Revisto no [ADR038](../etapa-6/ADR038-job-15-min-le-so-a-janela.md): a int passou a ser
particionada e a mesma janela vale para a prata, o histórico e os repasses.

## Motivo

| Limite | Repasses adiados para o diário | Eventos adiados |
|---|---|---|
| 30 dias | **403** (~6% dos repasses, todos crédito) | 47 |
| **35 dias** | **0** | 36 |

Com 35 dias nenhum repasse espera o diário; os dias 32 a 35 são margem para dia útil. Custo:
5 partições a mais por MERGE. Sem filtrar a origem, o MERGE inseriria de novo as vendas
antigas (erro pego ao escrever o cenário C da prova).

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| 30 dias | 403 repasses de crédito esperariam o diário |
| Sem limite | MERGE em partições antigas 96 vezes por dia |
| Limitar a int (na época) | A int não era particionada; passou a ser no ADR038 |

## Impactos

**Positivos.**
- O MERGE de 15 min lê e escreve um número fixo de partições, qualquer que seja o histórico.
- O cenário C da prova ([ADR026](ADR026-prova-da-invariante-por-script.md)) confirma que
  15 min + diário = full refresh.

**Negativos e riscos.**
- Mudança em venda com mais de 35 dias (estorno ou chargeback tardio) só aparece depois do
  job diário, até 24h depois.
- Suposição: 35 dias cobrem o D+30 do crédito mais feriados; se o prazo de repasse mudar, o
  limite precisa mudar junto.
