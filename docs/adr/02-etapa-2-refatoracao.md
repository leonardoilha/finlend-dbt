# ADR-02: Etapa 2 — Refatoração seletiva

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Entrega:** `models/`, `macros/`, `tests/`; resumo no [README](../../README.md#parte-2--refatoração-seletiva)
- **Origem no laboratório:** ADRs [0002](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0002-codestyle-academy-dbt.md), [0003](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0003-grao-e-status-atual-por-updated-at.md), [0004](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0004-receita-de-taxas-no-grao-do-repasse.md), [0005](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0005-datas-de-negocio-em-brasilia.md), [0010](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0010-historico-de-merchants.md), [0011](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0011-prefixos-de-coluna.md), [0012](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0012-historico-de-status-com-valid-from-valid-to.md), [0014](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0014-taxa-em-risco-e-repasse-de-venda-estornada.md), [0015](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0015-intermediate-utc-e-marts-em-brasilia.md), [0019](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0019-arquitetura-medalhao.md)

## O que a etapa pede

Corrigir em dbt os 3 problemas mais críticos do diagnóstico, com `dbt build` sem erro no lote 1,
testes genéricos nas chaves e colunas críticas, pelo menos um teste singular de regra de negócio
e o grão de cada modelo novo declarado na descrição. Justificar a escolha dos 3.

## Regra de decisão

> **Corrigir primeiro o que muda número publicado em silêncio e o que bloqueia as Partes 3 e 4.**
> Cada regra de negócio mora num lugar só (um modelo, uma macro) e tem um teste que a recalcula
> por outro caminho. Quando os dados não permitem decidir uma regra, o modelo **mede** a
> exposição e a deixa consultável, em vez de afirmar a regra.

Os 3 escolhidos (grão/status, fan-out de taxa e fuso, [ADR-01](01-etapa-1-diagnostico.md) D1.3)
são a base de tudo o que vem depois: as Partes 3 e 4 só fazem sentido sobre um fato com grão
correto, taxa sem duplicação e dia de Brasília. Receita e chargeback saíram corrigidos junto.

## Como foi resolvida

DAG em três camadas: staging 1:1 com a fonte, intermediate com o estado em UTC e marts com o
negócio em Brasília. 16 modelos e 132 testes; o build do lote 1 passa com 2 avisos intencionais.

| Indicador (lote 1) | Legado | Refatorado |
|---|---|---|
| Receita de taxas | R$ 29.534,43 | R$ 10.069,83 |
| TPV líquido | R$ 612 mil ou R$ 530 mil, conforme a ordem física | R$ 571.443,93, determinístico |
| Chargebacks | 0 na execução padrão | 85 |
| Vendas no dia certo | 79,1% (1.460 de 6.973 no dia seguinte) | 100% |

## Mapa de decisões

```mermaid
flowchart TD
    S{"Qual é o status atual<br/>de uma transação?"} -->|"última linha que chegou<br/>(_ingested_at)"| X1["erra 212 transações"]
    S -->|"evento mais recente<br/>(updated_at + precedência)"| OK1["D2.1"]
    H{"Qual era o status<br/>na data X?"} -->|"snapshot do dbt"| X2["usa horário de ingestão"]
    H -->|"fechar só a última linha"| X3["153 eventos fora de ordem"]
    H -->|"valid_from / valid_to,<br/>recalcula a transação"| OK2["D2.2"]
    R{"Onde mora a taxa?"} -->|"em cada transação<br/>(join com o repasse)"| X4["2,93x a receita real"]
    R -->|"rateio por valor"| X5["número inventado"]
    R -->|"no repasse + ponte"| OK3["D2.3"]
    E{"Venda desfeita<br/>e repassada?"} -->|"descontar a taxa da receita"| X6["afirma regra sem dado"]
    E -->|"flag + taxa em risco<br/>(115 casos, R$ 662,91)"| OK4["D2.4"]
    T{"Qual é o dia?"} -->|"date() em UTC"| X7["20,9% no dia errado"]
    T -->|"offset fixo -3h"| X8["frágil, sem intenção"]
    T -->|"macro com fuso"| OK5["D2.5"]
    C{"Onde ficam UTC<br/>e Brasília?"} -->|"as duas no fato"| X9["40 colunas, consumidor confunde"]
    C -->|"UTC na prata,<br/>Brasília nos marts"| OK6["D2.6: medalhão,<br/>checado na CI"]
    class OK1,OK2,OK3,OK4,OK5,OK6 escolhida
    class X1,X2,X3,X4,X5,X6,X7,X8,X9 descartada
    classDef escolhida fill:#d4edda,stroke:#2e7d32,color:#1b5e20
    classDef descartada fill:#fde2e1,stroke:#c62828,color:#b71c1c
```

Verde: escolha (com a decisão deste ADR). Vermelho: alternativa descartada, com o número que a descartou.

## Decisões

### D2.1 — Uma linha por transação; status atual pelo evento mais recente

**Escolha.** `fct_transactions` tem uma linha por transação (sem as de teste). Status atual =
`arg_max(status, (updated_at, precedência))`, com precedência
`authorized < captured/failed < refunded < chargeback` (macro `status_rank`). O momento de cada
status vira coluna. A deduplicação acontece na dobra dos eventos, não no staging.

| Descartada | Por quê |
|---|---|
| Última linha que chegou (`row_number` por `_ingested_at desc`) | Erra **212** transações (126 capturadas e 86 falhas ficariam `authorized`). Foi a primeira proposta da IA |
| Dedup no staging | O incremental teria de reler o histórico inteiro ou deduplicar duas vezes |
| Tabela de eventos como fato principal | Correta, mas toda pergunta viraria um dedup no agente |

**Teste:** `assert_current_status_follows_event_time` recalcula o status por `row_number` sobre a
fonte e compara transação a transação. Origem: lab 0003.

### D2.2 — Histórico de status com `valid_from` / `valid_to`

**Escolha.** `fct_transaction_status_history`: uma linha por (transação, status, início), intervalo
meio aberto `[valid_from, valid_to)`, `valid_to` nulo e `is_current` na linha atual. No
incremental, a transação com evento novo tem todas as suas linhas recalculadas.

| Descartada | Por quê |
|---|---|
| Snapshot do dbt | Grava quando o dbt viu, não quando aconteceu; com 15 min, duas mudanças na janela viram uma |
| Fechar só a última linha aberta | Funciona para os 22 casos do lote 2, mas falha com os **153** eventos fora de ordem do lote 1 |
| `valid_to = 9999-12-31` | Esconde que a linha está aberta |
| Intervalo fechado | O instante da troca cairia em duas linhas |

Status em 01/10/2026 00:00 (Brasília): 4.596 captured, 380 failed, 244 refunded, 169 authorized
e 54 chargeback, igual à conta direto no raw. Mediana de 2h46 autorizada. Origem: lab 0012,
pedido do Leonardo na discussão do grão.

### D2.3 — Receita da FinLend = taxas, no grão do repasse

**Escolha.** Receita = soma de `fee_amount` dos repasses, reconhecida na `settlement_date`, paga
ou não (`is_paid` filtra). `fct_settlements` é a única fonte de taxas; a ligação transação →
repasse é uma ponte (`stg_settlement_transactions`) com join por igualdade. O antigo
`revenue_impact` virou `net_tpv`, com `llm_hint` dizendo que não é receita.

| Descartada | Por quê |
|---|---|
| Taxa em cada transação (legado) | 1.947 repasses cobrem mais de uma transação (até 8): **2,93x** a receita real |
| Ratear a taxa pelo valor | Inventa um número que a fonte não tem |
| `in unnest()` + `distinct` | Cross join no BigQuery; o `distinct` em valor some com dois repasses de mesma taxa |
| Reconhecer em `paid_at` | `paid_at` é o pagamento ao merchant; deixaria de fora 19 repasses agendados |

**Testes:** `assert_fees_not_fanned_out` (fonte = fato = resumo) e
`assert_settlement_amounts_balance` (bruto − taxa = líquido). Origem: lab 0004.

### D2.4 — Taxa em risco e repasse de venda já desfeita

**Contexto.** Das 426 transações repassadas que hoje estão estornadas ou contestadas, **300**
foram desfeitas depois do repasse (taxa já retida) e **115** antes, mas repassadas assim mesmo
pelo valor cheio (**R$ 9.089,78**; 114 são crédito, que repassa em D+30). Os dados não dizem se a
taxa é devolvida nem se o repasse a mais é compensado.

**Escolha.** A receita não muda. `fee_at_risk_brl` estima a exposição (parte proporcional da taxa,
**R$ 662,91**, 6,6% da receita), as flags `is_reversed_before/after_settlement` marcam os casos e
o teste `warn_settlement_of_reversed_transactions` lista os 115.

| Descartada | Por quê |
|---|---|
| Descontar a taxa em risco da receita | Afirma uma regra que nenhum dado confirma |
| Só registrar no README | O risco não fica consultável pelo CFO nem pelo agente |
| Teste com severidade `error` | Travaria a execução de 15 min por algo que o modelo não corrige |
| Receita estimada para vendas ainda não repassadas | Um segundo número de "receita" competindo com o oficial |

Origem: lab 0014, pedido do Leonardo para medir em vez de deixar a pergunta aberta.

### D2.5 — Dia de negócio em America/Sao_Paulo

**Escolha.** Conversão no dbt, por macro com `adapter.dispatch` (`to_business_tz`,
`to_business_date`); o fuso é a var `business_timezone`.

| Descartada | Por quê |
|---|---|
| Converter no BI ou no agente | Cada consumidor cortaria o dia de um jeito |
| Offset fixo de −3h | Funciona hoje, mas quebra se a regra de horário de verão voltar e não diz a intenção |

**Número:** 1.460 de 6.973 vendas capturadas (20,9%) caíam no dia seguinte. Origem: lab 0005.

### D2.6 — Camadas: UTC na intermediate, Brasília nos marts (medalhão)

**Escolha.** staging (bronze) lê só sources; intermediate (prata) guarda as entidades e o estado
dos incrementais em UTC; marts (ouro) leem só da prata ou de outro mart e não têm coluna `*_utc`.
`scripts/checar_camadas.py` confere a regra no `manifest.json` na CI.

| Descartada | Por quê |
|---|---|
| UTC e Brasília lado a lado no fato (primeira versão, 40 colunas) | Quem lê o fato fora da camada semântica pode cortar o dia em UTC. O fato ficou com 34 |
| Fato em UTC com view em Brasília | A tabela oficial no fuso errado; partição do BigQuery não seria a data local |
| Fato como `table` sobre a int | No BigQuery reescreveria o fato inteiro a cada 15 min |
| Renomear pastas para bronze/silver/gold | Muda schemas e seletores; as tags dão o mesmo seletor |
| int de passagem como `ephemeral` | Não dá para consultar a prata ao investigar um número |

`merchant_summary` lê de marts (ouro → ouro) para não duplicar as regras de receita e TPV.
Origem: lab 0015 e 0019, as duas propostas pelo Leonardo.

### D2.7 — Merchants como SCD 1

**Escolha.** `dim_merchants` com o estado atual; o fato guarda só `merchant_id`.

| Descartada | Por quê |
|---|---|
| Nome no fato | Quebraria a invariante da Parte 4: **1.141** linhas divergentes depois da troca de nome de 3 merchants |
| Agrupar por nome (legado) | Divide o merchant quando o nome muda |
| SCD 2 reconstruído dos lotes | A fonte não guarda histórico; a data da troca seria inventada |

Snapshot SCD 2 fica como próximo passo. Origem: lab 0010.

### D2.8 — Estilo de código e nomes de coluna

**Escolha.** Formatação e estrutura do
[academy-dbt](https://github.com/leonardoilha-indicium/academy-dbt) (CTEs com vírgula à
esquerda, `final` no fim, um `.yml` por modelo, `data_tests`). Nomes com o tipo no **sufixo**
(`_id`, `_cents`, `_brl`, `_utc`, `_brt`, `is_`).

| Descartada | Por quê |
|---|---|
| Prefixos de tipo (`vl_`, `nk_`, `sk_`) | Renomearia todas as colunas, métricas e resultados já conferidos, sem ganho para o desafio |
| Surrogate keys em hash | As chaves naturais já são únicas e estáveis |

Origem: lab 0002 e 0011, escolha do Leonardo.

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
