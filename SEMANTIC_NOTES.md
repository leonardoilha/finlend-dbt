# SEMANTIC_NOTES — cérebro do repositório para o agente de IA

Este arquivo é o que o agente de IA precisa saber **antes** de consultar os dados: que tabelas
existem, como se ligam, quais regras de negócio valem, o que cada termo quer dizer, que erros
evitar e o que o modelo não responde. Ele não traz respostas prontas: toda resposta sai de uma
consulta à camada semântica, feita na hora, com o relógio oficial.

Cada regra aponta para a decisão que a originou, no formato `ADR-0<etapa> D<etapa>.<n>`, em
[`docs/adr/`](docs/adr/README.md). Quando uma regra e um ADR parecerem divergir, vale o ADR.

- Camada semântica: **MetricFlow**, em [`semantic/`](semantic/)
  ([ADR-03 D3.1](docs/adr/03-etapa-3-camada-semantica.md#d31--metricflow-e-não-cube)).
- Arquitetura: bronze (`staging`) → prata (`intermediate`) → ouro (`marts`); o agente só lê o
  ouro, via camada semântica ([ADR-02 D2.6](docs/adr/02-etapa-2-refatoracao.md#d26--camadas-utc-na-intermediate-brasília-nos-marts-medalhão)).

## Passo 0: o relógio oficial

"Agora" **não** é o relógio do sistema. É o maior `_ingested_at` de `raw.transactions`,
convertido para Brasília ([ADR-03 D3.4](docs/adr/03-etapa-3-camada-semantica.md#d34--agora-e-períodos-relativos)). Antes de
qualquer pergunta com tempo relativo, o agente consulta `reference_dates` e só então traduz
"hoje", "última semana", "último mês" e "este trimestre" em `--start-time` e `--end-time`:

```bash
mf query --group-by reference__as_of_brt,reference__today_brt,reference__previous_week_start,reference__previous_week_end,reference__previous_month_start,reference__previous_month_end,reference__current_quarter_start
```

Toda resposta diz "dados até HH:MM (Brasília)", com o horário de `reference__as_of_brt`
([ADR-06 D6.3](docs/adr/06-etapa-6-extra-custo-e-orquestracao.md#d63--orquestração-dbt-cloud-três-jobs-e-slo-em-duas-partes)).

## 1. Mapa de tabelas

| Tabela | Grão e chave | Origem | Atualização | Para que serve | Semantic model |
|---|---|---|---|---|---|
| `fct_transactions` | uma linha por transação; `transaction_id` | `int_transactions` | incremental a cada 15 min ([ADR-04 D4.2](docs/adr/04-etapa-4-incremental-near-real-time.md#d42--janela-em-_ingested_at-com-margem-de-3-horas), [ADR-06 D6.3](docs/adr/06-etapa-6-extra-custo-e-orquestracao.md#d63--orquestração-dbt-cloud-três-jobs-e-slo-em-duas-partes)) | volume, TPV, estornos, chargebacks, clientes únicos, taxa em risco. Estado atual da transação, datas em Brasília | `transactions` |
| `fct_settlements` | uma linha por repasse; `settlement_id` | `int_settlements` | incremental ([ADR-06 D6.4](docs/adr/06-etapa-6-extra-custo-e-orquestracao.md#d64--custo-constante-com-o-histórico-marca-dágua-constante-prata-particionada-e-testes-no-diário)) | **única fonte da receita de taxas** ([ADR-02 D2.3](docs/adr/02-etapa-2-refatoracao.md#d23--receita-da-finlend--taxas-no-grão-do-repasse)) | `settlements` |
| `dim_merchants` | uma linha por merchant; `merchant_id` | `int_merchants` | tabela, a cada execução; estado atual, sem histórico ([ADR-02 D2.7](docs/adr/02-etapa-2-refatoracao.md#d27--merchants-como-scd-1)) | nome fantasia, razão social, MCC | `merchants` |
| `fct_transaction_status_history` | um intervalo de status por transação; `status_interval_id` (transação, status, `valid_from`) | `int_transaction_status_history` | incremental ([ADR-02 D2.2](docs/adr/02-etapa-2-refatoracao.md#d22--histórico-de-status-com-valid_from--valid_to)) | "qual era o status no instante X" e "quanto tempo ficou em cada status" | nenhum (só SQL) |
| `rpt_reference_dates` | uma linha; `reference_id` = 1 | `int_reference_clock` | tabela, a cada execução | relógio oficial e limites de período em Brasília ([ADR-03 D3.4](docs/adr/03-etapa-3-camada-semantica.md#d34--agora-e-períodos-relativos)) | `reference_dates` |
| `merchant_summary` | uma linha por merchant; `merchant_id` | `dim_merchants`, `fct_transactions`, `fct_settlements` (ouro → ouro, [ADR-02 D2.6](docs/adr/02-etapa-2-refatoracao.md#d26--camadas-utc-na-intermediate-brasília-nos-marts-medalhão)) | tabela, só no job diário (tag `daily`), até 24h de atraso ([ADR-06 D6.4](docs/adr/06-etapa-6-extra-custo-e-orquestracao.md#d64--custo-constante-com-o-histórico-marca-dágua-constante-prata-particionada-e-testes-no-diário)) | resumo da história inteira, sem período. Substitui o legado | nenhum |
| `metricflow_time_spine` | um dia; `date_day` | gerada | tabela | calendário do MetricFlow | (interna) |

Intermediate (uso interno, em UTC; o agente **não** lê, [ADR-02 D2.6](docs/adr/02-etapa-2-refatoracao.md#d26--camadas-utc-na-intermediate-brasília-nos-marts-medalhão)):

| Tabela | Grão | Papel |
|---|---|---|
| `int_transactions` | uma linha por transação | estado do incremental em UTC: "dobra" dos eventos de status e vínculo com o repasse ([ADR-02 D2.1](docs/adr/02-etapa-2-refatoracao.md#d21--uma-linha-por-transação-status-atual-pelo-evento-mais-recente), [ADR-04 D4.2](docs/adr/04-etapa-4-incremental-near-real-time.md#d42--janela-em-_ingested_at-com-margem-de-3-horas)) |
| `int_transaction_status_history` | um intervalo de status | intervalos `[valid_from, valid_to)` em UTC, incremental ([ADR-02 D2.2](docs/adr/02-etapa-2-refatoracao.md#d22--histórico-de-status-com-valid_from--valid_to)) |
| `int_settlements` | um repasse | repasse em UTC e centavos; incremental, particionado por `settlement_date`, deduplica as entregas novas de `stg_settlements__deliveries` ([ADR-06 D6.4](docs/adr/06-etapa-6-extra-custo-e-orquestracao.md#d64--custo-constante-com-o-histórico-marca-dágua-constante-prata-particionada-e-testes-no-diário)) |
| `int_merchants` | um merchant | cadastro em UTC |
| `int_reference_clock` | uma linha | "agora" em UTC |

Bronze: `stg_transactions__status_events` é o **log** de eventos (uma linha por entrega, com
reentregas e fora de ordem), não uma tabela de transações. `stg_settlement_transactions` é a
ponte repasse ↔ transação, uma linha por par. `stg_settlements__deliveries` é uma linha por
entrega de repasse (base do incremental); `stg_settlements` é o recálculo completo, usado em
testes e na reconciliação.

## 2. Relacionamentos e cardinalidade

```
transactions (1 por transação) ──merchant (N:1)──> merchants (1 por merchant)
      │
      └──settlement (N:1)──> settlements (1 por repasse) ──merchant (N:1)──> merchants
reference_dates (1 linha, sem join: consultada à parte)
fct_transaction_status_history (N por transação) ──transaction_id (N:1)──> fct_transactions
```

- Uma transação está em no máximo um repasse; um repasse cobre várias transações
  ([ADR-02 D2.3](docs/adr/02-etapa-2-refatoracao.md#d23--receita-da-finlend--taxas-no-grão-do-repasse)).
- `customer` é entidade estrangeira em `transactions`, sem tabela de clientes.

**Joins permitidos** (sempre muitos-para-um, fato → dimensão):

- `transactions` → `merchants` e `settlements` → `merchants`, para nome e MCC.
- `transactions` → `settlements`, para usar **dimensões** do repasse (ex.: `settlement__is_paid`)
  em métricas de transação.
- `fct_transaction_status_history` → `fct_transactions`, em SQL, para atributos da transação.

**Joins proibidos:**

- **Taxa do repasse levada para a transação** (fan-out). A taxa é do repasse inteiro; juntar
  `fct_settlements` às transações e somar `fee_amount_*` repete a taxa uma vez por transação.
  Era o erro 2 do legado. Não existe medida de taxa em `transactions`, e `settlements` não
  tem entidade `transaction`, então o MetricFlow não gera esse join
  ([ADR-02 D2.3](docs/adr/02-etapa-2-refatoracao.md#d23--receita-da-finlend--taxas-no-grão-do-repasse)).
- **Somar valores a partir do histórico de status**: uma transação tem várias linhas em
  `fct_transaction_status_history` ([ADR-02 D2.2](docs/adr/02-etapa-2-refatoracao.md#d22--histórico-de-status-com-valid_from--valid_to)).
- **Contar a partir do log** (`stg_transactions__status_events` ou `raw.transactions`): há
  cerca de duas linhas por transação, mais reentregas ([ADR-02 D2.1](docs/adr/02-etapa-2-refatoracao.md#d21--uma-linha-por-transação-status-atual-pelo-evento-mais-recente)).
- **Ler a prata (`int_*`) ou o bronze para responder ao usuário** ([ADR-02 D2.6](docs/adr/02-etapa-2-refatoracao.md#d26--camadas-utc-na-intermediate-brasília-nos-marts-medalhão)).

## 3. Regras de negócio por tabela

### `fct_transactions` / semantic model `transactions`

- Sem transações de teste. Inclui só autorizadas e falhas: "transação realizada" é
  `is_captured = true` ([ADR-02 D2.1](docs/adr/02-etapa-2-refatoracao.md#d21--uma-linha-por-transação-status-atual-pelo-evento-mais-recente)).
- `current_status` é o do evento mais recente por `updated_at` (quando aconteceu), não por
  `_ingested_at` (quando chegou), com desempate por precedência
  `authorized < captured/failed < refunded < chargeback` ([ADR-02 D2.1](docs/adr/02-etapa-2-refatoracao.md#d21--uma-linha-por-transação-status-atual-pelo-evento-mais-recente)).
- `is_captured` = capturada **alguma vez**, inclusive as depois estornadas ou contestadas. É a
  base de volume e do denominador da taxa de chargeback ([ADR-03 D3.2](docs/adr/03-etapa-3-camada-semantica.md#d32--definições-de-métrica)).
- Estorno é integral: a fonte só traz o status, não o valor estornado ([ADR-02, Suposições](docs/adr/02-etapa-2-refatoracao.md#suposições)).
- Dinheiro: `amount_cents` (inteiro) é a fonte da verdade; `amount_brl` é DECIMAL(18,2).
- Tempo principal: `created_at_brt`. Estornos agregam por `refunded_at_brt` e chargebacks
  por `chargeback_at_brt` ([ADR-02 D2.5](docs/adr/02-etapa-2-refatoracao.md#d25--dia-de-negócio-em-americasao_paulo), [ADR-03 D3.2](docs/adr/03-etapa-3-camada-semantica.md#d32--definições-de-métrica)).
- `fee_at_risk_brl` é **estimativa** da taxa sobre venda desfeita antes ou depois do repasse
  (parte proporcional ao valor), agregada pela data do repasse. Não é receita e não se
  subtrai da receita sem o financeiro ([ADR-02 D2.4](docs/adr/02-etapa-2-refatoracao.md#d24--taxa-em-risco-e-repasse-de-venda-já-desfeita)).
- `is_reversed_before_settlement`: venda desfeita antes do repasse e repassada mesmo assim.
  Sinal de conciliação, não erro ([ADR-02 D2.4](docs/adr/02-etapa-2-refatoracao.md#d24--taxa-em-risco-e-repasse-de-venda-já-desfeita)).
- O nome do merchant **não** fica no fato: vem sempre de `dim_merchants`
  ([ADR-02 D2.7](docs/adr/02-etapa-2-refatoracao.md#d27--merchants-como-scd-1)).

### `fct_settlements` / semantic model `settlements`

- Receita da FinLend = soma de `fee_amount_brl`, reconhecida na `settlement_date`, pago ou não.
  `is_paid` filtra só os pagos ([ADR-02 D2.3](docs/adr/02-etapa-2-refatoracao.md#d23--receita-da-finlend--taxas-no-grão-do-repasse)).
- `settlement_date` já é data de negócio (sem hora), assumida em Brasília.
- Receita não tem quebra por transação, meio de pagamento ou bandeira: a taxa vem por repasse.

### `dim_merchants` / semantic model `merchants`

- Estado atual (SCD tipo 1): o `trade_name` muda entre cargas (ex.: ganha o sufixo
  "Express") e relatórios históricos mostram o nome atual ([ADR-02 D2.7](docs/adr/02-etapa-2-refatoracao.md#d27--merchants-como-scd-1)).

### `fct_transaction_status_history`

- Intervalo meio aberto `[valid_from_brt, valid_to_brt)`; `valid_to_brt` nulo e
  `is_current = true` na linha atual. Status no instante X:
  `valid_from_brt <= X and (valid_to_brt > X or valid_to_brt is null)`. Para o status atual,
  prefira `fct_transactions.current_status` ([ADR-02 D2.2](docs/adr/02-etapa-2-refatoracao.md#d22--histórico-de-status-com-valid_from--valid_to)).

### `rpt_reference_dates` / semantic model `reference_dates`

- Semana de segunda a domingo; "última semana" = semana completa anterior. "Último mês" =
  mês-calendário completo anterior. "Este trimestre" = do início do trimestre até hoje
  ([ADR-03 D3.4](docs/adr/03-etapa-3-camada-semantica.md#d34--agora-e-períodos-relativos)).

### `merchant_summary`

- História inteira, sem período. Nele, taxa de chargeback por evento e por coorte coincidem.
  Para qualquer pergunta com período, use as métricas da camada semântica
  ([ADR-03 D3.3](docs/adr/03-etapa-3-camada-semantica.md#d33--taxa-de-chargeback-oficial-por-evento-coorte-como-secundária)).

## 4. Glossário

| Termo do usuário | Significado no modelo | Métrica | Origem |
|---|---|---|---|
| Volume de transações | quantidade de transações capturadas. "Volume" é ambíguo: responder quantidade **e** valor | `captured_transactions` + `captured_tpv_brl` | [ADR-03 D3.2](docs/adr/03-etapa-3-camada-semantica.md#d32--definições-de-métrica) |
| TPV bruto / volume financeiro | soma do valor das capturadas, pela data da venda | `captured_tpv_brl` | [ADR-03 D3.2](docs/adr/03-etapa-3-camada-semantica.md#d32--definições-de-métrica) |
| TPV líquido | capturado − estornos − chargebacks, pelo estado atual. Volume do merchant, **não** é receita | `net_tpv_brl` | [ADR-02 D2.3](docs/adr/02-etapa-2-refatoracao.md#d23--receita-da-finlend--taxas-no-grão-do-repasse) |
| Receita / faturamento da FinLend | taxas retidas nos repasses, pela data do repasse | `fee_revenue_brl` | [ADR-02 D2.3](docs/adr/02-etapa-2-refatoracao.md#d23--receita-da-finlend--taxas-no-grão-do-repasse) |
| Taxa em risco | estimativa da taxa que pode ser devolvida em vendas desfeitas | `fee_at_risk_brl` | [ADR-02 D2.4](docs/adr/02-etapa-2-refatoracao.md#d24--taxa-em-risco-e-repasse-de-venda-já-desfeita) |
| Taxa de chargeback | **regra oficial (bandeiras):** chargebacks registrados no período ÷ capturadas no período | `chargeback_rate` | [ADR-03 D3.3](docs/adr/03-etapa-3-camada-semantica.md#d33--taxa-de-chargeback-oficial-por-evento-coorte-como-secundária) |
| Chargeback da coorte | capturadas no período que hoje estão em chargeback ÷ capturadas no período | `chargeback_rate_by_cohort` (secundária) | [ADR-03 D3.3](docs/adr/03-etapa-3-camada-semantica.md#d33--taxa-de-chargeback-oficial-por-evento-coorte-como-secundária) |
| Estornos (de um período) | estornos pelo momento do estorno | `refunded_transactions` | [ADR-03 D3.2](docs/adr/03-etapa-3-camada-semantica.md#d32--definições-de-métrica) |
| Chargebacks registrados | chargebacks pelo momento do registro | `chargebacks_registered` | [ADR-03 D3.3](docs/adr/03-etapa-3-camada-semantica.md#d33--taxa-de-chargeback-oficial-por-evento-coorte-como-secundária) |
| Clientes únicos | `customer_id` distintos entre capturadas; **não aditivo** | `unique_customers` | [ADR-03 D3.2](docs/adr/03-etapa-3-camada-semantica.md#d32--definições-de-métrica) |
| Tentativas | todas as transações reais, inclusive falhas | `transaction_attempts` | [ADR-03 D3.2](docs/adr/03-etapa-3-camada-semantica.md#d32--definições-de-métrica) |
| Repasses / valor repassado | quantidade de repasses e líquido pago aos merchants | `settlement_count`, `settled_net_brl` | [ADR-02 D2.3](docs/adr/02-etapa-2-refatoracao.md#d23--receita-da-finlend--taxas-no-grão-do-repasse) |
| Repasse de venda já desfeita | vendas desfeitas antes do repasse e repassadas mesmo assim | `reversed_before_settlement_transactions`, `reversed_before_settlement_brl` | [ADR-02 D2.4](docs/adr/02-etapa-2-refatoracao.md#d24--taxa-em-risco-e-repasse-de-venda-já-desfeita) |
| Agora | maior `_ingested_at` de `raw.transactions`, em Brasília | `reference__as_of_brt` | [ADR-03 D3.4](docs/adr/03-etapa-3-camada-semantica.md#d34--agora-e-períodos-relativos) |
| Hoje | `reference__today_brt`, até `reference__as_of_brt` | — | [ADR-03 D3.4](docs/adr/03-etapa-3-camada-semantica.md#d34--agora-e-períodos-relativos) |
| Última semana | segunda a domingo da semana anterior | `reference__previous_week_start` a `reference__previous_week_end` | [ADR-03 D3.4](docs/adr/03-etapa-3-camada-semantica.md#d34--agora-e-períodos-relativos) |
| Último mês | mês-calendário anterior completo | `reference__previous_month_start` a `reference__previous_month_end` | [ADR-03 D3.4](docs/adr/03-etapa-3-camada-semantica.md#d34--agora-e-períodos-relativos) |
| Este trimestre | do início do trimestre até hoje | `reference__current_quarter_start` a `today_brt` | [ADR-03 D3.4](docs/adr/03-etapa-3-camada-semantica.md#d34--agora-e-períodos-relativos) |
| Merchant X | resolver o nome para `merchant_id` e filtrar pela entidade `merchant` | — | [ADR-02 D2.7](docs/adr/02-etapa-2-refatoracao.md#d27--merchants-como-scd-1) |
| Pix | `transaction__payment_method = 'pix'` (minúsculas) | — | `fct_transactions.yml` |

Fuso: todas as dimensões de tempo estão em **America/Sao_Paulo** (UTC−3, sem horário de verão
desde 2019). O agente nunca vê UTC ([ADR-02 D2.5](docs/adr/02-etapa-2-refatoracao.md#d25--dia-de-negócio-em-americasao_paulo),
[ADR-02 D2.6](docs/adr/02-etapa-2-refatoracao.md#d26--camadas-utc-na-intermediate-brasília-nos-marts-medalhão)).

## 5. Armadilhas: regras para o agente

1. **Conte transações em `fct_transactions`, nunca no log.** `raw.transactions` e
   `stg_transactions__status_events` têm várias linhas por transação
   ([ADR-02 D2.1](docs/adr/02-etapa-2-refatoracao.md#d21--uma-linha-por-transação-status-atual-pelo-evento-mais-recente)).
2. **Use `captured_transactions` para "volume", nunca `transaction_attempts`**, que inclui
   falhas e autorizações pendentes ([ADR-03 D3.2](docs/adr/03-etapa-3-camada-semantica.md#d32--definições-de-métrica)).
3. **Chame de receita só `fee_revenue_brl`, nunca TPV** (`captured_tpv_brl`, `net_tpv_brl`)
   ([ADR-02 D2.3](docs/adr/02-etapa-2-refatoracao.md#d23--receita-da-finlend--taxas-no-grão-do-repasse)).
4. **Some taxa só em `settlements`, nunca a partir de linhas de transação** (fan-out)
   ([ADR-02 D2.3](docs/adr/02-etapa-2-refatoracao.md#d23--receita-da-finlend--taxas-no-grão-do-repasse)).
5. **Use as dimensões `*_brt` e o dia de Brasília, nunca o dia UTC.** Perto da meia-noite, o
   dia UTC muda a contagem ([ADR-02 D2.5](docs/adr/02-etapa-2-refatoracao.md#d25--dia-de-negócio-em-americasao_paulo)).
6. **Em perguntas de limiar ("acima de X%"), consulte a métrica agrupada no período e filtre o
   resultado; nunca use `--where "{{ Metric(...) }} > X"`.** O MetricFlow calcula a métrica do
   filtro sobre toda a história, ignorando o período pedido, e devolve outros merchants.
   Agrupar o filtro por `metric_time__quarter` não é suportado
   ([ADR-03 D3.5](docs/adr/03-etapa-3-camada-semantica.md#d35--corte-de-2-sobre-o-resultado-e-saída-reproduzível)).
7. **Conte estornos e chargebacks de um período pelo momento do evento
   (`refunded_transactions`, `chargebacks_registered`), nunca por "status atual + data da
   venda"** ([ADR-03 D3.2](docs/adr/03-etapa-3-camada-semantica.md#d32--definições-de-métrica)).
8. **Consulte `unique_customers` no grão pedido, nunca some** clientes únicos entre merchants
   ou meses: o mesmo cliente compra em vários ([ADR-03 D3.2](docs/adr/03-etapa-3-camada-semantica.md#d32--definições-de-métrica)).
9. **Filtre merchant pelo `merchant_id`, nunca pelo nome.** Resolva o nome em `dim_merchants`
   (ILIKE em `trade_name`), confirme o id e filtre a entidade
   ([ADR-02 D2.7](docs/adr/02-etapa-2-refatoracao.md#d27--merchants-como-scd-1)).
10. **Tire "agora" de `reference_dates`, nunca de `current_date` ou do relógio do sistema.**
    Os dados param no último lote carregado ([ADR-03 D3.4](docs/adr/03-etapa-3-camada-semantica.md#d34--agora-e-períodos-relativos)).
11. **Use as métricas ratio (`chargeback_rate`, `chargeback_rate_by_cohort`), nunca média de
    taxas.** O MetricFlow soma numerador e denominador no grão pedido e depois divide
    ([ADR-03 D3.2](docs/adr/03-etapa-3-camada-semantica.md#d32--definições-de-métrica)).
12. **Responda "taxa de chargeback" com `chargeback_rate` e diga que é a regra das bandeiras;
    mostre a coorte em uma linha. Nunca devolva a escolha da regra ao usuário.** Avise que a
    coorte de um período em andamento ainda vai subir e que poucos eventos por merchant tornam
    a classificação instável ([ADR-03 D3.3](docs/adr/03-etapa-3-camada-semantica.md#d33--taxa-de-chargeback-oficial-por-evento-coorte-como-secundária);
    a versão em que o agente perguntava a regra está lá como alternativa descartada).
13. **Diga qual leitura de período usou e cite a alternativa** (ex.: mês-calendário contra
    últimos 30 dias; semana segunda a domingo contra últimos 7 dias), nunca escolha em silêncio
    ([ADR-03 D3.4](docs/adr/03-etapa-3-camada-semantica.md#d34--agora-e-períodos-relativos)).
14. **Use `fee_at_risk_brl` como exposição, nunca subtraia da receita**
    ([ADR-02 D2.4](docs/adr/02-etapa-2-refatoracao.md#d24--taxa-em-risco-e-repasse-de-venda-já-desfeita)).
15. **Use `merchant_summary` só para "na história toda", nunca para um período**
    ([ADR-03 D3.3](docs/adr/03-etapa-3-camada-semantica.md#d33--taxa-de-chargeback-oficial-por-evento-coorte-como-secundária)).
16. **Ordene de forma determinística quando houver empate** (ex.:
    `--order -chargeback_rate,merchant`) ([ADR-03 D3.5](docs/adr/03-etapa-3-camada-semantica.md#d35--corte-de-2-sobre-o-resultado-e-saída-reproduzível)).

## 6. Limites do modelo e freshness

<a id="pergunta-4-durante-o-dia-impacto-da-parte-4"></a>

### Defasagem: números de hoje são provisórios

`fct_transactions` é incremental e roda a cada 15 minutos, com janela em `_ingested_at`
([ADR-04 D4.2](docs/adr/04-etapa-4-incremental-near-real-time.md#d42--janela-em-_ingested_at-com-margem-de-3-horas),
[ADR-06 D6.3](docs/adr/06-etapa-6-extra-custo-e-orquestracao.md#d63--orquestração-dbt-cloud-três-jobs-e-slo-em-duas-partes)). Números do dia só crescem, por três
motivos:

1. **Agendamento:** até 15 minutos entre execuções, mais o tempo de execução. SLO do dbt:
   ≤ 15 min em 95% das execuções.
2. **Ingestor:** o atraso entre o evento (`updated_at`) e a chegada (`_ingested_at`) tem
   mediana de 16 min e p95 de 29 min. Meta ponta a ponta: ≤ 45 min em 95%.
3. **Cauda longa:** uma parte pequena das linhas chega horas ou dias depois. Dias passados
   ainda podem mudar.

**O que o agente diz:** o número, "dados até HH:MM (Brasília)", e que os últimos ~45 minutos
podem estar incompletos. Para dias passados, trate o número como estável só depois de alguns
dias. Correções: reconciliação diária com full refresh da cadeia afetada quando há
divergência ([ADR-04 D4.4](docs/adr/04-etapa-4-incremental-near-real-time.md#d44--linha-que-chega-antes-da-margem-reconciliação-diária)); a execução de
15 min só regrava os últimos 35 dias, e a diária cobre o resto ([ADR-04 D4.5](docs/adr/04-etapa-4-incremental-near-real-time.md#d45--merge-do-fato-limitado-a-35-dias-na-execução-de-15-min)). A
execução de 15 min roda sem testes; todos os testes rodam no job diário, junto com a
reconciliação, então um problema nos dados de hoje pode levar até 24h para ser acusado
([ADR-06 D6.4](docs/adr/06-etapa-6-extra-custo-e-orquestracao.md#d64--custo-constante-com-o-histórico-marca-dágua-constante-prata-particionada-e-testes-no-diário)).

Freshness da fonte (`raw.yml`): `transactions` alerta com 1h sem dados e erra com 6h;
`settlements` alerta com 30h e erra com 54h; `merchants` não tem freshness (cadastro
sobrescrito).

### O que o modelo responde

- Volume (quantidade e R$) de transações capturadas por merchant, meio de pagamento, bandeira,
  adquirente, parcelas e período (dia, semana, mês, trimestre).
- TPV bruto e líquido, estornos e chargebacks por data da venda ou do evento.
- Taxa de chargeback por merchant e período (regra das bandeiras e coorte).
- Receita de taxas por merchant e período, paga ou agendada; taxa em risco.
- Clientes únicos por período e merchant.
- Status de uma transação em um instante passado (SQL em `fct_transaction_status_history`).
- Qual é o "agora" dos dados.

### O que o modelo não responde com segurança

| Pergunta | Por quê | O que faltaria | Origem |
|---|---|---|---|
| Receita por meio de pagamento ou por transação | taxa vem por repasse | taxa por transação na fonte ou regra de rateio do financeiro | [ADR-02 D2.3](docs/adr/02-etapa-2-refatoracao.md#d23--receita-da-finlend--taxas-no-grão-do-repasse) |
| Receita "de hoje" | taxa só existe quando o repasse é gerado (D+1 ou mais) | MDR contratado por merchant | [ADR-02 D2.3](docs/adr/02-etapa-2-refatoracao.md#d23--receita-da-finlend--taxas-no-grão-do-repasse) |
| Valor de estorno parcial | fonte só traz o status | valor do estorno no evento | [ADR-02, Suposições](docs/adr/02-etapa-2-refatoracao.md#suposições) |
| Chargeback exatamente como a Mastercard (vendas do mês anterior) | regra oficial usa vendas do mesmo período | métrica derivada com `offset_window` | [ADR-03 D3.3](docs/adr/03-etapa-3-camada-semantica.md#d33--taxa-de-chargeback-oficial-por-evento-coorte-como-secundária) |
| Vendas pelo nome que o merchant tinha na época | `merchants` é sobrescrita | snapshot (SCD 2) | [ADR-02 D2.7](docs/adr/02-etapa-2-refatoracao.md#d27--merchants-como-scd-1) |
| A taxa é devolvida no estorno depois do repasse? | não há linha negativa nos repasses | regra do financeiro | [ADR-02 D2.4](docs/adr/02-etapa-2-refatoracao.md#d24--taxa-em-risco-e-repasse-de-venda-já-desfeita) |
| Tempo real abaixo de ~30 min | atraso do ingestor | streaming na ingestão | [ADR-06 D6.3](docs/adr/06-etapa-6-extra-custo-e-orquestracao.md#d63--orquestração-dbt-cloud-três-jobs-e-slo-em-duas-partes) |

Nesses casos o agente diz que o modelo não responde, explica por quê em uma frase e não
inventa uma aproximação.

### O que falta para uma camada semântica completa

1. Servir as métricas por API (dbt Cloud Semantic Layer ou servidor MCP) em vez de CLI.
2. Saved queries e um conjunto de avaliação pergunta → consulta esperada.
3. Calendário de negócio (dias úteis, feriados) e spine horária.
4. Snapshot de merchants ([ADR-02 D2.7](docs/adr/02-etapa-2-refatoracao.md#d27--merchants-como-scd-1)).
5. Taxa por transação ou MDR contratado.
6. Governança: acesso a `customer_id` (PII), dono por métrica e versionamento das definições
   (a troca da regra oficial de chargeback no [ADR-03 D3.3](docs/adr/03-etapa-3-camada-semantica.md#d33--taxa-de-chargeback-oficial-por-evento-coorte-como-secundária)
   mudou respostas).
7. "Dados até" como campo de toda resposta, não só por convenção.

## Onde estão os resultados

Comando, SQL gerado e resultado das perguntas do enunciado ficam em [`resultados/`](resultados/),
gerados por [`scripts/perguntas_semanticas.sh`](scripts/perguntas_semanticas.sh). Este arquivo
não os repete: o agente deve chegar às respostas consultando a camada semântica.
