# ADR034: Explicar o custo pelo código legado e estimar modelo a modelo

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [6. Extra](README.md)
- **Implementação:** [`scripts/estimar_custo_bigquery.py`](../../scripts/estimar_custo_bigquery.py), [`IMPACTO_E_ROI.md`](../../IMPACTO_E_ROI.md)
- **Origem no laboratório:** Parte 6 do README do laboratório

## Contexto

O enunciado pergunta por que a conta do BigQuery triplicou, olhando só o código legado. Não há
dados de faturamento; o lote é pequeno demais para medir.

## Decisão

Listar as causas pelo código, em ordem de impacto, e estimar o custo modelo a modelo, sobre um
cenário ilustrativo (1 milhão de transações por dia, 180 dias de histórico), para o legado e
para o refatorado.

Causas, em ordem: (1) rebuild completo do `revenue_report` a cada execução, proporcional ao
histórico, a explicação mais provável para triplicar; (2) join `IN UNNEST` sem igualdade
(16 mil × 2,9 mil = 47 milhões de comparações já no lote 1); (3) `stg_transactions` como view
com `SELECT *`, que relê o raw e o JSON `metadata`; (4) partição em data UTC e sem
clustering; (5) analistas consultando o raw para conferir números que "nunca batem".

Implementado: incremental com marca d'água e MERGE só nas transações afetadas
([ADR024](../etapa-4/ADR024-merge-com-dobra-idempotente.md)); ponte com join por igualdade
([ADR007](../etapa-2/ADR007-receita-taxas-no-grao-do-repasse.md)); staging com colunas
explícitas; fato particionado por `created_date_brt` e clusterizado pelos filtros da Parte 3;
camada semântica no lugar de SQL livre. Falta: `require_partition_filter` no raw, cotas por
usuário e labels de custo por modelo.

## Motivo

A estimativa modelo a modelo mostrou o que a primeira estimativa escondia: o código refatorado,
como estava, custaria cerca de 10 vezes o legado, o que levou ao
[ADR038](ADR038-job-15-min-le-so-a-janela.md) e ao [ADR039](ADR039-testes-so-no-job-diario.md).

| | GB por execução de 15 min | US$/mês (com o job diário) |
|---|---|---|
| Legado | 69 | ~1.130, dobrando a cada vez que o histórico dobra |
| Refatorado sem os ajustes do ADR038 e ADR039 | 655 | ~10.870 |
| **Refatorado, versão final** | **67** | **~1.300; o job de 15 min fica em ~1.100 com qualquer histórico** |

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Estimar só pela leitura do raw (primeira estimativa: ~90 GB para ≤ 1 GB, US$ 20 a 30/mês) | Contava só o raw e supunha uma poda que não acontece; escondia o custo real do refatorado |

## Impactos

**Positivos.**
- As causas ficam ligadas a linhas do legado, e cada uma tem correção no código.
- A estimativa reproduzível por script expôs um problema do próprio refatorado antes da
  produção.

**Negativos e riscos.**
- São estimativas sobre um cenário ilustrativo, não medição; o critério de sucesso é medir no
  primeiro mês (`INFORMATION_SCHEMA.JOBS` por label de modelo).
- O refatorado custa o mesmo que o legado hoje (~US$ 1.300 contra ~1.130); o ganho é a curva
  plana com o histórico, não economia imediata.
