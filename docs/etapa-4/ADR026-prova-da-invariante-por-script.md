# ADR026: Provar a invariante por script, com bancos independentes

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [4. Near real time](README.md)
- **Implementação:** [`scripts/provar_invariante.py`](../../scripts/provar_invariante.py), na CI
- **Origem no laboratório:** [0006](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0006-incremental-por-ingested-at.md)

## Contexto

O enunciado pede uma forma reproduzível de provar que lote 1 → incremental com lote 2 é
idêntico ao full refresh dos dois lotes.

## Decisão

`provar_invariante.py` monta três bancos: (A) lote 1 → build → lote 2 → build incremental →
build sem dados novos; (B) lote 1 + lote 2 → `build --full-refresh`; (C) o cenário de produção,
com a execução de 15 min limitada ([ADR028](ADR028-merge-limitado-a-35-dias.md)) seguida da
diária. Compara intermediate e marts linha a linha com `EXCEPT ALL` nos dois sentidos e sai
com código 1 se houver diferença.

## Motivo

A invariante compara dois caminhos, e cada caminho precisa de um banco próprio. Um teste dbt
vê um banco só.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Um teste dbt | O teste vê um banco só; a invariante compara dois caminhos |

## Impactos

**Positivos.**
- Resultado: 9 tabelas, A e C contra B, 0 linhas de diferença (`fct_transactions` 8.058 linhas,
  `fct_transaction_status_history` 16.332); 426 transações tocadas pelo lote 2.
- Roda na CI, então qualquer mudança que quebre a invariante falha o PR.

**Negativos e riscos.**
- Prova sobre os dois lotes do desafio; um padrão de dado que não aparece neles não é testado.
- Roda só em DuckDB; no BigQuery a garantia vem do mesmo código
  ([ADR029](ADR029-mesmo-codigo-duckdb-bigquery.md)), não de uma execução.
- Três builds a cada CI, o passo mais longo do pipeline.
