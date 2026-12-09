# ADR011: Merchants como SCD 1

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [2. Refatoração seletiva](README.md)
- **Implementação:** [`dim_merchants`](../../models/marts/dim_merchants.sql); o fato guarda só `merchant_id`
- **Origem no laboratório:** [0010](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0010-historico-de-merchants.md)

## Contexto

`raw.merchants` é sobrescrita: no lote 2, **3** merchants trocaram de nome e a fonte não guarda
a data da troca. O legado agrupa por nome.

## Decisão

`dim_merchants` com o estado atual (SCD 1); o fato guarda só `merchant_id`.

## Motivo

Com o nome no fato, a troca de nome de 3 merchants deixaria **1.141** linhas divergentes entre
o incremental e o full refresh, quebrando a invariante da Parte 4. A fonte não tem histórico
para um SCD 2 honesto.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Nome no fato | Quebraria a invariante da Parte 4 (1.141 linhas divergentes) |
| Agrupar por nome (legado) | Divide o merchant quando o nome muda |
| SCD 2 reconstruído dos lotes | A fonte não guarda histórico; a data da troca seria inventada |

## Impactos

**Positivos.**
- Incremental igual ao full refresh mesmo com troca de nome.
- Relatórios agrupam por merchant, não por nome.

**Negativos e riscos.**
- Relatórios históricos mostram o nome atual, não o da época.
- Snapshot (SCD 2) fica como próximo passo, e o histórico só começa a existir a partir dele.
