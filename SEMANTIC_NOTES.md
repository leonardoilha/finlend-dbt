# SEMANTIC_NOTES — cérebro do repositório para o agente de IA

Este arquivo é o que o agente de IA precisa saber **antes** de consultar os dados: que tabelas
existem, como se ligam, quais regras de negócio valem, o que cada termo quer dizer, que erros
evitar e o que o modelo não responde. Ele não traz respostas prontas: toda resposta sai de uma
consulta à camada semântica, feita na hora, com o relógio oficial.

Cada regra aponta para o ADR da decisão que a originou (um ADR por decisão, `ADR001` a `ADR039`, em
[`docs/`](docs/README.md)). Quando uma regra e um ADR parecerem divergir, vale o ADR.

- Camada semântica: **MetricFlow**, em [`semantic/`](semantic/)
  ([ADR014](docs/etapa-3/ADR014-metricflow.md)).
- Arquitetura: bronze (`staging`) → prata (`intermediate`) → ouro (`marts`); o agente só lê o
  ouro, via camada semântica ([ADR010](docs/etapa-2/ADR010-arquitetura-medalhao.md)).

## Passo 0: o relógio oficial

"Agora" **não** é o relógio do sistema. É o maior `_ingested_at` de `raw.transactions`,
convertido para Brasília ([ADR020](docs/etapa-3/ADR020-relogio-de-referencia.md)). Antes de
qualquer pergunta com tempo relativo, o agente consulta `reference_dates` e só então traduz
"hoje", "última semana", "último mês" e "este trimestre" em `--start-time` e `--end-time`:

```bash
mf query --group-by reference__as_of_brt,reference__today_brt,reference__previous_week_start,reference__previous_week_end,reference__previous_month_start,reference__previous_month_end,reference__current_quarter_start
```

Toda resposta diz "dados até HH:MM (Brasília)", com o horário de `reference__as_of_brt`
([ADR035](docs/etapa-6/ADR035-orquestracao-dbt-cloud.md)).

## 1. Mapa de tabelas

| Tabela | Grão e chave | Origem | Atualização | Para que serve | Semantic model |
|---|---|---|---|---|---|
| `fct_transactions` | uma linha por transação; `transaction_id` | `int_transactions` | incremental a cada 15 min ([ADR025](docs/etapa-4/ADR025-janela-ingested-at-3h.md), [ADR035](docs/etapa-6/ADR035-orquestracao-dbt-cloud.md)) | volume, TPV, estornos, chargebacks, clientes únicos, taxa em risco. Estado atual da transação, datas em Brasília | `transactions` |
| `fct_settlements` | uma linha por repasse; `settlement_id` | `int_settlements` | incremental ([ADR038](docs/etapa-6/ADR038-job-15-min-le-so-a-janela.md)) | **única fonte da receita de taxas** ([ADR007](docs/etapa-2/ADR007-receita-taxas-no-grao-do-repasse.md)) | `settlements` |
| `dim_merchants` | uma linha por merchant; `merchant_id` | `int_merchants` | tabela, a cada execução; estado atual, sem histórico ([ADR011](docs/etapa-2/ADR011-merchants-scd1.md)) | nome fantasia, razão social, MCC | `merchants` |
| `fct_transaction_status_history` | um intervalo de status por transação; `status_interval_id` (transação, status, `valid_from`) | `int_transaction_status_history` | incremental ([ADR006](docs/etapa-2/ADR006-historico-de-status-valid-from-valid-to.md)) | "qual era o status no instante X" e "quanto tempo ficou em cada status" | nenhum (só SQL) |
| `rpt_reference_dates` | uma linha; `reference_id` = 1 | `int_reference_clock` | tabela, a cada execução | relógio oficial e limites de período em Brasília ([ADR020](docs/etapa-3/ADR020-relogio-de-referencia.md), [ADR021](docs/etapa-3/ADR021-periodos-relativos-de-calendario.md)) | `reference_dates` |
| `merchant_summary` | uma linha por merchant; `merchant_id` | `dim_merchants`, `fct_transactions`, `fct_settlements` (ouro → ouro, [ADR010](docs/etapa-2/ADR010-arquitetura-medalhao.md)) | tabela, só no job diário (tag `daily`), até 24h de atraso ([ADR039](docs/etapa-6/ADR039-testes-so-no-job-diario.md)) | resumo da história inteira, sem período. Substitui o legado | nenhum |
| `metricflow_time_spine` | um dia; `date_day` | gerada | tabela | calendário do MetricFlow | (interna) |

Intermediate (uso interno, em UTC; o agente **não** lê, [ADR010](docs/etapa-2/ADR010-arquitetura-medalhao.md)):

| Tabela | Grão | Papel |
|---|---|---|
| `int_transactions` | uma linha por transação | estado do incremental em UTC: "dobra" dos eventos de status e vínculo com o repasse ([ADR005](docs/etapa-2/ADR005-grao-e-status-atual.md), [ADR025](docs/etapa-4/ADR025-janela-ingested-at-3h.md)) |
| `int_transaction_status_history` | um intervalo de status | intervalos `[valid_from, valid_to)` em UTC, incremental ([ADR006](docs/etapa-2/ADR006-historico-de-status-valid-from-valid-to.md)) |
| `int_settlements` | um repasse | repasse em UTC e centavos; incremental, particionado por `settlement_date`, deduplica as entregas novas de `stg_settlements__deliveries` ([ADR038](docs/etapa-6/ADR038-job-15-min-le-so-a-janela.md)) |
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
  ([ADR007](docs/etapa-2/ADR007-receita-taxas-no-grao-do-repasse.md)).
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
  ([ADR007](docs/etapa-2/ADR007-receita-taxas-no-grao-do-repasse.md)).
- **Somar valores a partir do histórico de status**: uma transação tem várias linhas em
  `fct_transaction_status_history` ([ADR006](docs/etapa-2/ADR006-historico-de-status-valid-from-valid-to.md)).
- **Contar a partir do log** (`stg_transactions__status_events` ou `raw.transactions`): há
  cerca de duas linhas por transação, mais reentregas ([ADR005](docs/etapa-2/ADR005-grao-e-status-atual.md)).
- **Ler a prata (`int_*`) ou o bronze para responder ao usuário** ([ADR010](docs/etapa-2/ADR010-arquitetura-medalhao.md)).

## 3. Regras de negócio por tabela

### `fct_transactions` / semantic model `transactions`

- Sem transações de teste. Inclui só autorizadas e falhas: "transação realizada" é
  `is_captured = true` ([ADR005](docs/etapa-2/ADR005-grao-e-status-atual.md)).
- `current_status` é o do evento mais recente por `updated_at` (quando aconteceu), não por
  `_ingested_at` (quando chegou), com desempate por precedência
  `authorized < captured/failed < refunded < chargeback` ([ADR005](docs/etapa-2/ADR005-grao-e-status-atual.md)).
- `is_captured` = capturada **alguma vez**, inclusive as depois estornadas ou contestadas. É a
  base de volume e do denominador da taxa de chargeback ([ADR015](docs/etapa-3/ADR015-volume-capturadas-alguma-vez.md)).
- Estorno é integral: a fonte só traz o status, não o valor estornado ([Etapa 2, Suposições](docs/etapa-2/README.md#suposições)).
- Dinheiro: `amount_cents` (inteiro) é a fonte da verdade; `amount_brl` é DECIMAL(18,2).
- Tempo principal: `created_at_brt`. Estornos agregam por `refunded_at_brt` e chargebacks
  por `chargeback_at_brt` ([ADR009](docs/etapa-2/ADR009-dia-de-negocio-em-brasilia.md), [ADR015](docs/etapa-3/ADR015-volume-capturadas-alguma-vez.md)).
- `fee_at_risk_brl` é **estimativa** da taxa sobre venda desfeita antes ou depois do repasse
  (parte proporcional ao valor), agregada pela data do repasse. Não é receita e não se
  subtrai da receita sem o financeiro ([ADR008](docs/etapa-2/ADR008-taxa-em-risco.md)).
- `is_reversed_before_settlement`: venda desfeita antes do repasse e repassada mesmo assim.
  Sinal de conciliação, não erro ([ADR008](docs/etapa-2/ADR008-taxa-em-risco.md)).
- O nome do merchant **não** fica no fato: vem sempre de `dim_merchants`
  ([ADR011](docs/etapa-2/ADR011-merchants-scd1.md)).

### `fct_settlements` / semantic model `settlements`

- Receita da FinLend = soma de `fee_amount_brl`, reconhecida na `settlement_date`, pago ou não.
  `is_paid` filtra só os pagos ([ADR007](docs/etapa-2/ADR007-receita-taxas-no-grao-do-repasse.md)).
- `settlement_date` já é data de negócio (sem hora), assumida em Brasília.
- Receita não tem quebra por transação, meio de pagamento ou bandeira: a taxa vem por repasse.

### `dim_merchants` / semantic model `merchants`

- Estado atual (SCD tipo 1): o `trade_name` muda entre cargas (ex.: ganha o sufixo
  "Express") e relatórios históricos mostram o nome atual ([ADR011](docs/etapa-2/ADR011-merchants-scd1.md)).

### `fct_transaction_status_history`

- Intervalo meio aberto `[valid_from_brt, valid_to_brt)`; `valid_to_brt` nulo e
  `is_current = true` na linha atual. Status no instante X:
  `valid_from_brt <= X and (valid_to_brt > X or valid_to_brt is null)`. Para o status atual,
  prefira `fct_transactions.current_status` ([ADR006](docs/etapa-2/ADR006-historico-de-status-valid-from-valid-to.md)).

### `rpt_reference_dates` / semantic model `reference_dates`

- Semana de segunda a domingo; "última semana" = semana completa anterior. "Último mês" =
  mês-calendário completo anterior. "Este trimestre" = do início do trimestre até hoje
  ([ADR021](docs/etapa-3/ADR021-periodos-relativos-de-calendario.md)).

### `merchant_summary`

- História inteira, sem período. Nele, taxa de chargeback por evento e por coorte coincidem.
  Para qualquer pergunta com período, use as métricas da camada semântica
  ([ADR019](docs/etapa-3/ADR019-chargeback-oficial-por-evento.md)).

## 4. Glossário

| Termo do usuário | Significado no modelo | Métrica | Origem |
|---|---|---|---|
| Volume de transações | quantidade de transações capturadas. "Volume" é ambíguo: responder quantidade **e** valor | `captured_transactions` + `captured_tpv_brl` | [ADR015](docs/etapa-3/ADR015-volume-capturadas-alguma-vez.md) |
| TPV bruto / volume financeiro | soma do valor das capturadas, pela data da venda | `captured_tpv_brl` | [ADR015](docs/etapa-3/ADR015-volume-capturadas-alguma-vez.md) |
| TPV líquido | capturado − estornos − chargebacks, pelo estado atual. Volume do merchant, **não** é receita | `net_tpv_brl` | [ADR007](docs/etapa-2/ADR007-receita-taxas-no-grao-do-repasse.md) |
| Receita / faturamento da FinLend | taxas retidas nos repasses, pela data do repasse | `fee_revenue_brl` | [ADR007](docs/etapa-2/ADR007-receita-taxas-no-grao-do-repasse.md) |
| Taxa em risco | estimativa da taxa que pode ser devolvida em vendas desfeitas | `fee_at_risk_brl` | [ADR008](docs/etapa-2/ADR008-taxa-em-risco.md) |
| Taxa de chargeback | **regra oficial (bandeiras):** chargebacks registrados no período ÷ capturadas no período | `chargeback_rate` | [ADR019](docs/etapa-3/ADR019-chargeback-oficial-por-evento.md) |
| Chargeback da coorte | capturadas no período que hoje estão em chargeback ÷ capturadas no período | `chargeback_rate_by_cohort` (secundária) | [ADR019](docs/etapa-3/ADR019-chargeback-oficial-por-evento.md) |
| Estornos (de um período) | estornos pelo momento do estorno | `refunded_transactions` | [ADR017](docs/etapa-3/ADR017-estornos-pelo-momento-do-estorno.md) |
| Chargebacks registrados | chargebacks pelo momento do registro | `chargebacks_registered` | [ADR019](docs/etapa-3/ADR019-chargeback-oficial-por-evento.md) |
| Clientes únicos | `customer_id` distintos entre capturadas; **não aditivo** | `unique_customers` | [ADR018](docs/etapa-3/ADR018-clientes-unicos-nao-aditivos.md) |
| Tentativas | todas as transações reais, inclusive falhas | `transaction_attempts` | [ADR015](docs/etapa-3/ADR015-volume-capturadas-alguma-vez.md) |
| Repasses / valor repassado | quantidade de repasses e líquido pago aos merchants | `settlement_count`, `settled_net_brl` | [ADR007](docs/etapa-2/ADR007-receita-taxas-no-grao-do-repasse.md) |
| Repasse de venda já desfeita | vendas desfeitas antes do repasse e repassadas mesmo assim | `reversed_before_settlement_transactions`, `reversed_before_settlement_brl` | [ADR008](docs/etapa-2/ADR008-taxa-em-risco.md) |
| Agora | maior `_ingested_at` de `raw.transactions`, em Brasília | `reference__as_of_brt` | [ADR020](docs/etapa-3/ADR020-relogio-de-referencia.md) |
| Hoje | `reference__today_brt`, até `reference__as_of_brt` | — | [ADR020](docs/etapa-3/ADR020-relogio-de-referencia.md) |
| Última semana | segunda a domingo da semana anterior | `reference__previous_week_start` a `reference__previous_week_end` | [ADR021](docs/etapa-3/ADR021-periodos-relativos-de-calendario.md) |
| Último mês | mês-calendário anterior completo | `reference__previous_month_start` a `reference__previous_month_end` | [ADR021](docs/etapa-3/ADR021-periodos-relativos-de-calendario.md) |
| Este trimestre | do início do trimestre até hoje | `reference__current_quarter_start` a `today_brt` | [ADR021](docs/etapa-3/ADR021-periodos-relativos-de-calendario.md) |
| Merchant X | resolver o nome para `merchant_id` e filtrar pela entidade `merchant` | — | [ADR011](docs/etapa-2/ADR011-merchants-scd1.md) |
| Pix | `transaction__payment_method = 'pix'` (minúsculas) | — | `fct_transactions.yml` |

Fuso: todas as dimensões de tempo estão em **America/Sao_Paulo** (UTC−3, sem horário de verão
desde 2019). O agente nunca vê UTC ([ADR009](docs/etapa-2/ADR009-dia-de-negocio-em-brasilia.md),
[ADR010](docs/etapa-2/ADR010-arquitetura-medalhao.md)).

## 5. Armadilhas: regras para o agente

1. **Conte transações em `fct_transactions`, nunca no log.** `raw.transactions` e
   `stg_transactions__status_events` têm várias linhas por transação
   ([ADR005](docs/etapa-2/ADR005-grao-e-status-atual.md)).
2. **Use `captured_transactions` para "volume", nunca `transaction_attempts`**, que inclui
   falhas e autorizações pendentes ([ADR015](docs/etapa-3/ADR015-volume-capturadas-alguma-vez.md)).
3. **Chame de receita só `fee_revenue_brl`, nunca TPV** (`captured_tpv_brl`, `net_tpv_brl`)
   ([ADR007](docs/etapa-2/ADR007-receita-taxas-no-grao-do-repasse.md)).
4. **Some taxa só em `settlements`, nunca a partir de linhas de transação** (fan-out)
   ([ADR007](docs/etapa-2/ADR007-receita-taxas-no-grao-do-repasse.md)).
5. **Use as dimensões `*_brt` e o dia de Brasília, nunca o dia UTC.** Perto da meia-noite, o
   dia UTC muda a contagem ([ADR009](docs/etapa-2/ADR009-dia-de-negocio-em-brasilia.md)).
6. **Em perguntas de limiar ("acima de X%"), consulte a métrica agrupada no período e filtre o
   resultado; nunca use `--where "{{ Metric(...) }} > X"`.** O MetricFlow calcula a métrica do
   filtro sobre toda a história, ignorando o período pedido, e devolve outros merchants.
   Agrupar o filtro por `metric_time__quarter` não é suportado
   ([ADR022](docs/etapa-3/ADR022-corte-de-2-sobre-o-resultado.md)).
7. **Conte estornos e chargebacks de um período pelo momento do evento
   (`refunded_transactions`, `chargebacks_registered`), nunca por "status atual + data da
   venda"** ([ADR015](docs/etapa-3/ADR015-volume-capturadas-alguma-vez.md)).
8. **Consulte `unique_customers` no grão pedido, nunca some** clientes únicos entre merchants
   ou meses: o mesmo cliente compra em vários ([ADR018](docs/etapa-3/ADR018-clientes-unicos-nao-aditivos.md)).
9. **Filtre merchant pelo `merchant_id`, nunca pelo nome.** Resolva o nome em `dim_merchants`
   (ILIKE em `trade_name`), confirme o id e filtre a entidade
   ([ADR011](docs/etapa-2/ADR011-merchants-scd1.md)).
10. **Tire "agora" de `reference_dates`, nunca de `current_date` ou do relógio do sistema.**
    Os dados param no último lote carregado ([ADR020](docs/etapa-3/ADR020-relogio-de-referencia.md)).
11. **Use as métricas ratio (`chargeback_rate`, `chargeback_rate_by_cohort`), nunca média de
    taxas.** O MetricFlow soma numerador e denominador no grão pedido e depois divide
    ([ADR015](docs/etapa-3/ADR015-volume-capturadas-alguma-vez.md)).
12. **Responda "taxa de chargeback" com `chargeback_rate` e diga que é a regra das bandeiras;
    mostre a coorte em uma linha. Nunca devolva a escolha da regra ao usuário.** Avise que a
    coorte de um período em andamento ainda vai subir e que poucos eventos por merchant tornam
    a classificação instável ([ADR019](docs/etapa-3/ADR019-chargeback-oficial-por-evento.md);
    a versão em que o agente perguntava a regra está lá como alternativa descartada).
13. **Diga qual leitura de período usou e cite a alternativa** (ex.: mês-calendário contra
    últimos 30 dias; semana segunda a domingo contra últimos 7 dias), nunca escolha em silêncio
    ([ADR021](docs/etapa-3/ADR021-periodos-relativos-de-calendario.md)).
14. **Use `fee_at_risk_brl` como exposição, nunca subtraia da receita**
    ([ADR008](docs/etapa-2/ADR008-taxa-em-risco.md)).
15. **Use `merchant_summary` só para "na história toda", nunca para um período**
    ([ADR019](docs/etapa-3/ADR019-chargeback-oficial-por-evento.md)).
16. **Ordene de forma determinística quando houver empate** (ex.:
    `--order -chargeback_rate,merchant`) ([ADR023](docs/etapa-3/ADR023-ordenacao-com-desempate.md)).

## 6. Limites do modelo e freshness

<a id="pergunta-4-durante-o-dia-impacto-da-parte-4"></a>

### Defasagem: números de hoje são provisórios

`fct_transactions` é incremental e roda a cada 15 minutos, com janela em `_ingested_at`
([ADR025](docs/etapa-4/ADR025-janela-ingested-at-3h.md),
[ADR035](docs/etapa-6/ADR035-orquestracao-dbt-cloud.md)). Números do dia só crescem, por três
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
divergência ([ADR027](docs/etapa-4/ADR027-reconciliacao-diaria.md)); a execução de
15 min só regrava os últimos 35 dias, e a diária cobre o resto ([ADR028](docs/etapa-4/ADR028-merge-limitado-a-35-dias.md)). A
execução de 15 min roda sem testes; todos os testes rodam no job diário, junto com a
reconciliação, então um problema nos dados de hoje pode levar até 24h para ser acusado
([ADR039](docs/etapa-6/ADR039-testes-so-no-job-diario.md)).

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
| Receita por meio de pagamento ou por transação | taxa vem por repasse | taxa por transação na fonte ou regra de rateio do financeiro | [ADR007](docs/etapa-2/ADR007-receita-taxas-no-grao-do-repasse.md) |
| Receita "de hoje" | taxa só existe quando o repasse é gerado (D+1 ou mais) | MDR contratado por merchant | [ADR007](docs/etapa-2/ADR007-receita-taxas-no-grao-do-repasse.md) |
| Valor de estorno parcial | fonte só traz o status | valor do estorno no evento | [Etapa 2, Suposições](docs/etapa-2/README.md#suposições) |
| Chargeback exatamente como a Mastercard (vendas do mês anterior) | regra oficial usa vendas do mesmo período | métrica derivada com `offset_window` | [ADR019](docs/etapa-3/ADR019-chargeback-oficial-por-evento.md) |
| Vendas pelo nome que o merchant tinha na época | `merchants` é sobrescrita | snapshot (SCD 2) | [ADR011](docs/etapa-2/ADR011-merchants-scd1.md) |
| A taxa é devolvida no estorno depois do repasse? | não há linha negativa nos repasses | regra do financeiro | [ADR008](docs/etapa-2/ADR008-taxa-em-risco.md) |
| Tempo real abaixo de ~30 min | atraso do ingestor | streaming na ingestão | [ADR036](docs/etapa-6/ADR036-cadencia-15-min.md) |

Nesses casos o agente diz que o modelo não responde, explica por quê em uma frase e não
inventa uma aproximação.

### O que falta para uma camada semântica completa

1. Servir as métricas por API (dbt Cloud Semantic Layer ou servidor MCP) em vez de CLI.
2. Saved queries e um conjunto de avaliação pergunta → consulta esperada.
3. Calendário de negócio (dias úteis, feriados) e spine horária.
4. Snapshot de merchants ([ADR011](docs/etapa-2/ADR011-merchants-scd1.md)).
5. Taxa por transação ou MDR contratado.
6. Governança: acesso a `customer_id` (PII), dono por métrica e versionamento das definições
   (a troca da regra oficial de chargeback no [ADR019](docs/etapa-3/ADR019-chargeback-oficial-por-evento.md)
   mudou respostas).
7. "Dados até" como campo de toda resposta, não só por convenção.

## Onde estão os resultados

Comando, SQL gerado e resultado das perguntas do enunciado ficam em [`resultados/`](resultados/),
gerados por [`scripts/perguntas_semanticas.sh`](scripts/perguntas_semanticas.sh). Este arquivo
não os repete: o agente deve chegar às respostas consultando a camada semântica.
