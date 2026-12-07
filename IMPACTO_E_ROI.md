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

## Custo de BigQuery (estimativa)

Cenário ilustrativo: 1 milhão de transações por dia, 6 meses de histórico, US$ 6,25 por TiB
lido (on-demand), execução a cada 15 minutos.

| | Legado (rebuild a cada execução) | Refatorado (incremental + reconciliação diária) |
|---|---|---|
| Leitura do raw por execução | ~90 GB (histórico inteiro) | ≤ 1 GB (partição de hoje e de ontem) |
| Volume lido por dia | ~8,6 TB | dezenas de GB + ~66 GB da reconciliação |
| Custo mensal | ~US$ 1.470 | ~US$ 20 a 30 |

Conta do legado: ~8,6 TB/dia × 30 dias ≈ 235 TiB/mês × US$ 6,25 ≈ US$ 1.470. Economia
estimada: **~US$ 1.440 por mês (~US$ 17 mil por ano)**. As causas do custo estão na
[Parte 6 do README](README.md#parte-6-extra--custo-do-bigquery) e o custo da reconciliação no
[ADR-04 D4.4](docs/adr/04-etapa-4-incremental-near-real-time.md).

## Operação

- Rebuild completo a cada execução → incremental dentro do SLO de 15 min do dbt. Atraso ponta
  a ponta p95 de 40,5 min, dominado pelo ingestor (p95 de 29 min)
  ([ADR-06 D6.3](docs/adr/06-etapa-6-extra-custo-e-orquestracao.md)).
- Uma transação que escapa da janela incremental é acusada e corrigida em até 24h pela
  reconciliação diária.
- 132 testes sobre 16 modelos, prova da invariante (incremental = full refresh) na CI e SQL
  validado para BigQuery sem conexão.

## Ordem de importância

1. Receita de taxas correta (era quase o triplo).
2. Números estáveis entre execuções.
3. Custo de BigQuery.
4. Chargeback visível por lojista.
5. Vendas no dia certo (fuso de Brasília).
6. Conciliação dos R$ 9 mil repassados de vendas já desfeitas.
7. Dados em quase tempo real.
