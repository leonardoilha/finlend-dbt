# ADR003: Priorizar os problemas pelo dano a um número publicado

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [1. Diagnóstico](README.md)
- **Implementação:** [`docs/diagnostico.md`](../diagnostico.md)
- **Origem no laboratório:** roadmap, etapas 0 e 1 ([`roadmap_decisoes.md`](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/roadmap_decisoes.md))

## Contexto

O diagnóstico achou 12 problemas. A Parte 2 pede para corrigir só os 3 mais críticos e
justificar a escolha; o enunciado quer "leitura crítica e priorização".

## Decisão

Ordenar pela gravidade no número publicado e, em empate, pelo que bloqueia outras etapas:

| Pergunta | Resposta | Problemas |
|---|---|---|
| Muda número publicado em silêncio e outros dependem dele? | Top 3 da Parte 2 | 1 grão/status (R$ 81,7 mil de oscilação), 2 fan-out de taxa (2,93x), 3 fuso (20,9% das vendas no dia errado) |
| Muda número, mas sai do mesmo fato? | Corrigido junto | 4 definição de receita, 5 taxa de chargeback (0 no legado, 85 de verdade) |
| Custa caro, mas não engana ninguém? | Fora do top 3, resolvido pela Parte 4 | 6 custo |
| Higiene e confiabilidade | Corrigido onde foi barato | 7 a 12 |

Resultado: 2 críticos, 4 altos, 4 médios e 2 baixos.

## Motivo

Um erro que quebra o build é visto na hora; um número errado é publicado e ninguém percebe. É o
que o leitor do relatório sente. O critério de desempate garante que as Partes 3 e 4 sejam
construídas sobre um fato com grão correto, taxa sem duplicação e dia de Brasília.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Ordem em que os problemas aparecem no código | Não diz nada sobre o dano |
| Gravidade técnica (o que quebra, o que é mais feio) | Põe na frente o que já é visível e deixa para trás o número errado publicado em silêncio |

## Impactos

**Positivos.**
- A escolha dos 3 da Parte 2 fica justificada por número, e receita e chargeback saem
  corrigidos junto, sem custo extra.
- As etapas seguintes não precisam refazer o fato.

**Negativos e riscos.**
- Custo (problema 6) fica fora do top 3, embora seja a queixa que motivou o projeto; é tratado
  pela Parte 4 e pelo extra ([ADR033](../etapa-6/ADR033-extra-custo.md)).
- Problemas de higiene (7 a 12) só são corrigidos onde é barato.
