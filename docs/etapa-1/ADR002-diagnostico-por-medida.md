# ADR002: Diagnosticar rodando o legado e medindo cada problema

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [1. Diagnóstico](README.md)
- **Implementação:** [`legacy/`](../../legacy/), `models/legacy/` (desligado por padrão), [`analyses/diagnostico_lote1.sql`](../../analyses/diagnostico_lote1.sql), [`scripts/demonstrar_nao_determinismo.py`](../../scripts/demonstrar_nao_determinismo.py)
- **Origem no laboratório:** roadmap, etapas 0 e 1 ([`roadmap_decisoes.md`](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/roadmap_decisoes.md)) e o diagnóstico do laboratório

## Contexto

O enunciado pede o impacto real de cada problema, "de preferência mostrado numa consulta no
lote 1". O legado foi escrito para BigQuery; o projeto roda em DuckDB.

## Decisão

Adaptar o legado ao DuckDB só no dialeto (`models/legacy/`, desligado por padrão), rodá-lo no
lote 1 e dar a cada problema um número e uma consulta reproduzível.

## Motivo

"Os números nunca batem" só convence com número. A prova mais forte veio daí: o mesmo lote 1,
com as linhas em outra ordem física, dá **R$ 612.319,35** ou **R$ 530.568,51** de "receita"
(correto: R$ 571.443,93). São R$ 81,7 mil de oscilação entre execuções, sem mudar um dado.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Listar os problemas lendo o SQL | Opinião não convence o leitor do relatório e não ordena por gravidade |

## Impactos

**Positivos.**
- Os 12 problemas têm impacto medido; a priorização ([ADR003](ADR003-priorizar-pelo-numero-publicado.md))
  usa esses números.
- O não determinismo do legado é demonstrável por script, não por argumento.

**Negativos e riscos.**
- A cópia no DuckDB pode não reproduzir o BigQuery em tudo. No BigQuery o `row_number` sem
  desempate é não determinístico de verdade (depende dos slots); o DuckDB só o reproduz quando
  a ordem física muda, que é o que o script de demonstração faz.
- Mantém uma segunda cópia do legado no projeto, que precisa ficar fora do build padrão.
