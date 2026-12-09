# Etapa 5: Documento de decisões

- **Entrega:** [README](../../README.md) (Parte 5), estes ADRs, [`.github/workflows/ci.yml`](../../.github/workflows/ci.yml)

## O que a etapa pede

No README: o processo, as decisões sobre ambiguidades, o uso de IA (ferramentas, para quê e onde
a resposta estava errada ou insuficiente) e o que faria com mais tempo, em ordem.

## Regra de decisão

> **O README responde cada parte em poucas linhas e com o número que a sustenta; a justificativa
> completa fica versionada aqui, um ADR por decisão, junto com o código; e as garantias (testes,
> invariante, dialeto) são reexecutadas na CI, não dependem de alguém lembrar.**

## Decisões

| ADR | Decisão |
|---|---|
| [ADR030](ADR030-registro-de-decisoes.md) | README curto e um ADR por decisão, agrupados por etapa |
| [ADR031](ADR031-ci-com-build-invariante-e-dialeto.md) | CI com build, invariante, camadas e dialeto em cada push |
| [ADR032](ADR032-uso-de-ia-descrito-como-foi.md) | Descrever o uso de IA como foi |

## Mapa de decisões

```mermaid
flowchart TD
    O{"Onde registrar<br/>as decisões?"} -->|"um ADR por discussão<br/>(laboratório)"| X1["20 ADRs, ~27 mil palavras:<br/>pesado para avaliar"]
    O -->|"só README"| X2["sem alternativas<br/>nem números"]
    O -->|"um ADR por etapa,<br/>várias decisões"| X4["ADR deixa de ser<br/>uma decisão"]
    O -->|"README curto +<br/>um ADR por decisão,<br/>pastas por etapa"| OK1["ADR030"]
    G{"Como garantir que<br/>nada regrida?"} -->|"rodar à mão"| X3["depende de disciplina"]
    G -->|"CI: build, invariante,<br/>camadas e dialeto"| OK2["ADR031"]
    I{"Como descrever<br/>o uso de IA?"} -->|"como foi: o que a IA fez,<br/>o que o Leonardo decidiu<br/>e os erros da IA"| OK3["ADR032"]
    class OK1,OK2,OK3 escolhida
    class X1,X2,X3,X4 descartada
    classDef escolhida fill:#d4edda,stroke:#2e7d32,color:#1b5e20
    classDef descartada fill:#fde2e1,stroke:#c62828,color:#b71c1c
```

Verde: escolha (com o ADR). Vermelho: alternativa descartada, com o motivo.

## Critério de sucesso

Cada parte do enunciado tem resposta no README e as decisões que a sustentam em ADRs; a CI passa.
