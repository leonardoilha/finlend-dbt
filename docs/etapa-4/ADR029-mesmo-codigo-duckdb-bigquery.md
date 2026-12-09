# ADR029: Mesmo código para DuckDB e BigQuery

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [4. Near real time](README.md)
- **Implementação:** [`macros/cross_db.sql`](../../macros/cross_db.sql), [`macros/timezone.sql`](../../macros/timezone.sql), [`macros/status.sql`](../../macros/status.sql), [`scripts/validar_bigquery.py`](../../scripts/validar_bigquery.py) na CI
- **Origem no laboratório:** [0013](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0013-escopo-de-compatibilidade-com-bigquery.md), escolha do Leonardo

## Contexto

O desafio roda em DuckDB; a produção da FinLend é BigQuery. O enunciado pede, no README, como
ficaria no BigQuery.

## Decisão

Cada diferença de dialeto é uma macro com `adapter.dispatch` (12 tipos de trecho).
`validar_bigquery.py` compila o projeto para o adaptador bigquery sem conexão e valida o SQL
com o sqlglot; roda na CI. Configs de partição e cluster do BigQuery ficam nos modelos,
condicionadas ao adaptador.

## Motivo

Duas diferenças mudariam número **sem erro** numa tradução literal: `date_trunc(d, week)`
começa no domingo no BigQuery (a última semana viraria 08 a 14/11 e a pergunta 3 mudaria) e
`md5()` devolve bytes no BigQuery. Com o código pronto e validado, a migração não depende de
alguém lembrar dessas diferenças.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Só DuckDB, BigQuery só no README (recomendação inicial da IA) | Atende o enunciado ao pé da letra, mas a produção é BigQuery; o Leonardo preferiu o código pronto |
| `if target.type` dentro dos modelos | Espalha dialeto; o dispatch concentra em macros |
| Dois projetos | Divergência garantida |

## Impactos

**Positivos.**
- Um projeto só; as armadilhas de dialeto ficam em macros testadas.

**Negativos e riscos.**
- A validação BigQuery é de sintaxe, não de execução: tipos, permissões e custo real só
  aparecem rodando lá.
- Toda função nova com diferença de dialeto exige uma macro; quem esquecer só descobre na
  validação da CI.
