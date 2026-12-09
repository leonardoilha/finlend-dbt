# ADR019: Taxa de chargeback oficial por evento, coorte como secundária

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [3. Camada semântica](README.md)
- **Implementação:** métricas `chargeback_rate` e `chargeback_rate_by_cohort` ([`semantic/metrics.yml`](../../semantic/metrics.yml))
- **Origem no laboratório:** [0007](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0007-camada-semantica-metricflow.md) → [0017](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0017-chargeback-duas-regras-e-agente-pergunta.md) (substituído) → [0020](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0020-chargeback-regra-padrao-por-evento.md); as duas trocas foram decisões do Leonardo

## Contexto

A pergunta 2 pede os merchants com taxa de chargeback acima de 2% no trimestre. O período pode
ser aplicado ao registro do chargeback (evento) ou à venda que o originou (coorte). Dos 31
chargebacks registrados no trimestre, só 13 são de vendas do próprio trimestre.

## Decisão

`chargeback_rate` (oficial) = chargebacks **registrados** no período (vendas de qualquer data)
÷ vendas capturadas no período. `chargeback_rate_by_cohort` (secundária) = chargebacks das
vendas do período ÷ vendas do período. O agente responde com a oficial, diz que é a régua das
bandeiras e mostra a coorte em uma linha.

| Merchant (trimestre) | Evento | Coorte |
|---|---|---|
| M003 Farmácia Vida | 6,80% (7 de 103) | 0% |
| M017 Hortifruti Verde | 4,85% (5 de 103) | 2,91% |
| M020 Brinquedos Ludo | 3,95% (3 de 76) | 1,32% |
| M011 Eletro Mais | 3,85% (4 de 104) | 2,88% |
| M016 Sapataria Passo | 3,42% (4 de 117) | 1,71% |
| M010 Academia Forma | 2,97% (3 de 101) | 0,99% |
| **Acima de 2%** | **6** | **2** |

## Motivo

É como Visa e Mastercard medem o lojista, e a multa recai sobre a credenciadora. Para Risco,
"acima de 2%" quer dizer "vai dar problema com a bandeira". A coorte do período corrente sai
viciada para baixo, porque as vendas recentes ainda não tiveram tempo de virar chargeback.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Só coorte (primeira versão, lab 0007) | Subestima o período corrente: 2 merchants acima de 2% contra 6 |
| As duas regras, e o agente pergunta qual usar a cada consulta (lab 0017) | Resposta longa toda vez e a decisão fica sem dono. Na revisão como avaliador, pareceu falta de decisão |
| Evento com vendas do mês anterior no denominador (Mastercard) | Reproduz só uma bandeira; vira métrica derivada se Risco pedir |
| Média das taxas por merchant | Dá peso igual a merchant pequeno; a definição financeira é razão de somas |

## Impactos

**Positivos.**
- Uma resposta padrão alinhada à régua que gera multa; a coorte continua disponível para
  análise de qualidade das vendas.

**Negativos e riscos.**
- Numerador e denominador vêm de populações diferentes: um merchant com poucas vendas no
  período e chargebacks antigos pode passar de 2% (M003: 6,80% por evento, 0% por coorte).
- Suposição: a régua de Risco da FinLend é a das bandeiras. Se não for, troca-se a métrica
  padrão.
- Com ~100 vendas por merchant no trimestre, um chargeback a mais muda a taxa em ~1 ponto; a
  classificação perto de 2% é instável.
