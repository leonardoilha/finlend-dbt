# Instruções para assistentes de IA neste repositório

- Antes de mudar um modelo, leia os ADRs da etapa em `docs/etapa-N/` (índice em `docs/README.md`).
- Estilo de código: ADR012 (CTEs com vírgula à esquerda, `final` no fim, um `.yml` por modelo, `data_tests`). Não reformate `models/legacy/` nem `legacy/`.
- Camadas (ADR010): staging = bronze (só lê sources), intermediate = prata (`*_utc` e estado dos incrementais), marts = ouro (só leem intermediate ou outro mart; datas em Brasília, `*_brt`). `python scripts/checar_camadas.py` precisa passar.
- Nomes de coluna com o tipo no sufixo (`_cents`, `_brl`, `_utc`, `_brt`); sem prefixos `vl_`/`nk_` (ADR013).
- Toda mudança em marts precisa passar em `dbt build` (lote 1) e `python scripts/provar_invariante.py` (inclui o cenário de produção com `limit_merge_days`, ADR028).
- Teste que varre a tabela inteira leva a tag `full_scan`. O job de 15 min roda `dbt run`, sem testes; todos os testes rodam no diário (ADR039).
- Modelo incremental: marca d'água com a macro `incremental_watermark` (literal, nunca subconsulta) e janela com `merge_window_start` na leitura do estado, no filtro da fonte e em `incremental_predicates` (ADR038). Modelo que relê tabela inteira leva a tag `daily`.
- Diferença de dialeto DuckDB × BigQuery vira macro com `adapter.dispatch` (ADR029); `python scripts/validar_bigquery.py` (com `requirements-bigquery.txt`) precisa passar.
- Decisão nova: crie um ADR com o próximo número em `docs/etapa-N/` (contexto, decisão, motivo, alternativas consideradas, impactos positivos e negativos) e acrescente-o à tabela do `README.md` da etapa. Mudança de rumo: edite o ADR existente; a decisão anterior fica como alternativa descartada, com o motivo e a data. Suposições comuns da etapa ficam no `README.md` dela.
- Documentação em português.
