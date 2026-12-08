"""Estimativa de custo do BigQuery (on-demand) por execução, modelo a modelo.

ESTIMATIVA, sem medição: o desafio não tem conta BigQuery. A conta segue as regras de cobrança
do on-demand (paga-se pelos bytes das colunas lidas nas partições lidas) e duas regras
documentadas pelo Google que mudam o resultado:

1. Filtro de partição com valor dinâmico (subconsulta, como `_ingested_at > (select max(...)
   from this)`) NÃO poda partições: a coluna é lida na tabela inteira.
   https://cloud.google.com/bigquery/docs/querying-partitioned-tables
2. O MERGE só poda o destino com filtro constante na coluna de partição
   (`incremental_predicates`); sem isso, lê o destino inteiro.
   https://cloud.google.com/bigquery/docs/using-dml-with-partitioned-tables

Premissas (cenário ilustrativo, o mesmo do README):
- 1 milhão de transações por dia, 180 dias de histórico, execução a cada 15 min (96 por dia).
- Proporções e bytes por linha medidos nos lotes 1 e 2 (tipos do BigQuery: STRING = texto + 2
  bytes, INT64/TIMESTAMP/DATE = 8, BOOL = 1, NUMERIC = 16). IDs curtos como nos lotes
  (`T000001`); com UUID, some ~30% em tudo.
- US$ 6,25 por TiB lido. Sem o 1 TiB gratuito por mês.

Uso:
    python scripts/estimar_custo_bigquery.py
"""
from __future__ import annotations

TX_DIA = 1_000_000
DIAS = 180
EXECUCOES_DIA = 96
US_POR_TIB = 6.25
GB = 1e9
TIB = 2**40

# Linhas por transação e bytes por linha (medidos nos lotes 1 e 2).
EVENTOS_POR_TX = 2.08          # raw.transactions: 16.761 linhas / 8.058 transações
REPASSES_POR_TX = 0.375        # raw.settlements: 3.023 / 8.058
INTERVALOS_POR_TX = 2.03       # histórico de status: 16.332 / 8.058
B_RAW_TX = 139                 # raw.transactions, todas as colunas (com metadata: 64 B)
B_RAW_TX_SEM_JSON = 75
B_RAW_SET = 85
B_INT_TX = 186
B_INT_HIST = 101
B_FCT_TX = 256
B_FCT_HIST = 109
B_FCT_SET = 128
B_COLUNA = 12                  # uma coluna típica lida por um teste genérico
JANELA_DIAS = 35               # limit_merge_days (ADR-04 D4.5)

tx = TX_DIA * DIAS
raw_tx = tx * EVENTOS_POR_TX
raw_set = tx * REPASSES_POR_TX
hist = tx * INTERVALOS_POR_TX


def gb(linhas: float, bytes_linha: float) -> float:
    return linhas * bytes_linha / GB


def custo_mes(gb_por_dia: float) -> float:
    return gb_por_dia * GB * 30 / TIB * US_POR_TIB


def legado() -> list[tuple[str, float]]:
    capturadas = tx * 0.9
    return [
        ("revenue_report: stg_transactions (view, SELECT *) lê raw.transactions inteira", gb(raw_tx, B_RAW_TX)),
        ("revenue_report: raw.settlements inteira (IN UNNEST)", gb(raw_set, B_RAW_SET)),
        ("merchant_summary: lê revenue_report inteiro (~7 colunas)", gb(capturadas, 70)),
    ]


def refatorado_como_esta() -> list[tuple[str, float]]:
    """O código antes do ADR-06 D6.4, compilado para BigQuery: marcas d'água por subconsulta."""
    return [
        ("bronze -> int_transactions: eventos novos (filtro por subconsulta lê raw.transactions inteira)", gb(raw_tx, B_RAW_TX)),
        ("bronze -> int_transactions: repasses (dedup + ponte, raw.settlements inteira, 2 leituras)", 2 * gb(raw_set, B_RAW_SET)),
        ("prata int_transactions: marca d'água + estado salvo das afetadas (cluster não poda com IN subconsulta)", gb(tx, 16) + gb(tx, B_INT_TX)),
        ("prata int_transactions: MERGE (tabela sem partição, lê o destino inteiro)", gb(tx, B_INT_TX)),
        ("bronze -> int_transaction_status_history: eventos novos (raw inteira, sem metadata)", gb(raw_tx, B_RAW_TX_SEM_JSON)),
        ("prata int_transaction_status_history: marca d'água + estado salvo + MERGE sem predicado", gb(hist, 8) + 2 * gb(hist, B_INT_HIST)),
        ("ouro fct_transactions: marca d'água + lê a int pelo _last_ingested_at (não é partição)", gb(tx, 16) + gb(tx, B_INT_TX)),
        ("ouro fct_transactions: MERGE limitado a 35 dias (filtro constante, poda)", gb(TX_DIA * JANELA_DIAS, B_FCT_TX)),
        ("ouro fct_transaction_status_history: marca d'água + lê a int + MERGE sem predicado", gb(hist, 8) + gb(hist, B_INT_HIST) + gb(hist, B_FCT_HIST)),
        ("ouro fct_settlements (table, reconstruída) e merchant_summary (table, relê os fatos)", gb(raw_set, B_RAW_SET) + gb(tx, 47) + gb(raw_set, 30)),
        ("relógio: max(_ingested_at) de raw.transactions", gb(raw_tx, 8)),
        ("testes do job de 15 min: ~110 testes genéricos, cada um lê ~1 coluna da tabela inteira", testes_15min()),
    ]


def testes_15min() -> float:
    # Contagem por modelo tirada do manifest (testes sem a tag full_scan).
    por_tabela = {
        "raw/stg transações (views sobre o raw)": (9 + 3 + 1, raw_tx),
        "int_transactions e fct_transactions": (9 + 25 + 2 + 1, tx),
        "histórico de status (int e fato)": (12 + 11 + 2, hist),
        "repasses (stg, int, fato)": (3 + 3 + 10 + 10 + 4, raw_set),
    }
    return sum(n * gb(linhas, B_COLUNA) for n, linhas in por_tabela.values())


def refatorado_ajustado() -> list[tuple[str, float]]:
    """Versão final (ADR-06 D6.4): marcas d'água constantes e janela de 35 dias também na prata."""
    janela_tx = TX_DIA * JANELA_DIAS
    janela_hist = janela_tx * INTERVALOS_POR_TX
    janela_set = janela_tx * REPASSES_POR_TX
    return [
        ("bronze: eventos novos com marca d'água constante (poda: hoje + ontem), 2 modelos", 2 * gb(2 * TX_DIA * EVENTOS_POR_TX, B_RAW_TX)),
        ("bronze: entregas novas de repasse (raw.settlements particionada por _ingested_at, hoje + ontem)", gb(2 * TX_DIA * REPASSES_POR_TX, B_RAW_SET)),
        ("prata int_settlements particionada por settlement_date: estado salvo + MERGE na janela de 35 dias", 2 * gb(janela_set, B_RAW_SET)),
        ("prata int_transactions particionada por data da venda: estado salvo + MERGE na janela de 35 dias", 2 * gb(janela_tx, B_INT_TX)),
        ("prata int_transactions: repasses da janela (36 dias de int_settlements, explodidos)", gb(janela_set * 36 / JANELA_DIAS, B_RAW_SET)),
        ("prata histórico: idem, 35 dias", 2 * gb(janela_hist, B_INT_HIST)),
        ("ouro fct_transactions: lê a int na janela + MERGE de 35 dias", gb(janela_tx, B_INT_TX) + gb(janela_tx, B_FCT_TX)),
        ("ouro histórico: lê a int na janela + MERGE de 35 dias", gb(janela_hist, B_INT_HIST) + gb(janela_hist, B_FCT_HIST)),
        ("ouro fct_settlements incremental: lê a int e faz MERGE na janela de 35 dias", gb(janela_set, B_RAW_SET) + gb(janela_set, B_FCT_SET)),
        ("consultas das marcas d'água (uma coluna, só na janela), 7 consultas", 3 * gb(janela_tx, 8) + 2 * gb(janela_hist, 8) + 2 * gb(janela_set, 8)),
        ("merchant_summary só no diário; testes genéricos fora do job de 15 min (rodam no diário)", 0.0),
    ]


def diario(base: float) -> list[tuple[str, float]]:
    """Job diário: uma execução sem limite + testes full_scan + reconciliação."""
    reconc = (
        gb(raw_tx, B_RAW_TX) + gb(tx, B_INT_TX) + gb(raw_set, B_RAW_SET)   # int x fonte
        + gb(raw_tx, B_RAW_TX_SEM_JSON) + gb(hist, B_INT_HIST)             # histórico x fonte
        + gb(tx, B_FCT_TX) + gb(tx, B_INT_TX)                              # fato x int
        + gb(hist, B_FCT_HIST) + gb(hist, B_INT_HIST)                      # histórico fato x int
    )
    outros_full_scan = 2 * (gb(tx, B_FCT_TX) + gb(raw_tx, B_RAW_TX_SEM_JSON))
    return [
        ("execução completa sem limite de 35 dias (MERGE lê o fato inteiro)", base + gb(tx, B_FCT_TX)),
        ("4 testes de reconciliação (recalculam da fonte e comparam)", reconc),
        ("2 testes full_scan (status recalculado, histórico x fato)", outros_full_scan),
    ]


def full_refresh_cadeia() -> float:
    return (gb(raw_tx, B_RAW_TX) + gb(raw_set, B_RAW_SET) + gb(raw_tx, B_RAW_TX_SEM_JSON)
            + gb(tx, B_INT_TX) + gb(hist, B_INT_HIST))


def tabela(titulo: str, linhas: list[tuple[str, float]], vezes_dia: float) -> float:
    print(f"\n### {titulo}\n")
    print("| Passo | GB por execução |")
    print("|---|---|")
    total = 0.0
    for nome, v in linhas:
        print(f"| {nome} | {v:,.1f} |")
        total += v
    print(f"| **Total por execução** | **{total:,.1f}** |")
    print(f"\n{vezes_dia:g} por dia = {total * vezes_dia / 1000:,.2f} TB/dia = US$ {custo_mes(total * vezes_dia):,.0f}/mês")
    return total


def main() -> None:
    print(f"Cenário: {TX_DIA:,} transações/dia, {DIAS} dias -> raw.transactions {gb(raw_tx, B_RAW_TX):,.0f} GB, "
          f"int_transactions {gb(tx, B_INT_TX):,.0f} GB, fct_transactions {gb(tx, B_FCT_TX):,.0f} GB")
    leg = tabela("Legado (rebuild a cada 15 min)", legado(), EXECUCOES_DIA)
    atual = tabela("Refatorado sem os ajustes do ADR-06 D6.4 (job de 15 min)", refatorado_como_esta(), EXECUCOES_DIA)
    d_atual = tabela("Refatorado sem os ajustes (job diário)", diario(atual - testes_15min()), 1)
    aj = tabela("Refatorado, versão final (job de 15 min)", refatorado_ajustado(), EXECUCOES_DIA)
    d_aj = tabela("Refatorado, versão final (job diário: + testes genéricos)", diario(atual - testes_15min()) + [("testes genéricos (saíram do job de 15 min)", testes_15min())], 1)
    fr = full_refresh_cadeia()
    print(f"\nFull refresh da cadeia quando a reconciliação acusa: {fr:,.0f} GB por vez "
          f"(US$ {fr * GB / TIB * US_POR_TIB:,.2f}); premissa de 2 por mês.")
    print("\n| Cenário | US$/mês |")
    print("|---|---|")
    print(f"| Legado | {custo_mes(leg * EXECUCOES_DIA):,.0f} |")
    for nome, quinze, dia in (("Refatorado sem os ajustes", atual, d_atual), ("Refatorado, versão final", aj, d_aj)):
        mes = custo_mes(quinze * EXECUCOES_DIA) + custo_mes(dia) + 2 * fr * GB / TIB * US_POR_TIB
        print(f"| {nome} (15 min + diário + 2 full refresh) | {mes:,.0f} |")


def sensibilidade() -> None:
    """Quanto cada cenário cresce com o histórico (o motivo do 'triplicou' do CFO)."""
    global DIAS, tx, raw_tx, raw_set, hist
    print("\n| Histórico | Legado US$/mês | Refatorado US$/mês |")
    print("|---|---|---|")
    for d in (90, 180, 365, 730):
        DIAS = d
        tx = TX_DIA * DIAS; raw_tx = tx * EVENTOS_POR_TX; raw_set = tx * REPASSES_POR_TX; hist = tx * INTERVALOS_POR_TX
        leg = sum(v for _, v in legado())
        aj = sum(v for _, v in refatorado_ajustado())
        dia = sum(v for _, v in diario(sum(v for _, v in refatorado_como_esta()) - testes_15min())) + testes_15min()
        print(f"| {d} dias | {custo_mes(leg * EXECUCOES_DIA):,.0f} | {custo_mes(aj * EXECUCOES_DIA) + custo_mes(dia):,.0f} |")


if __name__ == "__main__":
    main()
    sensibilidade()
