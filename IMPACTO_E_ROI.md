# Impacto e ROI

O que a refatoração corrige e quanto vale. Os valores em R$ vêm do lote 1 (amostra de 20
lojistas, junho a novembro de 2026). Os valores em US$ são estimativas sobre um cenário
ilustrativo, explicado na seção de custo, porque o lote é pequeno demais para medir custo.

## Números que estavam errados (lote 1)

| Indicador | Legado | Correto | O que muda |
|---|---|---|---|
| Receita de taxas da FinLend | R$ 29.534 | R$ 10.070 | O legado inflava 2,93x: R$ 19,5 mil de receita que não existe |
| TPV líquido | R$ 612 mil ou R$ 530 mil | R$ 571 mil | O legado oscilava R$ 81,7 mil entre execuções, sem mudar um dado; agora é determinístico |
| Chargebacks | 0 | 85 | O lojista M017 aparecia com 0%; o real é 4,8% |
| Vendas no dia certo | 79,1% | 100% | 1.460 vendas (R$ 134 mil) caíam no dia seguinte por causa do corte em UTC |
| Status da transação | escolhido ao acaso | determinístico | 441 estornos e chargebacks apareciam como vendas capturadas |

Detalhe e consultas em [`docs/diagnostico.md`](docs/diagnostico.md).

## Dinheiro que não aparecia

- **R$ 9.089,78** em 115 vendas desfeitas antes do repasse e repassadas mesmo assim, pelo
  valor cheio (114 são crédito, D+30). O modelo marca cada caso para o financeiro conciliar
  ([ADR-02 D2.4](docs/adr/02-etapa-2-refatoracao.md)).
- **R$ 662,91** de taxa em risco (6,6% da receita de taxas), se a FinLend devolver a taxa no
  estorno. A receita oficial não muda até o financeiro responder.
- **Chargeback acima de 2% no trimestre:** 6 lojistas pela regra oficial (régua das
  bandeiras, por evento); pela coorte das vendas do trimestre seriam 2
  ([ADR-03 D3.3](docs/adr/03-etapa-3-camada-semantica.md)).

## Custo de BigQuery (estimativa, sem medição)

A conta completa está em [`scripts/estimar_custo_bigquery.py`](scripts/estimar_custo_bigquery.py),
que imprime as tabelas abaixo. Nada foi medido num BigQuery real.

**Premissas.** 1 milhão de transações por dia, 180 dias de histórico, execução a cada 15 min
(96 por dia), on-demand a US$ 6,25 por TiB lido. Proporções e bytes por linha medidos nos lotes:
2,08 eventos e 0,375 repasse por transação; raw.transactions 139 B por linha,
`int_transactions` 186 B, `fct_transactions` 256 B. Com 180 dias, raw.transactions tem 52 GB,
`int_transactions` 33 GB e `fct_transactions` 46 GB. IDs curtos como nos lotes; com UUID, some
cerca de 30%.

**Duas regras do BigQuery que decidem o resultado.**
1. Um filtro de partição com valor dinâmico não poda partições. É o caso de
   `_ingested_at > (select max(...) from this)` ([documentação](https://cloud.google.com/bigquery/docs/querying-partitioned-tables)).
2. O MERGE só poda o destino com filtro constante na coluna de partição. Sem isso, ele lê o
   destino inteiro ([documentação](https://cloud.google.com/bigquery/docs/using-dml-with-partitioned-tables)).

### Legado: 69 GB por execução, ~US$ 1.130/mês

| Passo | GB por execução |
|---|---|
| `revenue_report`: a view `stg_transactions` (`SELECT *`) lê raw.transactions inteira | 52,0 |
| `revenue_report`: raw.settlements inteira (join `IN UNNEST`) | 5,7 |
| `merchant_summary`: lê `revenue_report` inteiro | 11,3 |

### Primeira versão incremental, sem os ajustes: 655 GB por execução, ~US$ 10.900/mês

O caminho de cada execução de 15 min, camada a camada:

| Camada | Passo | GB por execução |
|---|---|---|
| bronze → prata | `int_transactions` lê os eventos novos, mas a marca d'água por subconsulta não poda: lê raw.transactions inteira | 52,0 |
| bronze → prata | `int_transactions` lê os repasses (dedup e ponte): raw.settlements inteira, 2 vezes | 11,5 |
| prata | `int_transactions`: marca d'água e estado salvo das transações afetadas (o cluster não poda com `IN (subconsulta)`) | 36,4 |
| prata | MERGE em `int_transactions` (sem partição: lê o destino inteiro) | 33,5 |
| bronze → prata | `int_transaction_status_history` lê os eventos novos: raw inteira, sem o JSON | 28,1 |
| prata | histórico: marca d'água, estado salvo e MERGE sem predicado | 76,7 |
| ouro | `fct_transactions`: marca d'água e leitura da int por `_last_ingested_at` (não é partição) | 36,4 |
| ouro | MERGE em `fct_transactions` limitado a 35 dias (filtro constante: poda) | 9,0 |
| ouro | `fct_transaction_status_history`: marca d'água, leitura da int e MERGE sem predicado | 79,7 |
| ouro | `fct_settlements` e `merchant_summary` (tables reconstruídas a cada execução) | 16,2 |
| ouro | relógio: `max(_ingested_at)` de raw.transactions | 3,0 |
| testes | ~110 testes genéricos no job de 15 min, cada um lê ~1 coluna da tabela inteira | 272,2 |

Somando, o job de 15 min dá 62,8 TB/dia (~US$ 10.720/mês). O job diário fica em ~US$ 150/mês:
uma execução sem limite, os 4 testes de reconciliação (313 GB) e 2 testes `full_scan`. O full
refresh da cadeia custa ~US$ 0,90 por vez; com 2 por mês, o total é **~US$ 10.870/mês, cerca
de 10 vezes o legado.**

### Refatorado, versão final: 67 GB por execução, ~US$ 1.300/mês

Os ajustes que estão no código ([ADR-06 D6.4](docs/adr/06-etapa-6-extra-custo-e-orquestracao.md)):
1. Marca d'água lida antes da consulta (`run_query`) e passada como constante, para podar as
   partições do raw (hoje e ontem).
2. `int_transactions` particionada pela data da venda, o histórico por `valid_from_utc` e
   `int_settlements` por `settlement_date`, com a janela de 35 dias do fato na leitura do estado e
   no MERGE.
3. Repasses deduplicados no estado incremental (`int_settlements`), lendo só as entregas novas.
4. `fct_settlements` incremental e `merchant_summary` só no job diário.
5. Job de 15 min com `dbt run`: todos os testes vão para o job diário.

| Camada | Passo | GB por execução |
|---|---|---|
| bronze | eventos novos de hoje e ontem, nos 2 modelos | 1,2 |
| bronze | entregas novas de repasse | 0,1 |
| prata | `int_settlements`: estado salvo e MERGE na janela de 35 dias | 2,2 |
| prata | `int_transactions`: estado salvo e MERGE na janela de 35 dias | 13,0 |
| prata | `int_transactions`: repasses da janela (36 dias) | 1,1 |
| prata | histórico: estado salvo e MERGE na janela | 14,4 |
| ouro | `fct_transactions`: leitura da int e MERGE na janela | 15,5 |
| ouro | histórico: idem | 14,9 |
| ouro | `fct_settlements` incremental | 2,8 |
| todas | consultas das 7 marcas d'água, só na janela | 2,2 |

Somando, o job de 15 min dá ~US$ 1.100/mês, o diário ~US$ 200/mês (com todos os testes) e os
full refresh ~US$ 2. A conta do diário é conservadora: supõe a leitura completa da primeira
versão.

### Economia de escala: o que muda com o histórico

| Histórico | Legado | Refatorado | Diferença |
|---|---|---|---|
| 90 dias | ~US$ 570/mês | ~US$ 1.200/mês | +US$ 630 |
| 180 dias | ~US$ 1.130/mês | ~US$ 1.300/mês | +US$ 170 |
| 365 dias | ~US$ 2.300/mês | ~US$ 1.500/mês | −US$ 800 |
| 730 dias | ~US$ 4.590/mês | ~US$ 1.900/mês | −US$ 2.690 |

O job de 15 min, que roda 96 vezes por dia, lê só a janela de 35 dias: custa ~US$ 1.100/mês com
qualquer tamanho de histórico. Só o job diário cresce. Cada mês a mais de histórico soma
~US$ 190/mês ao legado e ~US$ 33/mês ao refatorado.

**Leitura honesta.** Com 6 meses de histórico, o custo é equivalente ao do legado, e com menos
de ~7 meses o refatorado custa um pouco mais. O ponto é a curva: o legado dobra a cada vez que
o histórico dobra, e é essa a explicação mais provável para a conta ter triplicado. O
refatorado quase não cresce. O ganho principal continua sendo números corretos e atualização
a cada 15 min com testes; o custo deixa de ser um problema que piora todo mês.

Uma versão anterior deste documento estimava ~US$ 20 a 30/mês. Aquela conta só considerava a
leitura do raw e supunha poda de partição com a marca d'água por subconsulta, que o BigQuery
não faz.

## Operação

- Rebuild completo a cada execução → incremental dentro do SLO de 15 min do dbt. Atraso ponta
  a ponta p95 de 40,5 min, dominado pelo ingestor (p95 de 29 min)
  ([ADR-06 D6.3](docs/adr/06-etapa-6-extra-custo-e-orquestracao.md)).
- Uma transação que escapa da janela incremental é acusada e corrigida em até 24h pela
  reconciliação diária.
- 133 testes sobre 17 modelos (todos no job diário), prova da invariante (incremental = full refresh) na CI e SQL
  validado para BigQuery sem conexão.

## Ordem de importância

1. Receita de taxas correta (era quase o triplo).
2. Números estáveis entre execuções.
3. Custo de BigQuery que quase não cresce com o histórico (economia de escala).
4. Chargeback visível por lojista.
5. Vendas no dia certo (fuso de Brasília).
6. Conciliação dos R$ 9 mil repassados de vendas já desfeitas.
7. Dados em quase tempo real.
