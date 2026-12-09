# Etapa 2: Refatoração seletiva

- **Entrega:** `models/`, `macros/`, `tests/`; resumo no [README](../../README.md#parte-2--refatoração-seletiva)

## O que a etapa pede

Corrigir em dbt os 3 problemas mais críticos do diagnóstico, com `dbt build` sem erro no lote 1,
testes genéricos nas chaves e colunas críticas, pelo menos um teste singular de regra de negócio
e o grão de cada modelo novo declarado na descrição. Justificar a escolha dos 3.

## Regra de decisão

> **Corrigir primeiro o que muda número publicado em silêncio e o que bloqueia as Partes 3 e 4.**
> Cada regra de negócio mora num lugar só (um modelo, uma macro) e tem um teste que a recalcula
> por outro caminho. Quando os dados não permitem decidir uma regra, o modelo **mede** a
> exposição e a deixa consultável, em vez de afirmar a regra.

Os 3 escolhidos (grão/status, fan-out de taxa e fuso,
[ADR003](../etapa-1/ADR003-priorizar-pelo-numero-publicado.md)) são a base de tudo o que vem
depois: as Partes 3 e 4 só fazem sentido sobre um fato com grão correto, taxa sem duplicação e
dia de Brasília. Receita e chargeback saíram corrigidos junto.

## Como foi resolvida

DAG em três camadas: staging 1:1 com a fonte, intermediate com o estado em UTC e marts com o
negócio em Brasília. 16 modelos e 132 testes; o build do lote 1 passa com 2 avisos intencionais.

| Indicador (lote 1) | Legado | Refatorado |
|---|---|---|
| Receita de taxas | R$ 29.534,43 | R$ 10.069,83 |
| TPV líquido | R$ 612 mil ou R$ 530 mil, conforme a ordem física | R$ 571.443,93, determinístico |
| Chargebacks | 0 na execução padrão | 85 |
| Vendas no dia certo | 79,1% (1.460 de 6.973 no dia seguinte) | 100% |

## Decisões

| ADR | Decisão |
|---|---|
| [ADR005](ADR005-grao-e-status-atual.md) | Uma linha por transação, com status atual pelo evento mais recente |
| [ADR006](ADR006-historico-de-status-valid-from-valid-to.md) | Histórico de status com intervalos `valid_from` / `valid_to` |
| [ADR007](ADR007-receita-taxas-no-grao-do-repasse.md) | Receita da FinLend = taxas, no grão do repasse |
| [ADR008](ADR008-taxa-em-risco.md) | Medir a taxa em risco sem mudar a receita |
| [ADR009](ADR009-dia-de-negocio-em-brasilia.md) | Dia de negócio em America/Sao_Paulo, convertido no dbt |
| [ADR010](ADR010-arquitetura-medalhao.md) | Camadas medalhão, com UTC na intermediate e Brasília nos marts |
| [ADR011](ADR011-merchants-scd1.md) | Merchants como SCD 1 |
| [ADR012](ADR012-estilo-academy-dbt.md) | Estilo de código do academy-dbt |
| [ADR013](ADR013-nomes-de-coluna-com-sufixo.md) | Nomes de coluna com o tipo no sufixo, sem prefixos |

## Mapa de decisões

```mermaid
flowchart TD
    S{"Qual é o status atual<br/>de uma transação?"} -->|"última linha que chegou<br/>(_ingested_at)"| X1["erra 212 transações"]
    S -->|"evento mais recente<br/>(updated_at + precedência)"| OK1["ADR005"]
    H{"Qual era o status<br/>na data X?"} -->|"snapshot do dbt"| X2["usa horário de ingestão"]
    H -->|"fechar só a última linha"| X3["153 eventos fora de ordem"]
    H -->|"valid_from / valid_to,<br/>recalcula a transação"| OK2["ADR006"]
    R{"Onde mora a taxa?"} -->|"em cada transação<br/>(join com o repasse)"| X4["2,93x a receita real"]
    R -->|"rateio por valor"| X5["número inventado"]
    R -->|"no repasse + ponte"| OK3["ADR007"]
    E{"Venda desfeita<br/>e repassada?"} -->|"descontar a taxa da receita"| X6["afirma regra sem dado"]
    E -->|"flag + taxa em risco<br/>(115 casos, R$ 662,91)"| OK4["ADR008"]
    T{"Qual é o dia?"} -->|"date() em UTC"| X7["20,9% no dia errado"]
    T -->|"offset fixo -3h"| X8["frágil, sem intenção"]
    T -->|"macro com fuso"| OK5["ADR009"]
    C{"Onde ficam UTC<br/>e Brasília?"} -->|"as duas no fato"| X9["40 colunas, consumidor confunde"]
    C -->|"UTC na prata,<br/>Brasília nos marts"| OK6["ADR010: medalhão,<br/>checado na CI"]
    class OK1,OK2,OK3,OK4,OK5,OK6 escolhida
    class X1,X2,X3,X4,X5,X6,X7,X8,X9 descartada
    classDef escolhida fill:#d4edda,stroke:#2e7d32,color:#1b5e20
    classDef descartada fill:#fde2e1,stroke:#c62828,color:#b71c1c
```

Verde: escolha (com o ADR). Vermelho: alternativa descartada, com o número que a descartou.

## Critério de sucesso (verificado em 2026-12-07)

- `dbt build` no lote 1: 16 modelos e 132 testes, 0 erros, 2 avisos intencionais (17 repasses que
  chegam antes da transação; 115 vendas desfeitas e repassadas).
- Status recalculado sem divergência; taxas fonte = fato = resumo; `checar_camadas.py` sem violação.

## Suposições

- `updated_at` é o relógio do evento (vem do adquirente). Nos lotes não há dois status diferentes
  com o mesmo `updated_at`.
- A taxa é reconhecida na `settlement_date`, e `settlement_date` já é data de Brasília (é `DATE`).
- Estorno depois do repasse não devolve taxa; a taxa do repasse é proporcional ao valor das vendas.
- Estorno parcial é tratado como integral (a fonte não traz valor de estorno).
