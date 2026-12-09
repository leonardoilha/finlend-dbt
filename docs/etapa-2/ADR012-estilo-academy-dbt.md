# ADR012: Estilo de código do academy-dbt

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [2. Refatoração seletiva](README.md)
- **Origem no laboratório:** [0002](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0002-codestyle-academy-dbt.md), escolha do Leonardo

## Contexto

A primeira versão do código tinha um estilo próprio. O Leonardo já usa o padrão do
[academy-dbt](https://github.com/leonardoilha-indicium/academy-dbt).

## Decisão

Seguir a formatação e a estrutura do academy-dbt: CTEs com vírgula à esquerda, `final` no
fim, um `.yml` por modelo e `data_tests`. `models/legacy/` e `legacy/` não são reformatados.

## Motivo

É um padrão conhecido e documentado, que o Leonardo já usa e sabe revisar. O legado fica como
veio para servir de comparação.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Manter o estilo próprio da primeira versão | Sem referência externa; cada revisão discutiria formatação |

## Impactos

**Positivos.**
- Código uniforme e revisável; um `.yml` por modelo deixa grão e testes junto do modelo.

**Negativos e riscos.**
- Mais arquivos `.yml` do que um `schema.yml` por pasta.
- Exige disciplina em cada mudança (não há lint automático de estilo na CI).
