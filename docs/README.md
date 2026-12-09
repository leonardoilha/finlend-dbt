# Decisões de arquitetura (ADRs)

Um ADR por decisão, agrupados numa pasta por etapa do desafio e numerados em sequência
(ADR001, ADR002...). Cada ADR traz o contexto, a decisão, o motivo, as alternativas
consideradas com o porquê de não terem sido escolhidas e os impactos positivos e negativos.
O `README.md` de cada etapa traz o que o enunciado pede, a regra de decisão da etapa, o mapa
de decisões, o critério de sucesso e as suposições. Por que esse formato:
[ADR030](etapa-5/ADR030-registro-de-decisoes.md).

| Etapa | Regra de decisão | ADRs |
|---|---|---|
| [1. Diagnóstico](etapa-1/README.md) | Ler os dados antes do código, medir cada problema rodando o legado e ordenar pelo dano a um número publicado | ADR001 a ADR004 |
| [2. Refatoração seletiva](etapa-2/README.md) | Corrigir o que muda número publicado em silêncio e o que bloqueia as Partes 3 e 4; cada regra fica num lugar só e tem teste | ADR005 a ADR013 |
| [3. Camada semântica](etapa-3/README.md) | Toda ambiguidade vira definição explícita na métrica, com regra padrão auditável; cada resposta é conferida com SQL independente | ADR014 a ADR023 |
| [4. Near real time](etapa-4/README.md) | O estado é uma dobra idempotente dos eventos, então incremental = full refresh por construção; o que escapa da janela é acusado e corrigido em até 24h | ADR024 a ADR029 |
| [5. Documento de decisões](etapa-5/README.md) | README curto com a resposta de cada parte; justificativa versionada, um ADR por decisão; garantias reexecutadas na CI | ADR030 a ADR032 |
| [6. Extra](etapa-6/README.md) | Custo, porque sai direto da leitura do legado e já é resolvido pelas Partes 2 e 4; a orquestração entra só no que a Parte 4 depende | ADR033 a ADR039 |

```mermaid
flowchart LR
    P1["1. Diagnóstico<br/>medido no lote 1"] --> P2["2. Refatorar<br/>top 3 problemas"]
    P2 --> P3["3. Camada semântica<br/>para o agente"]
    P2 --> P4["4. Incremental<br/>15 min"]
    P4 --> P3
    P3 --> P5["5. Decisões<br/>README + ADRs"]
    P4 --> P6["6. Extra: custo<br/>e orquestração"]
```

O diagnóstico completo da Etapa 1 está em [`diagnostico.md`](diagnostico.md).

## Origem das decisões

As decisões foram construídas e discutidas uma a uma num repositório de laboratório,
[`leonardoilha/finlend-dbt-refatorado`](https://github.com/leonardoilha/finlend-dbt-refatorado),
com um ADR por discussão (20 no total). Aqui está só a versão final de cada decisão; quando uma
decisão mudou de rumo lá, a anterior aparece como alternativa descartada:

| ADR do laboratório | Virou | Situação |
|---|---|---|
| 0001 Registrar decisões em ADRs | ADR030 | consolidado e revisto em 2026-12-09 (um ADR por decisão) |
| 0002 Estilo academy-dbt · 0011 Sem prefixos de coluna | ADR012 · ADR013 | consolidados |
| 0003 Grão e status atual | ADR005 | consolidado |
| 0004 Receita = taxas no repasse | ADR007 | consolidado |
| 0005 Datas em Brasília e relógio | ADR009, ADR020 e ADR021 | consolidado |
| 0006 Incremental por `_ingested_at` | ADR024, ADR025 e ADR026 | consolidado, com os números corrigidos pelo 0016 |
| 0007 Camada semântica em MetricFlow | ADR014 a ADR018, ADR022 e ADR023 | consolidado; a regra de chargeback dele foi substituída |
| 0008 Orquestração em três cadências | ADR035 | substituído pelo 0018; aparece como alternativa descartada |
| 0009 CI com prova da invariante | ADR031 | consolidado |
| 0010 Merchants SCD 1 | ADR011 | consolidado |
| 0012 Histórico de status | ADR006 | consolidado |
| 0013 Mesmo código DuckDB e BigQuery | ADR029 | consolidado |
| 0014 Taxa em risco | ADR008 | consolidado |
| 0015 UTC na intermediate · 0019 Medalhão | ADR010 | consolidados |
| 0016 Reconciliação diária | ADR027 | consolidado |
| 0017 Chargeback: agente pergunta | ADR019 | substituído pelo 0020; aparece como alternativa descartada |
| 0018 dbt Cloud, SLO e MERGE de 35 dias | ADR028, ADR035, ADR036 e ADR037 | consolidado |
| 0020 Chargeback oficial por evento | ADR019 | consolidado |

ADR038 e ADR039 foram decididos neste repositório, depois da consolidação. Os links de origem
apontam para o commit
[`73d0699`](https://github.com/leonardoilha/finlend-dbt-refatorado/tree/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr)
do laboratório, para não mudarem se ele continuar evoluindo.

## Decisão nova

Crie um ADR com o próximo número na pasta da etapa a que a decisão pertence, no formato dos
existentes (contexto, decisão, motivo, alternativas consideradas, impactos), e acrescente-o à
tabela do `README.md` da etapa. Se a decisão muda uma já aceita, edite o ADR existente: a versão
anterior vira alternativa descartada, com o motivo e a data da troca.
