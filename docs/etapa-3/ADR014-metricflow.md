# ADR014: Camada semântica em MetricFlow, dentro do projeto dbt

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [3. Camada semântica](README.md)
- **Implementação:** [`semantic/`](../../semantic/), [`scripts/perguntas_semanticas.sh`](../../scripts/perguntas_semanticas.sh)
- **Origem no laboratório:** [0007](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0007-camada-semantica-metricflow.md)

## Contexto

O enunciado pede um modelo semântico em Cube ou MetricFlow, com medidas, filtros, tempo com
fuso, grão e joins, para um agente de IA responder perguntas de negócio. O avaliador precisa
reproduzir as respostas.

## Decisão

MetricFlow no próprio projeto dbt, rodando no DuckDB, sobre os marts: semantic models
`transactions`, `settlements`, `merchants` e `reference_dates` (relógio). Todos os joins são
muitos-para-um, no sentido fato → dimensão.

## Motivo

Sem servidor: `mf query --explain` mostra o SQL gerado e o avaliador reproduz tudo com um
script. Joins só fato → dimensão tornam o fan-out impossível de gerar.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Cube | Precisa de servidor; reprodução mais difícil. Seria a escolha com uma API para o agente já em produção |
| Views SQL "amigáveis" | São SQL livre com outro nome; não impedem join ou filtro errado |

## Impactos

**Positivos.**
- Métricas versionadas junto dos modelos; o mesmo `dbt build` valida tudo.
- O SQL gerado é auditável pergunta a pergunta ([`resultados/`](../../resultados/)).

**Negativos e riscos.**
- Sem API pronta para o agente em produção: seria preciso a Semantic Layer da dbt Cloud ou
  outro servidor.
- O MetricFlow tem limitações próprias, como o filtro de métrica que ignora o intervalo
  ([ADR022](ADR022-corte-de-2-sobre-o-resultado.md)).
- A saída do `mf` muda cabeçalhos entre versões, o que impede comparar o texto dos resultados
  na CI ([ADR031](../etapa-5/ADR031-ci-com-build-invariante-e-dialeto.md)).
