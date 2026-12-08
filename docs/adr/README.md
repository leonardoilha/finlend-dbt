# Decisões por etapa (ADRs)

Um ADR por etapa do desafio. Cada um diz o que a etapa pede, a **regra de decisão** usada para
resolvê-la, as decisões tomadas com as alternativas descartadas e os números que as sustentam,
o critério de sucesso verificado e as suposições que ainda dependem do negócio.

| ADR | Etapa | Regra de decisão |
|---|---|---|
| [ADR-01](01-etapa-1-diagnostico.md) | 1. Diagnóstico | Ler os dados antes do código, medir cada problema rodando o legado e ordenar pelo dano a um número publicado |
| [ADR-02](02-etapa-2-refatoracao.md) | 2. Refatoração seletiva | Corrigir o que muda número publicado em silêncio e o que bloqueia as Partes 3 e 4; cada regra fica num lugar só e tem teste |
| [ADR-03](03-etapa-3-camada-semantica.md) | 3. Camada semântica | Toda ambiguidade vira definição explícita na métrica, com regra padrão auditável; cada resposta é conferida com SQL independente |
| [ADR-04](04-etapa-4-incremental-near-real-time.md) | 4. Near real time | O estado é uma dobra idempotente dos eventos, então incremental = full refresh por construção; o que escapa da janela é acusado e corrigido em até 24h |
| [ADR-05](05-etapa-5-registro-de-decisoes.md) | 5. Documento de decisões | README curto com a resposta de cada parte; justificativa versionada aqui; garantias reexecutadas na CI |
| [ADR-06](06-etapa-6-extra-custo-e-orquestracao.md) | 6. Extra | Custo, porque sai direto da leitura do legado e já é resolvido pelas Partes 2 e 4; a orquestração entra só no que a Parte 4 depende |

Cada ADR abre a seção de decisões com um **mapa de decisões**: as perguntas da etapa, as
alternativas descartadas (em vermelho, com o número que as descartou) e a escolha (em verde).

```mermaid
flowchart LR
    P1["1. Diagnóstico<br/>medido no lote 1"] --> P2["2. Refatorar<br/>top 3 problemas"]
    P2 --> P3["3. Camada semântica<br/>para o agente"]
    P2 --> P4["4. Incremental<br/>15 min"]
    P4 --> P3
    P3 --> P5["5. Decisões<br/>README + ADRs"]
    P4 --> P6["6. Extra: custo<br/>e orquestração"]
```

## Origem das decisões

As decisões foram construídas e discutidas uma a uma num repositório de laboratório,
[`leonardoilha/finlend-dbt-refatorado`](https://github.com/leonardoilha/finlend-dbt-refatorado),
com um ADR por discussão (20 no total). Aqui elas estão consolidadas por etapa. Cada decisão
cita o ADR de origem do laboratório. Quando uma decisão mudou de rumo lá, este repositório
traz só a versão final e registra a anterior como alternativa descartada:

| ADR do laboratório | Virou | Situação |
|---|---|---|
| 0001 Registrar decisões em ADRs | ADR-05 (D5.1) | consolidado |
| 0002 Estilo academy-dbt · 0011 Sem prefixos de coluna | ADR-02 (D2.8) | consolidados |
| 0003 Grão e status atual | ADR-02 (D2.1) | consolidado |
| 0004 Receita = taxas no repasse | ADR-02 (D2.3) | consolidado |
| 0005 Datas em Brasília e relógio | ADR-02 (D2.5) e ADR-03 (D3.4) | consolidado |
| 0006 Incremental por `_ingested_at` | ADR-04 (D4.1, D4.2) | consolidado, com os números corrigidos pelo 0016 |
| 0007 Camada semântica em MetricFlow | ADR-03 (D3.1, D3.2, D3.5) | consolidado; a regra de chargeback dele foi substituída |
| 0008 Orquestração em três cadências | ADR-06 (D6.3) | substituído pelo 0018; aparece como alternativa descartada |
| 0009 CI com prova da invariante | ADR-05 (D5.2) | consolidado |
| 0010 Merchants SCD 1 | ADR-02 (D2.7) | consolidado |
| 0012 Histórico de status | ADR-02 (D2.2) | consolidado |
| 0013 Mesmo código DuckDB e BigQuery | ADR-04 (D4.6) | consolidado |
| 0014 Taxa em risco | ADR-02 (D2.4) | consolidado |
| 0015 UTC na intermediate · 0019 Medalhão | ADR-02 (D2.6) | consolidados |
| 0016 Reconciliação diária | ADR-04 (D4.4) | consolidado |
| 0017 Chargeback: agente pergunta | ADR-03 (D3.3) | substituído pelo 0020; aparece como alternativa descartada |
| 0018 dbt Cloud, SLO e MERGE de 35 dias | ADR-04 (D4.5) e ADR-06 (D6.3) | consolidado |
| 0020 Chargeback oficial por evento | ADR-03 (D3.3) | consolidado |

Os links de origem apontam para o commit
[`73d0699`](https://github.com/leonardoilha/finlend-dbt-refatorado/tree/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr)
do laboratório, para não mudarem se ele continuar evoluindo.

## Decisão nova

Copie o formato de um ADR existente. Se a decisão pertence a uma etapa, acrescente uma seção
`D<etapa>.<n>` ao ADR dela; se muda uma decisão já aceita, mantenha a anterior como
alternativa descartada, com o motivo e a data da troca.
