# ADR-01: Etapa 1 — Diagnóstico do legado

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Entrega:** [`docs/diagnostico.md`](../diagnostico.md), [`analyses/diagnostico_lote1.sql`](../../analyses/diagnostico_lote1.sql), [`legacy/`](../../legacy/), [`scripts/demonstrar_nao_determinismo.py`](../../scripts/demonstrar_nao_determinismo.py)
- **Origem no laboratório:** roadmap, etapas 0 e 1 ([`roadmap_decisoes.md`](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/roadmap_decisoes.md)) e o diagnóstico do laboratório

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

## Mapa de decisões

```mermaid
flowchart TD
    I{"Por onde começar?"} -->|"ler o legado e corrigir<br/>o que parece errado"| X1["armadilhas dos dados<br/>ficam invisíveis"]
    I -->|"perfilar os parquets"| OK1["D1.1: 156 reentregas,<br/>212 fora de ordem,<br/>17 repasses antes da venda"]
    M{"Como provar<br/>cada problema?"} -->|"opinião lendo o SQL"| X2["não convence"]
    M -->|"rodar o legado e medir"| OK2["D1.2: R$ 612 mil ou<br/>R$ 530 mil no mesmo dado"]
    A{"Muda um número<br/>publicado?"} -->|"sim, em silêncio,<br/>e outros dependem dele"| OK3["D1.3: top 3 = grão/status,<br/>fan-out de taxa, fuso"]
    A -->|"sim, no mesmo fato"| OK4["corrigido junto:<br/>receita, chargeback"]
    A -->|"não: custo"| OK5["resolvido pela<br/>Parte 4 e extra"]
    D{"amount_cents / 100<br/>é divisão inteira?"} -->|"sim, crítico"| X3["falso: / devolve FLOAT64"]
    D -->|"não: dinheiro em float"| OK6["D1.4: baixa gravidade"]
    class OK1,OK2,OK3,OK4,OK5,OK6 escolhida
    class X1,X2,X3 descartada
    classDef escolhida fill:#d4edda,stroke:#2e7d32,color:#1b5e20
    classDef descartada fill:#fde2e1,stroke:#c62828,color:#b71c1c
```

Verde: escolha (com a decisão deste ADR). Vermelho: alternativa descartada, com o número que a descartou.

## Decisões

### D1.1 — Começar pelos dados, não pelo código

| Escolha | Descartada | Por quê |
|---|---|---|
| Perfilar os parquets primeiro | Ler o legado e corrigir o que parece errado | As armadilhas que mudam número não estão no enunciado. Só aparecem nos dados |

O que o perfil achou no lote 1: **156** reentregas exatas de evento, **212** transações em que a
última linha que chegou não é o último evento, **17** repasses que chegam antes da transação e,
no lote 2, **3** merchants renomeados. Cada um virou decisão nas etapas 2 e 4.

### D1.2 — Diagnosticar por medida, não por opinião

| Escolha | Descartada | Por quê |
|---|---|---|
| Rodar o legado no DuckDB e medir | Listar problemas lendo o SQL | "Os números nunca batem" só convence com número |

A prova mais forte veio daí: o mesmo lote 1, com as linhas em outra ordem física, dá
**R$ 612.319,35** ou **R$ 530.568,51** de "receita" (correto: R$ 571.443,93). São R$ 81,7 mil de
oscilação entre execuções, sem mudar um dado.

### D1.3 — Ordenar por gravidade no número de negócio

| Escolha | Descartadas | Por quê |
|---|---|---|
| Gravidade no número publicado, depois dependência | Ordem do código; gravidade técnica | É o que o leitor do relatório sente |

Aplicada aos 12 problemas:

| Pergunta | Resposta | Problemas |
|---|---|---|
| Muda número publicado em silêncio e outros dependem dele? | Top 3 da Parte 2 | 1 grão/status (R$ 81,7 mil de oscilação), 2 fan-out de taxa (2,93x), 3 fuso (20,9% das vendas no dia errado) |
| Muda número, mas sai do mesmo fato? | Corrigido junto | 4 definição de receita, 5 taxa de chargeback (0 no legado, 85 de verdade) |
| Custa caro, mas não engana ninguém? | Fora do top 3, resolvido pela Parte 4 | 6 custo |
| Higiene e confiabilidade | Corrigido onde foi barato | 7 a 12 |

### D1.4 — `amount_cents / 100` não é divisão inteira

| Escolha | Descartada | Por quê |
|---|---|---|
| Rebaixar para baixa gravidade (problema 10, dinheiro em ponto flutuante) | Tratar como crítico, que é o diagnóstico mais comum para esse código | No BigQuery e no DuckDB, `/` entre inteiros devolve FLOAT64. O erro real é de centavos: a soma dá 1.428.378,5899999898 em vez de 1.428.378,59 |

A primeira resposta da IA foi o diagnóstico comum (divisão inteira). Foi testado e descartado.

## Critério de sucesso

Cada um dos 12 problemas tem impacto medido e consulta reproduzível em
`analyses/diagnostico_lote1.sql`; os 3 primeiros são os corrigidos na Parte 2.

## Suposições

- A cópia do legado no DuckDB reproduz o comportamento do BigQuery. No BigQuery o `row_number`
  sem desempate é não determinístico de verdade (depende dos slots); o DuckDB só o reproduz quando
  a ordem física muda, que é o que o script de demonstração faz.
