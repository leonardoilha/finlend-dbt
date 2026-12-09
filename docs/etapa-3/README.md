# Etapa 3: Camada semântica para o agente de IA

- **Entrega:** [`semantic/`](../../semantic/), [`SEMANTIC_NOTES.md`](../../SEMANTIC_NOTES.md), [`resultados/`](../../resultados/), [`scripts/perguntas_semanticas.sh`](../../scripts/perguntas_semanticas.sh), `meta` nos `.yml` dos marts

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

## Decisões

| ADR | Decisão |
|---|---|
| [ADR014](ADR014-metricflow.md) | Camada semântica em MetricFlow, dentro do projeto dbt |
| [ADR015](ADR015-volume-capturadas-alguma-vez.md) | "Volume" e "transacionou" = transações capturadas alguma vez |
| [ADR016](ADR016-faturamento-e-taxa.md) | "Faturou" = receita de taxas da FinLend, não TPV |
| [ADR017](ADR017-estornos-pelo-momento-do-estorno.md) | Estornos de um período contados pelo momento do estorno |
| [ADR018](ADR018-clientes-unicos-nao-aditivos.md) | Clientes únicos como contagem distinta não aditiva |
| [ADR019](ADR019-chargeback-oficial-por-evento.md) | Taxa de chargeback oficial por evento, coorte como secundária |
| [ADR020](ADR020-relogio-de-referencia.md) | "Agora" = maior `_ingested_at`, materializado em `rpt_reference_dates` |
| [ADR021](ADR021-periodos-relativos-de-calendario.md) | Períodos relativos pelo calendário |
| [ADR022](ADR022-corte-de-2-sobre-o-resultado.md) | Aplicar o corte de 2% sobre o resultado, não no filtro de métrica |
| [ADR023](ADR023-ordenacao-com-desempate.md) | Ordenação com desempate por merchant |

## Mapa de decisões

```mermaid
flowchart TD
    F{"Ferramenta"} -->|"Cube"| X1["precisa de servidor;<br/>reprodução mais difícil"]
    F -->|"MetricFlow no projeto dbt"| OK1["ADR014"]
    V{"O que é volume?"} -->|"só as hoje captured"| X2["some venda estornada"]
    V -->|"capturadas alguma vez"| OK2["ADR015"]
    C{"Taxa de chargeback:<br/>qual período?"} -->|"só coorte"| X3["subestima o período corrente<br/>(2 contra 6 merchants acima de 2%)"]
    C -->|"as duas, agente pergunta"| X4["não decide;<br/>resposta longa a cada consulta"]
    C -->|"evento oficial,<br/>coorte secundária"| OK3["ADR019"]
    N{"O que é agora?"} -->|"current_date"| X5["não reproduzível,<br/>contradiz o enunciado"]
    N -->|"max(_ingested_at) em Brasília,<br/>rpt_reference_dates"| OK4["ADR020"]
    P{"Último mês, última semana?"} -->|"últimos 30 / 7 dias"| X7["não é padrão<br/>de relatório financeiro"]
    P -->|"calendário"| OK6["ADR021"]
    G{"Corte de chargeback > 2%"} -->|"filtro de métrica<br/>do MetricFlow"| X6["ignora o intervalo,<br/>devolve merchant errado"]
    G -->|"aplicar sobre o resultado"| OK5["ADR022"]
    class OK1,OK2,OK3,OK4,OK5,OK6 escolhida
    class X1,X2,X3,X4,X5,X6,X7 descartada
    classDef escolhida fill:#d4edda,stroke:#2e7d32,color:#1b5e20
    classDef descartada fill:#fde2e1,stroke:#c62828,color:#b71c1c
```

Verde: escolha (com o ADR). Vermelho: alternativa descartada, com o número que a descartou.

## Critério de sucesso (verificado em 2026-12-07)

As 5 perguntas respondidas pela camada semântica, iguais a uma consulta independente sobre o raw;
`scripts/perguntas_semanticas.sh` reexecutado sem mudar nenhum número em `resultados/`.

## Suposições

- A régua de Risco da FinLend é a das bandeiras (2% sobre chargebacks registrados no período).
- "Volume" inclui as vendas depois estornadas.
- "Merchant X" foi exemplificado com M002.
