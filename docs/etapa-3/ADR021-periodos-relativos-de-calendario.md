# ADR021: Períodos relativos pelo calendário

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [3. Camada semântica](README.md)
- **Implementação:** colunas de limite em [`rpt_reference_dates`](../../models/marts/rpt_reference_dates.sql); regra 13 do [SEMANTIC_NOTES](../../SEMANTIC_NOTES.md)
- **Origem no laboratório:** [0005](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0005-datas-de-negocio-em-brasilia.md)

## Contexto

"Último mês", "última semana" e "este trimestre" admitem leitura de calendário ou de janela
móvel (últimos 30 ou 7 dias).

## Decisão

Último mês = mês-calendário anterior; última semana = segunda a domingo da semana anterior
(confirmado pelo Leonardo); este trimestre = do início do trimestre até agora. O agente diz
qual leitura usou e cita a alternativa.

## Motivo

É o padrão de relatório financeiro, e os limites batem com fechamentos que o negócio já
conhece.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Últimos 30 / 7 dias | Não é o padrão de relatório financeiro; fica como alternativa citada pelo agente |

## Impactos

**Positivos.**
- Respostas comparáveis com os relatórios mensais e semanais.

**Negativos e riscos.**
- "Este trimestre" é parcial e não se compara direto com um trimestre fechado.
- A semana começa na segunda; no BigQuery, `date_trunc(d, week)` começa no domingo, por isso
  a macro de dialeto ([ADR029](../etapa-4/ADR029-mesmo-codigo-duckdb-bigquery.md)).
