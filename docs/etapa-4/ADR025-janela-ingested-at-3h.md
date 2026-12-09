# ADR025: Janela incremental em `_ingested_at` com margem de 3 horas

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [4. Near real time](README.md)
- **Implementação:** var `incremental_lookback_hours` em [`dbt_project.yml`](../../dbt_project.yml)
- **Origem no laboratório:** [0006](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0006-incremental-por-ingested-at.md) e [0016](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0016-reconciliacao-diaria-do-incremental.md) (números corrigidos)

## Contexto

O incremental precisa decidir quais eventos ler a cada execução. Eventos chegam com atraso de
negócio (`created_at` de dias antes) e o ingestor pode gravar fora de ordem.

## Decisão

Cada execução lê os eventos com `_ingested_at > max(_last_ingested_at) − 3h`.

## Motivo

Atraso de negócio não tem limite, mas o horário de ingestão só cresce. Medido no lote 2
(`_ingested_at − created_at`), uma janela em `created_at` perderia transações: 1 dia, **53**;
3 dias, **43**; 7 dias, **12**. A margem de 3h cobre commits do ingestor fora de ordem
(atraso nos lotes: mediana 16 min, p95 29 min; 3h é cerca de 6x o p95). Como a dobra é
idempotente, a margem só custa leitura.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| N dias de `created_at` | Perde 53, 43 ou 12 transações com 1, 3 ou 7 dias. Foi a primeira proposta da IA. A primeira versão do ADR no laboratório trazia 29 e 10 para 3 e 7 dias; a recontagem deu 43 e 12, com a mesma conclusão |

## Impactos

**Positivos.**
- Linhas atrasadas entram na próxima execução, qualquer que seja o atraso de negócio.

**Negativos e riscos.**
- Depende de `_ingested_at` não ser reescrito em reprocessamentos e de 3h cobrirem a
  desordem do ingestor. Uma linha gravada com horário anterior à margem (backfill que preserva
  o horário original) não entra; a reconciliação diária
  ([ADR027](ADR027-reconciliacao-diaria.md)) cobre esse caso.
- Cada execução relê 3h de eventos já processados.
