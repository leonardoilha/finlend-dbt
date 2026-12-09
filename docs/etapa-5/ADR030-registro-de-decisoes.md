# ADR030: README curto e um ADR por decisão, agrupados por etapa

- **Status:** Aceita · **Data:** 2026-12-09 (revisa a versão de 2026-12-07) · **Decisor:** Leonardo
- **Etapa:** [5. Documento de decisões](README.md)
- **Implementação:** [README](../../README.md) (Parte 5), [`docs/`](../README.md)
- **Origem no laboratório:** [0001](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0001-registrar-decisoes-em-adrs.md) e a revisão "como avaliador" feita lá

## Contexto

O enunciado pede, no README, o processo, as decisões sobre ambiguidades, o uso de IA e o que
faria com mais tempo, e diz que quer "profundidade de raciocínio mais que volume". No
laboratório havia 20 ADRs, um por discussão, incluindo os substituídos, e ~27 mil palavras de
markdown. A primeira versão deste repositório consolidou tudo em 6 ADRs, um por etapa, cada um
com várias decisões (D1.1, D2.3...).

## Decisão

- O README responde cada parte em poucas linhas e com o número que a sustenta.
- Cada decisão de arquitetura é um ADR próprio, numerado em sequência (ADR001, ADR002...), em
  `docs/etapa-N/`, com contexto, decisão, motivo, alternativas consideradas e impactos
  positivos e negativos.
- Cada etapa tem um `README.md` com o que o enunciado pede, a regra de decisão, o mapa de
  decisões, o critério de sucesso e as suposições.
- Só a versão final de cada decisão vira ADR; a versão anterior aparece como alternativa
  descartada.

## Motivo

Um ADR deve registrar uma decisão; com várias decisões no mesmo arquivo, o motivo, as
alternativas e os impactos de cada uma ficavam misturados e alguns impactos nem eram escritos.
Agrupar por etapa mantém o que o avaliador precisa: a resposta de cada parte num lugar só.
Trazer só a versão final evita o volume e as contradições achadas no laboratório (o diagnóstico
dizia que o fato guardava colunas UTC; a lista de testes estava desatualizada).

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Um ADR por etapa, com várias decisões (versão de 2026-12-07) | Um ADR com várias decisões deixa de ser um registro de decisão; impactos de cada uma não ficavam explícitos. Trocado a pedido do Leonardo em 2026-12-09 |
| Um ADR por discussão, com os substituídos (laboratório) | 20 ADRs e ~27 mil palavras: bom para decidir, pesado para avaliar |
| Só o README | Sem alternativas nem números |
| Wiki externa | Fica fora do versionamento do código |

## Impactos

**Positivos.**
- Cada decisão pode ser lida, citada e revista isoladamente; o código e o SEMANTIC_NOTES
  apontam para o ADR exato.
- Os impactos negativos de cada decisão ficam escritos, não só a escolha.

**Negativos e riscos.**
- Mais arquivos (39 ADRs) e mais navegação; os índices por etapa e o
  [`docs/README.md`](../README.md) mitigam.
- Informação comum a várias decisões (contexto da etapa, suposições) fica no README da etapa e
  precisa ser mantida em sincronia com os ADRs.
