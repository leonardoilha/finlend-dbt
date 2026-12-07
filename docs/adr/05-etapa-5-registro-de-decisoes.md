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

| Descartada | Por quê |
|---|---|
| Apresentar a IA só como orquestradora, sem dizer que escreveu o código | Não é o que aconteceu, e o enunciado avisa que "copiar e colar sem revisar será perceptível". A divisão real é mais forte: mostra o critério de quem decidiu |

**Pendente:** a seção precisa da revisão final do Leonardo antes da entrega.

## Critério de sucesso

Cada parte do enunciado tem resposta no README e um ADR com a regra de decisão; a CI passa.
