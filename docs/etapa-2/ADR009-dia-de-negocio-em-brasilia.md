# ADR009: Dia de negócio em America/Sao_Paulo, convertido no dbt

- **Status:** Aceita · **Data:** 2026-12-07 · **Decisor:** Leonardo
- **Etapa:** [2. Refatoração seletiva](README.md)
- **Implementação:** macros `to_business_tz` e `to_business_date` ([`macros/timezone.sql`](../../macros/timezone.sql)); var `business_timezone` em [`dbt_project.yml`](../../dbt_project.yml)
- **Origem no laboratório:** [0005](https://github.com/leonardoilha/finlend-dbt-refatorado/blob/73d06998c6a3eeabe8d95ee8ef87a959ba3b5f99/docs/adr/0005-datas-de-negocio-em-brasilia.md)

## Contexto

Os timestamps do raw estão em UTC. O legado corta o dia com `date()` em UTC (problema 3).

## Decisão

Converter para America/Sao_Paulo no dbt, por macro com `adapter.dispatch`; o fuso é a var
`business_timezone`.

## Motivo

**1.460** de 6.973 vendas capturadas (**20,9%**) caíam no dia seguinte com o corte em UTC.
Converter num lugar só garante que todo consumidor corte o dia igual; usar o nome do fuso deixa
a intenção explícita.

## Alternativas consideradas

| Alternativa | Por que não foi escolhida |
|---|---|
| Converter no BI ou no agente | Cada consumidor cortaria o dia de um jeito |
| Offset fixo de −3h | Funciona hoje, mas quebra se a regra de horário de verão voltar e não diz a intenção |

## Impactos

**Positivos.**
- 100% das vendas no dia certo; perguntas como "estornos de hoje" usam o dia local.
- Trocar o fuso é mudar uma var.

**Negativos e riscos.**
- A conversão depende da base de fusos do motor (DuckDB e BigQuery), não de código nosso.
- Quem ler o raw ou a prata (`*_utc`) direto ainda pode cortar em UTC; a regra de camadas
  ([ADR010](ADR010-arquitetura-medalhao.md)) reduz esse risco.
