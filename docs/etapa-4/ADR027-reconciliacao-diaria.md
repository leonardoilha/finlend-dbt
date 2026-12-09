# ADR027: Reconciliação diária, com full refresh só da cadeia que divergir

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [4. Near real time](README.md)
- **Implementação:** [`tests/reconciliation/`](../../tests/reconciliation/), [`scripts/reconciliar.py`](../../scripts/reconciliar.py), [`scripts/demonstrar_reconciliacao.py`](../../scripts/demonstrar_reconciliacao.py)
- **Origem no laboratório:** [0016](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0016-reconciliacao-diaria-do-incremental.md), proposta do Leonardo (teste + full refresh condicional)

## Contexto

Só perde dado uma linha com `_ingested_at` **anterior** à marca d'água − 3h (backfill que grava
o horário original, por exemplo). O enunciado pergunta o que acontece com ela.

## Decisão

Testes em `tests/reconciliation/` (severidade `warn`) recalculam o estado direto do staging,
sem marca d'água e com implementação independente (`row_number` em vez de `arg_max`), e
comparam com o que os incrementais salvaram. Se acusarem, `scripts/reconciliar.py` faz full
refresh **só da cadeia afetada** e confere que zerou. Cadência diária.

## Motivo

Corrige em até 24h e só paga o rebuild quando há erro. A prova: `demonstrar_reconciliacao.py`
injeta um estorno 5h antes da marca d'água, os testes acusam 1 divergência cada, a correção
leva a T000001 de `captured` a `refunded` e a reconciliação volta a 0.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Full refresh semanal às cegas (primeira versão, lab 0008) | Paga o rebuild sem erro e deixa o número errado até 7 dias |
| Full refresh diário às cegas | ~156 GB por dia só na cadeia de estado (estimativa) e trava a execução de 15 min durante o rebuild |
| Lookback de 24h | Lê 8x mais a cada 15 min e ainda não cobre backfill de dias atrás |
| Teste com severidade `error` na execução de 15 min | Pararia o pipeline; o certo é corrigir e alertar só se a correção falhar |

## Impactos

**Positivos.**
- Linha perdida é acusada e corrigida em até 24h, com prova automatizada na CI.
- A reconciliação usa implementação independente, então também pega erro de lógica do
  incremental, não só dado atrasado.

**Negativos e riscos.**
- Até 24h com o número errado no caso raro de backfill antigo.
- Custo estimado, sem medição: os 4 testes leem a fonte, a prata e o ouro inteiros, ~313 GB
  por dia, ~US$ 53/mês com 180 dias de histórico; o full refresh da cadeia, quando acusa, custa
  ~156 GB (~US$ 0,90) por vez ([`IMPACTO_E_ROI.md`](../../IMPACTO_E_ROI.md)). A primeira
  estimativa (~66 GB, ~US$ 12/mês) contava menos tabelas.
- Depende de que eventos nunca sejam apagados do raw.
