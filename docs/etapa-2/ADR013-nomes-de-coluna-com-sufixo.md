# ADR013: Nomes de coluna com o tipo no sufixo, sem prefixos

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [2. Refatoração seletiva](README.md)
- **Origem no laboratório:** [0011](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0011-prefixos-de-coluna.md), escolha do Leonardo

## Contexto

O academy-dbt ([ADR012](ADR012-estilo-academy-dbt.md)) também propõe prefixos de tipo nas
colunas (`vl_`, `nk_`, `sk_`). Quando a decisão foi tomada, colunas, métricas e resultados
já estavam conferidos com os nomes atuais.

## Decisão

Nomes com o tipo no **sufixo**: `_id`, `_cents`, `_brl`, `_utc`, `_brt`, e `is_` para
booleanos. Sem prefixos de tipo e sem surrogate keys em hash: as chaves são as naturais.

## Motivo

O sufixo já diz a unidade e o fuso, que é o que evita erro (`_cents` contra `_brl`,
`_utc` contra `_brt`). Os prefixos renomeariam todas as colunas, métricas e resultados já
conferidos, sem ganho para o desafio. As chaves naturais já são únicas e estáveis.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Prefixos de tipo (`vl_`, `nk_`, `sk_`) | Retrabalho em todas as colunas e métricas, sem ganho para o desafio |
| Surrogate keys em hash | As chaves naturais já são únicas e estáveis |

## Impactos

**Positivos.**
- A unidade e o fuso ficam visíveis no nome; a regra de camadas usa o sufixo `_utc` para
  checar os marts ([ADR010](ADR010-arquitetura-medalhao.md)).

**Negativos e riscos.**
- Diverge em parte do padrão do academy-dbt; quem vier de lá estranha a falta de prefixos.
- Sem surrogate key, uma mudança de chave na fonte afetaria todos os joins.
