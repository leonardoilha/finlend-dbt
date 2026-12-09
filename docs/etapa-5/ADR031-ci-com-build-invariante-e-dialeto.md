# ADR031: CI com build, invariante, camadas e dialeto em cada push

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [5. Documento de decisões](README.md)
- **Implementação:** [`.github/workflows/ci.yml`](../../.github/workflows/ci.yml)
- **Origem no laboratório:** [0009](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0009-ci-com-prova-da-invariante.md)

## Contexto

As garantias do projeto (testes, invariante do incremental, regra de camadas, compatibilidade
com BigQuery) só valem se forem reexecutadas a cada mudança.

## Decisão

GitHub Actions, tudo em DuckDB, sem segredo: carrega o lote 1, `dbt build`,
`checar_camadas.py`, `provar_invariante.py`, `demonstrar_reconciliacao.py` e, em job
separado, `validar_bigquery.py`.

## Motivo

As garantias não dependem de alguém lembrar de rodar; o projeto inteiro roda em minutos sem
conta em nenhum serviço.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Rodar à mão | Depende de disciplina |
| Slim CI da dbt Cloud | É o alvo em produção, mas exige conta; aqui o projeto inteiro roda em minutos |
| Comparar o texto de `resultados/` | O MetricFlow imprime cabeçalhos que mudam entre versões; geraria falso alarme |

## Impactos

**Positivos.**
- Todo PR prova build, invariante, camadas, reconciliação e dialeto antes do merge.
- O avaliador vê a prova rodando, sem instalar nada.

**Negativos e riscos.**
- As respostas da camada semântica em `resultados/` não são comparadas automaticamente; uma
  mudança de número ali depende de rodar `perguntas_semanticas.sh`.
- A CI roda só o lote 1 em DuckDB; o comportamento em BigQuery é validado por sintaxe.
