# ADR004: Tratar `amount_cents / 100` como dinheiro em ponto flutuante, não divisão inteira

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [1. Diagnóstico](README.md)
- **Implementação:** problema 10 em [`docs/diagnostico.md`](../diagnostico.md); conversão em `DECIMAL` nas macros de [`macros/status.sql`](../../macros/status.sql)

## Contexto

O legado converte centavos em reais com `amount_cents / 100`. O diagnóstico mais comum para
esse código, e a primeira resposta da IA, é "divisão inteira, perde os centavos", o que o
tornaria crítico.

## Decisão

Classificar como problema 10, de baixa gravidade: dinheiro em ponto flutuante.

## Motivo

Foi testado. No BigQuery e no DuckDB, `/` entre inteiros devolve FLOAT64, então não há divisão
inteira. O erro real é de centavos: a soma dá 1.428.378,5899999898 em vez de 1.428.378,59.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Tratar como crítico (divisão inteira) | Falso nos dois motores; ocuparia uma vaga do top 3 com um problema que não existe |

## Impactos

**Positivos.**
- A vaga do top 3 fica com problemas que de fato mudam número publicado.
- O caso entra no "Uso de IA" do README como resposta errada da IA, detectada por teste.

**Negativos e riscos.**
- O erro de ponto flutuante continua sendo corrigido (valores em `DECIMAL`), mas com prioridade
  menor; quem lê só a lista de críticos não o vê.
