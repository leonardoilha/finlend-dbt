# ADR010: Camadas medalhão, com UTC na intermediate e Brasília nos marts

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [2. Refatoração seletiva](README.md)
- **Implementação:** tags `bronze`/`silver`/`gold` em [`dbt_project.yml`](../../dbt_project.yml); [`scripts/checar_camadas.py`](../../scripts/checar_camadas.py) na CI
- **Origem no laboratório:** [0015](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0015-intermediate-utc-e-marts-em-brasilia.md) e [0019](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0019-arquitetura-medalhao.md), as duas propostas pelo Leonardo

## Contexto

A primeira versão do fato tinha 40 colunas, com `*_utc` e `*_brt` lado a lado. O incremental
([ADR024](../etapa-4/ADR024-merge-com-dobra-idempotente.md)) precisa de um estado em UTC, e o
negócio precisa de datas em Brasília ([ADR009](ADR009-dia-de-negocio-em-brasilia.md)).

## Decisão

staging (bronze) lê só sources; intermediate (prata) guarda as entidades e o estado dos
incrementais em UTC; marts (ouro) leem só da prata ou de outro mart e não têm coluna `*_utc`.
`scripts/checar_camadas.py` confere a regra no `manifest.json` na CI.
`merchant_summary` lê de marts (ouro → ouro) para não duplicar as regras de receita e TPV.

## Motivo

Quem lê o fato fora da camada semântica não pode cortar o dia em UTC por engano. Com o UTC
só na prata, o fato ficou com 34 colunas e uma leitura possível. A regra conferida na CI não
depende de revisão manual.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| UTC e Brasília lado a lado no fato (primeira versão, 40 colunas) | O consumidor pode cortar o dia em UTC |
| Fato em UTC com view em Brasília | A tabela oficial no fuso errado; partição do BigQuery não seria a data local |
| Fato como `table` sobre a int | No BigQuery reescreveria o fato inteiro a cada 15 min |
| Renomear pastas para bronze/silver/gold | Muda schemas e seletores; as tags dão o mesmo seletor |
| int de passagem como `ephemeral` | Não dá para consultar a prata ao investigar um número |

## Impactos

**Positivos.**
- O agente e o BI nunca veem UTC; o fato é particionado pela data local.
- A regra de camadas é verificada a cada push.

**Negativos e riscos.**
- Mais modelos (uma int por entidade) e mais uma camada incremental para reconciliar
  ([ADR027](../etapa-4/ADR027-reconciliacao-diaria.md)).
- `merchant_summary` depende de outros marts: um erro neles se propaga.
