# Etapa 1: Diagnóstico do legado

- **Entrega:** [`docs/diagnostico.md`](../diagnostico.md), [`analyses/diagnostico_lote1.sql`](../../analyses/diagnostico_lote1.sql), [`legacy/`](../../legacy/), [`scripts/demonstrar_nao_determinismo.py`](../../scripts/demonstrar_nao_determinismo.py)

## O que a etapa pede

Listar o que está errado no legado, do mais grave ao menos grave, com o impacto real
(de preferência mostrado numa consulta no lote 1) e como corrigir. O enunciado avisa que quer
"leitura crítica e priorização", não tudo corrigido em código.

## Regra de decisão

> **Ler os dados antes do código, medir cada problema rodando o legado e ordenar pelo dano a um
> número publicado.** Um erro que quebra o build é visto na hora; um número errado é publicado e
> ninguém percebe. Empate se desfaz pelo que bloqueia outras etapas.

## Como foi resolvida

Os parquets foram perfilados antes de abrir o SQL, o legado foi adaptado ao DuckDB só no dialeto
(`models/legacy/`, desligado por padrão) e cada problema ganhou um número. Resultado: 12
problemas, 2 críticos, 4 altos, 4 médios e 2 baixos.

## Decisões

| ADR | Decisão |
|---|---|
| [ADR001](ADR001-perfilar-dados-antes-do-codigo.md) | Perfilar os dados antes de ler o código legado |
| [ADR002](ADR002-diagnostico-por-medida.md) | Diagnosticar rodando o legado e medindo cada problema |
| [ADR003](ADR003-priorizar-pelo-numero-publicado.md) | Priorizar os problemas pelo dano a um número publicado |
| [ADR004](ADR004-dinheiro-em-float-baixa-gravidade.md) | Tratar `amount_cents / 100` como dinheiro em ponto flutuante, não divisão inteira |

## Mapa de decisões

```mermaid
flowchart TD
    I{"Por onde começar?"} -->|"ler o legado e corrigir<br/>o que parece errado"| X1["armadilhas dos dados<br/>ficam invisíveis"]
    I -->|"perfilar os parquets"| OK1["ADR001: 156 reentregas,<br/>212 fora de ordem,<br/>17 repasses antes da venda"]
    M{"Como provar<br/>cada problema?"} -->|"opinião lendo o SQL"| X2["não convence"]
    M -->|"rodar o legado e medir"| OK2["ADR002: R$ 612 mil ou<br/>R$ 530 mil no mesmo dado"]
    A{"Muda um número<br/>publicado?"} -->|"sim, em silêncio,<br/>e outros dependem dele"| OK3["ADR003: top 3 = grão/status,<br/>fan-out de taxa, fuso"]
    A -->|"sim, no mesmo fato"| OK4["corrigido junto:<br/>receita, chargeback"]
    A -->|"não: custo"| OK5["resolvido pela<br/>Parte 4 e extra"]
    D{"amount_cents / 100<br/>é divisão inteira?"} -->|"sim, crítico"| X3["falso: / devolve FLOAT64"]
    D -->|"não: dinheiro em float"| OK6["ADR004: baixa gravidade"]
    class OK1,OK2,OK3,OK4,OK5,OK6 escolhida
    class X1,X2,X3 descartada
    classDef escolhida fill:#d4edda,stroke:#2e7d32,color:#1b5e20
    classDef descartada fill:#fde2e1,stroke:#c62828,color:#b71c1c
```

Verde: escolha (com o ADR). Vermelho: alternativa descartada, com o número que a descartou.

## Critério de sucesso

Cada um dos 12 problemas tem impacto medido e consulta reproduzível em
`analyses/diagnostico_lote1.sql`; os 3 primeiros são os corrigidos na Parte 2.

## Suposições

- A cópia do legado no DuckDB reproduz o comportamento do BigQuery. No BigQuery o `row_number`
  sem desempate é não determinístico de verdade (depende dos slots); o DuckDB só o reproduz quando
  a ordem física muda, que é o que o script de demonstração faz.
