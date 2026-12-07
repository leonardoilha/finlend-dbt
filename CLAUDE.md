# Instruções para assistentes de IA neste repositório

- Antes de mudar um modelo, leia o ADR da etapa em `docs/adr/` (índice em `docs/adr/README.md`).
- Estilo de código: ADR-02 D2.8 (CTEs com vírgula à esquerda, `final` no fim, um `.yml` por modelo, `data_tests`). Não reformate `models/legacy/` nem `legacy/`.
- Camadas (ADR-02 D2.6): staging = bronze (só lê sources), intermediate = prata (`*_utc` e estado dos incrementais), marts = ouro (só leem intermediate ou outro mart; datas em Brasília, `*_brt`). `python scripts/checar_camadas.py` precisa passar.
- Nomes de coluna com o tipo no sufixo (`_cents`, `_brl`, `_utc`, `_brt`); sem prefixos `vl_`/`nk_` (ADR-02 D2.8).
- Toda mudança em marts precisa passar em `dbt build` (lote 1) e `python scripts/provar_invariante.py` (inclui o cenário de produção com `limit_merge_days`, ADR-04 D4.5).
- Teste que varre a tabela inteira leva a tag `full_scan` (fica fora da execução de 15 min).
- Diferença de dialeto DuckDB × BigQuery vira macro com `adapter.dispatch` (ADR-04 D4.6); `python scripts/validar_bigquery.py` (com `requirements-bigquery.txt`) precisa passar.
- Decisão nova ou mudança de rumo: acrescente uma seção `D<etapa>.<n>` ao ADR da etapa, com alternativas descartadas, números e critério de sucesso; a decisão anterior fica como alternativa descartada. Liste as suposições na seção "Suposições" do ADR.
- Documentação em português.
