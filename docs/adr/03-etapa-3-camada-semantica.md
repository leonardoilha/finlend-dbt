# ADR-03: Etapa 3 — Camada semântica para o agente de IA

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Entrega:** [`semantic/`](../../semantic/), [`SEMANTIC_NOTES.md`](../../SEMANTIC_NOTES.md), [`resultados/`](../../resultados/), [`scripts/perguntas_semanticas.sh`](../../scripts/perguntas_semanticas.sh), `meta` nos `.yml` dos marts
- **Origem no laboratório:** ADRs [0005](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0005-datas-de-negocio-em-brasilia.md), [0007](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0007-camada-semantica-metricflow.md), [0017](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0017-chargeback-duas-regras-e-agente-pergunta.md) (substituído), [0020](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0020-chargeback-regra-padrao-por-evento.md)

## O que a etapa pede

Um modelo semântico (Cube ou MetricFlow) com medidas e filtros explícitos, tempo principal com
fuso, grão e joins; para as 5 perguntas, a consulta, o SQL gerado e o resultado no lote 1;
`schema.yml` com `meta` para o LLM; e um `SEMANTIC_NOTES.md` com o que responde, o que não
responde, as armadilhas e o que falta.

## Regra de decisão

> **Toda ambiguidade vira uma definição explícita dentro da métrica, com uma regra padrão
> auditável, e o agente diz qual regra usou.** O agente nunca escolhe join, filtro ou fuso.
> Nenhuma resposta é aceita sem ser conferida com SQL independente sobre o raw.

## Como foi resolvida

MetricFlow dentro do projeto dbt, sobre os marts: semantic models `transactions`, `settlements`,
`merchants` e `reference_dates` (relógio), todos os joins muitos-para-um no sentido fato →
dimensão, então não há como gerar fan-out. Todas as dimensões de tempo em Brasília.

| Pergunta (agora = 20/11/2026 11:49 em Brasília) | Resposta |
|---|---|
| 1. Volume Pix do merchant X (M002) no último mês (outubro) | 24 transações, R$ 2.120,53 |
| 2. Chargeback acima de 2% no trimestre | 6 merchants pela regra oficial (M003, M017, M020, M011, M016, M010); 2 pela coorte |
| 3. Taxas na última semana (09 a 15/11) | R$ 537,80 em 124 repasses |
| 4. Estornos hoje até agora | 3 (provisório; vai a 5 depois do lote 2) |
| 5. Clientes únicos no trimestre | 1.483; de 75 a 116 por merchant (não somar) |

## Mapa de decisões

```mermaid
flowchart TD
    F{"Ferramenta"} -->|"Cube"| X1["precisa de servidor;<br/>reprodução mais difícil"]
    F -->|"MetricFlow no projeto dbt"| OK1["D3.1"]
    V{"O que é volume?"} -->|"só as hoje captured"| X2["some venda estornada"]
    V -->|"capturadas alguma vez"| OK2["D3.2"]
    C{"Taxa de chargeback:<br/>qual período?"} -->|"só coorte"| X3["subestima o período corrente<br/>(2 contra 6 merchants acima de 2%)"]
    C -->|"as duas, agente pergunta"| X4["não decide;<br/>resposta longa a cada consulta"]
    C -->|"evento oficial,<br/>coorte secundária"| OK3["D3.3"]
    N{"O que é hoje?"} -->|"current_date"| X5["não reproduzível,<br/>contradiz o enunciado"]
    N -->|"max(_ingested_at) em Brasília,<br/>rpt_reference_dates"| OK4["D3.4"]
    G{"Corte de chargeback > 2%"} -->|"filtro de métrica<br/>do MetricFlow"| X6["ignora o intervalo,<br/>devolve merchant errado"]
    G -->|"aplicar sobre o resultado,<br/>desempate por merchant"| OK5["D3.5"]
    class OK1,OK2,OK3,OK4,OK5 escolhida
    class X1,X2,X3,X4,X5,X6 descartada
    classDef escolhida fill:#d4edda,stroke:#2e7d32,color:#1b5e20
    classDef descartada fill:#fde2e1,stroke:#c62828,color:#b71c1c
```

Verde: escolha (com a decisão deste ADR). Vermelho: alternativa descartada, com o número que a descartou.

## Decisões

### D3.1 — MetricFlow, e não Cube

| Escolha | Descartadas | Por quê |
|---|---|---|
| MetricFlow no próprio projeto dbt, rodando no DuckDB | Cube; views SQL "amigáveis" | Sem servidor, `mf query --explain` mostra o SQL e o avaliador reproduz tudo com um script. Cube seria a escolha com uma API para o agente já em produção. Views são SQL livre com outro nome |

Origem: lab 0007.

### D3.2 — Definições de métrica

| Termo | Definição | Alternativa descartada | Por quê |
|---|---|---|---|
| Volume / "transacionou" | Transação capturada alguma vez (`is_captured`), incluindo as depois estornadas | Só as hoje `captured`; todas as tentativas | Uma venda estornada aconteceu; falha e autorização pendente não são venda |
| "Faturou" | `fee_revenue_brl` dos repasses ([ADR-02](02-etapa-2-refatoracao.md) D2.3) | TPV | O enunciado diz que a taxa é retida pela FinLend |
| Estornos de "hoje" | Pelo tempo do estorno, `refunded_at_brt` | `created_at_brt` | "Estornadas hoje" é o estorno de hoje, não a venda de hoje |
| Clientes únicos | `count distinct` com aviso de que não soma entre merchants | Somar por merchant | Por merchant dá de 75 a 116; a soma passaria do total de 1.483 |

Origem: lab 0007.

### D3.3 — Taxa de chargeback oficial por evento, coorte como secundária

**Escolha.** `chargeback_rate` = chargebacks **registrados** no período (vendas de qualquer data)
÷ vendas capturadas no período. `chargeback_rate_by_cohort` = chargebacks das vendas do período ÷
vendas do período. O agente responde com a oficial, diz que é a régua das bandeiras e mostra a
coorte em uma linha.

| Merchant (trimestre) | Evento | Coorte |
|---|---|---|
| M003 Farmácia Vida | 6,80% (7 de 103) | 0% |
| M017 Hortifruti Verde | 4,85% (5 de 103) | 2,91% |
| M020 Brinquedos Ludo | 3,95% (3 de 76) | 1,32% |
| M011 Eletro Mais | 3,85% (4 de 104) | 2,88% |
| M016 Sapataria Passo | 3,42% (4 de 117) | 1,71% |
| M010 Academia Forma | 2,97% (3 de 101) | 0,99% |
| **Acima de 2%** | **6** | **2** |

Dos 31 chargebacks registrados no trimestre, só 13 são de vendas do próprio trimestre.

| Descartada | Por quê |
|---|---|
| Só coorte (primeira versão, lab 0007) | A coorte do período corrente sai viciada para baixo: as vendas de novembro ainda não tiveram tempo de virar chargeback |
| As duas regras, e o agente pergunta qual usar a cada consulta (lab 0017) | Resposta longa toda vez e a decisão fica sem dono. Na revisão como avaliador, pareceu falta de decisão |
| Evento com vendas do mês anterior no denominador (Mastercard) | Reproduz só uma bandeira; vira métrica derivada se Risco pedir |
| Média das taxas por merchant | Dá peso igual a merchant pequeno; a definição financeira é ratio de somas |

Por que evento: é como Visa e Mastercard medem o lojista, e a multa recai sobre a credenciadora.
Para Risco, "acima de 2%" quer dizer "vai dar problema com a bandeira". Origem: lab 0007 → 0017
→ 0020; as duas trocas foram decisões do Leonardo.

### D3.4 — "Agora" e períodos relativos

**Escolha.** "Agora" = maior `_ingested_at` de `raw.transactions`, em Brasília, materializado em
`rpt_reference_dates` com os limites de semana, mês e trimestre. É o passo 0 do agente. Leituras:
último mês = mês-calendário anterior; última semana = segunda a domingo da semana anterior
(confirmado pelo Leonardo); este trimestre = do início do trimestre até agora.

| Descartada | Por quê |
|---|---|
| `current_date` | Contradiz o enunciado e torna as respostas não reproduzíveis |
| Últimos 30 / 7 dias | Não é o padrão de relatório financeiro; o agente cita essa leitura como alternativa (regra 13 do SEMANTIC_NOTES) |

Origem: lab 0005.

### D3.5 — Corte de 2% sobre o resultado e saída reproduzível

| Escolha | Descartada | Por quê |
|---|---|---|
| Pedir a métrica por merchant no trimestre e aplicar o corte sobre as 20 linhas | Filtro de métrica do MetricFlow (`--where "{{ Metric('chargeback_rate', ...) }} > 0.02"`) | Rodou sem erro e devolveu um merchant errado: calcula a métrica sobre a história inteira, ignorando o intervalo. Só apareceu na conferência com SQL independente (armadilha 6 do SEMANTIC_NOTES) |
| Desempate por merchant (`--order -chargeback_rate,merchant`) | Ordenar só pela taxa | Empates mudavam a ordem a cada execução |

Origem: lab 0007.

## Critério de sucesso (verificado em 2026-12-07)

As 5 perguntas respondidas pela camada semântica, iguais a uma consulta independente sobre o raw;
`scripts/perguntas_semanticas.sh` reexecutado sem mudar nenhum número em `resultados/`.

## Suposições

- A régua de Risco da FinLend é a das bandeiras (2% sobre chargebacks registrados no período).
- "Volume" inclui as vendas depois estornadas.
- "Merchant X" foi exemplificado com M002.
