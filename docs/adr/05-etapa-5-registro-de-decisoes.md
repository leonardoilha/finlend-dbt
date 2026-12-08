# ADR-05: Etapa 5 — Documento de decisões

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Entrega:** [README](../../README.md) (Parte 5), estes ADRs, [`.github/workflows/ci.yml`](../../.github/workflows/ci.yml)
- **Origem no laboratório:** ADRs [0001](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0001-registrar-decisoes-em-adrs.md) e [0009](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0009-ci-com-prova-da-invariante.md), a seção "Uso de IA" do README do laboratório e a revisão "como avaliador" feita lá

## O que a etapa pede

No README: o processo, as decisões sobre ambiguidades, o uso de IA (ferramentas, para quê e onde
a resposta estava errada ou insuficiente) e o que faria com mais tempo, em ordem.

## Regra de decisão

> **O README responde cada parte em poucas linhas e com o número que a sustenta; a justificativa
> completa fica versionada aqui, junto com o código; e as garantias (testes, invariante, dialeto)
> são reexecutadas na CI, não dependem de alguém lembrar.**

## Mapa de decisões

```mermaid
flowchart TD
    O{"Onde registrar<br/>as decisões?"} -->|"um ADR por discussão<br/>(laboratório)"| X1["20 ADRs, ~27 mil palavras:<br/>pesado para avaliar"]
    O -->|"só README"| X2["sem alternativas<br/>nem números"]
    O -->|"README curto +<br/>um ADR por etapa"| OK1["D5.1"]
    G{"Como garantir que<br/>nada regrida?"} -->|"rodar à mão"| X3["depende de disciplina"]
    G -->|"CI: build, invariante,<br/>camadas e dialeto"| OK2["D5.2"]
    I{"Como descrever<br/>o uso de IA?"} -->|"como foi: o que a IA fez,<br/>o que o Leonardo decidiu<br/>e os erros da IA"| OK3["D5.3"]
    class OK1,OK2,OK3 escolhida
    class X1,X2,X3 descartada
    classDef escolhida fill:#d4edda,stroke:#2e7d32,color:#1b5e20
    classDef descartada fill:#fde2e1,stroke:#c62828,color:#b71c1c
```

Verde: escolha (com a decisão deste ADR). Vermelho: alternativa descartada, com o número que a descartou.

## Decisões

### D5.1 — README curto + um ADR por etapa

| Escolha | Descartadas | Por quê |
|---|---|---|
| README com as respostas; ADRs por etapa com regra, alternativas e números | Só README; wiki externa; um ADR por discussão (como no laboratório) | O enunciado pede "profundidade de raciocínio mais que volume". No laboratório havia 20 ADRs e ~27 mil palavras de markdown: bom para decidir, pesado para avaliar. Por etapa, o avaliador encontra a resposta de cada parte num lugar só |

A revisão do laboratório como avaliador também achou contradições entre documentos (o diagnóstico
dizia que o fato guardava colunas UTC; a lista de testes estava desatualizada). Menos documentos
com uma fonte por assunto reduzem esse risco. Origem: lab 0001 e a revisão.

### D5.2 — CI com build, invariante e dialeto em cada push

**Escolha.** GitHub Actions, tudo em DuckDB, sem segredo: carrega o lote 1, `dbt build`,
`checar_camadas.py`, `provar_invariante.py`, `demonstrar_reconciliacao.py` e, em job separado,
`validar_bigquery.py`.

| Descartada | Por quê |
|---|---|
| Rodar à mão | Depende de disciplina |
| Slim CI da dbt Cloud | É o alvo em produção, mas exige conta; aqui o projeto inteiro roda em minutos |
| Comparar o texto de `resultados/` | O MetricFlow imprime cabeçalhos que mudam entre versões; geraria falso alarme |

Origem: lab 0009.

### D5.3 — Uso de IA descrito como foi

**Escolha.** A seção diz o que a IA fez (perfilou os dados, escreveu a primeira versão de modelos,
testes, scripts e documentos e rodou as verificações) e o que o Leonardo fez (questionou cada
decisão pedindo os números, escolheu entre as alternativas e mudou o rumo em vários pontos), e
lista as respostas da IA que estavam erradas e como apareceram.

## Critério de sucesso

Cada parte do enunciado tem resposta no README e um ADR com a regra de decisão; a CI passa.
