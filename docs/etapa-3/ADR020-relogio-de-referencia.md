# ADR020: "Agora" = maior `_ingested_at`, materializado em `rpt_reference_dates`

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [3. Camada semântica](README.md)
- **Implementação:** [`int_reference_clock`](../../models/intermediate/int_reference_clock.sql), [`rpt_reference_dates`](../../models/marts/rpt_reference_dates.sql), semantic model `reference_dates`
- **Origem no laboratório:** [0005](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0005-datas-de-negocio-em-brasilia.md)

## Contexto

As perguntas usam "hoje", "último mês" e "este trimestre". O enunciado fixa "agora" como o
momento dos dados carregados, não o relógio da máquina.

## Decisão

"Agora" = maior `_ingested_at` de `raw.transactions`, em Brasília (20/11/2026 11:49 no lote 1),
materializado em `rpt_reference_dates` junto com os limites de semana, mês e trimestre. Ler o
relógio é o passo 0 do agente.

## Motivo

Torna as respostas reproduzíveis e coerentes com o enunciado: o mesmo dado dá a mesma resposta
em qualquer dia.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| `current_date` | Contradiz o enunciado e torna as respostas não reproduzíveis |

## Impactos

**Positivos.**
- Os limites de período ficam num lugar só; o agente não calcula datas.

**Negativos e riscos.**
- Se a ingestão parar, "hoje" para junto e o agente responde sobre um dia antigo sem perceber;
  o freshness do job de 15 min é a proteção
  ([ADR035](../etapa-6/ADR035-orquestracao-dbt-cloud.md)).
- O agente precisa fazer uma consulta a mais antes de cada pergunta com período relativo.
