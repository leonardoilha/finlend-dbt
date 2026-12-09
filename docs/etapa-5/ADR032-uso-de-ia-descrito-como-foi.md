# ADR032: Descrever o uso de IA como foi

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [5. Documento de decisões](README.md)
- **Implementação:** seção "Uso de IA" do [README](../../README.md#uso-de-ia)
- **Origem no laboratório:** seção "Uso de IA" do README do laboratório

## Contexto

O enunciado pede, no README, as ferramentas de IA usadas, para quê, e onde a resposta estava
errada ou insuficiente. O trabalho foi feito em par com o Claude.

## Decisão

A seção diz o que a IA fez (perfilou os dados, escreveu a primeira versão de modelos, testes,
scripts e documentos e rodou as verificações) e o que o Leonardo fez (questionou cada decisão
pedindo os números, escolheu entre as alternativas e mudou o rumo em vários pontos), e lista as
respostas da IA que estavam erradas e como apareceram.

## Motivo

É o que o enunciado pede e o que o avaliador consegue conferir: cada mudança de rumo tem ADR, e
cada resposta errada da IA tem o número que a derrubou (por exemplo,
[ADR004](../etapa-1/ADR004-dinheiro-em-float-baixa-gravidade.md) e
[ADR025](../etapa-4/ADR025-janela-ingested-at-3h.md)).

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Listar só as ferramentas usadas | Não responde onde a IA errou, que o enunciado pede |
| Descrever a divisão do trabalho de forma genérica, sem dizer quem fez o quê | O avaliador não conseguiria separar o julgamento do candidato da execução da IA |

## Impactos

**Positivos.**
- A seção é verificável contra os ADRs e o histórico.
- Mostra o critério usado para aceitar ou recusar uma resposta da IA.

**Negativos e riscos.**
- Deixa explícito que a primeira versão do código foi escrita pela IA; o avaliador julga a
  condução e as decisões, não a digitação.
