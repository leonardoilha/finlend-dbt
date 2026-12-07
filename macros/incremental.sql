{#
  Janela do MERGE nas execuções de 15 min (ADR-04 D4.5 e ADR-06 D6.4): primeiro dia que a
  execução pode reescrever. Sem a var limit_merge_days (execução diária), devolve none e nada
  é limitado. Também vale no config() (incremental_predicates); no corpo do modelo, use
  junto com is_incremental(). `margin_days` alarga a janela para leituras que precisam de folga (data em
  Brasília contra corte em UTC).
#}
{% macro merge_window_start(margin_days=0) -%}
    {%- set days = var('limit_merge_days', none) -%}
    {%- if not days -%}
        {{ return(none) }}
    {%- endif -%}
    {{ return(subtract_days(business_today(), days | int + margin_days)) }}
{%- endmacro %}


{# A mesma janela como TIMESTAMP, para colunas em UTC (corte à meia-noite UTC: cobre a janela em Brasília). #}
{% macro merge_window_start_utc() -%}
    {%- set start = merge_window_start() -%}
    {{ return('cast(' ~ start ~ ' as timestamp)' if start else none) }}
{%- endmacro %}


{#
  Marca d'água do incremental como CONSTANTE (ADR-06 D6.4). Lê max(coluna) do próprio
  modelo antes de compilar o SQL e devolve um literal timestamp '...', já com a margem de
  incremental_lookback_hours. No BigQuery, filtro por subconsulta não poda partição; com
  literal, a leitura de eventos novos cai para as partições de hoje e de ontem.

  `where` restringe a consulta às partições da janela. Uma marca menor que a global só faz
  reler mais eventos, e o fold é idempotente; nunca perde evento.
#}
{% macro incremental_watermark(column, where=none) -%}
    {%- set fallback = "timestamp '1900-01-01 00:00:00'" -%}
    {%- if not execute or not is_incremental() -%}
        {{ return(fallback) }}
    {%- endif -%}
    {%- set query -%}
        select cast({{ subtract_hours('max(' ~ column ~ ')', var('incremental_lookback_hours')) }} as string) as watermark
        from {{ this }}
        {%- if where %}
        where {{ where }}
        {%- endif %}
    {%- endset -%}
    {%- set value = run_query(query).columns[0].values()[0] -%}
    {%- if value is none -%}
        {{ return(fallback) }}
    {%- endif -%}
    {{ return("timestamp '" ~ value ~ "'") }}
{%- endmacro %}


{#
  Prefixo da tabela de destino em incremental_predicates. O MERGE do BigQuery usa o alias
  DBT_INTERNAL_DEST; o delete+insert do dbt-duckdb só usa alias (DBT_INCREMENTAL_TARGET)
  quando a chave é composta.
#}
{% macro dest_prefix(composite_key=false) -%}
    {%- if target.type == 'bigquery' -%}
        {{ return('DBT_INTERNAL_DEST.') }}
    {%- endif -%}
    {{ return('DBT_INCREMENTAL_TARGET.' if composite_key else '') }}
{%- endmacro %}
