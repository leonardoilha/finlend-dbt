# ADR001: Perfilar os dados antes de ler o código legado

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [1. Diagnóstico](README.md)
- **Origem no laboratório:** roadmap, etapas 0 e 1 ([`roadmap_decisoes.md`](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/roadmap_decisoes.md))

## Contexto

O diagnóstico podia começar pelo SQL legado (o que o enunciado entrega primeiro) ou pelos
parquets do lote 1 e do lote 2. O enunciado descreve o negócio, mas não lista as armadilhas
dos dados.

## Decisão

Perfilar os parquets antes de abrir o SQL legado: duplicatas, ordem de chegada, chaves, datas
e o que muda entre os lotes.

## Motivo

As armadilhas que mudam número não estão no enunciado nem no código; só aparecem nos dados.
O perfil achou, no lote 1, **156** reentregas exatas de evento, **212** transações em que a
última linha que chegou não é o último evento e **17** repasses que chegam antes da
transação; no lote 2, **3** merchants renomeados. Cada um virou decisão nas etapas 2 e 4.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Ler o legado e corrigir o que parece errado | As armadilhas dos dados ficam invisíveis: o SQL parece razoável até ser rodado contra eventos fora de ordem e reentregas |

## Impactos

**Positivos.**
- As decisões das etapas 2 e 4 partem de casos reais e contados (status atual em
  [ADR005](../etapa-2/ADR005-grao-e-status-atual.md), repasse antes da venda e lote 2 em
  [ADR024](../etapa-4/ADR024-merge-com-dobra-idempotente.md), merchants em
  [ADR011](../etapa-2/ADR011-merchants-scd1.md)).
- Os mesmos números viram casos de teste.

**Negativos e riscos.**
- Mais tempo antes da primeira correção em código.
- O perfil só enxerga o que os dois lotes trazem; um padrão que não aparece neles
  (por exemplo, dois status com o mesmo `updated_at`) fica como suposição.
