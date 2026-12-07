# FinLend — projeto dbt refatorado

Solução do teste técnico de Analytics Engineer Pleno (Franq).

Este commit é o ponto de partida do enunciado: o projeto legado em [`legacy/`](legacy/), os
dados em `data/lote_1` e `data/lote_2` e o script que carrega um lote no schema `raw` do DuckDB.
A solução entra em pull requests, um por tema, na ordem das etapas do enunciado.

Este repositório foi reorganizado a partir do laboratório
[`finlend-dbt-refatorado`](https://github.com/leonardoilha/finlend-dbt-refatorado), onde o
trabalho e as discussões aconteceram. Os commits e PRs aqui seguem as etapas do enunciado para
facilitar a leitura; não são o histórico original do desenvolvimento.

```bash
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
python scripts/carregar_lote.py 1
```
