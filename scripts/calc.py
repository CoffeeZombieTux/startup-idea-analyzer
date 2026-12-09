#!/usr/bin/env python3
"""Калькулятор рынка и unit-экономики для агента stats.

Цифры считает скрипт, а не модель. Каждый аргумент — число или диапазон «low..high»;
результат считается для нижней и верхней границы. Вывод — Markdown (для sources/)
и, с --json, JSON.

Примеры:
  scripts/calc.py tam --customers 1200000..1500000 --price 29 --purchases-per-year 12 \
      --sam-share 0.10..0.15 --som-share 0.01..0.02
  scripts/calc.py unit --price 29 --cogs 11..14 --cac 25..60 --monthly-churn 0.08..0.15
  scripts/calc.py breakeven --fixed-monthly 2500..4000 --price 29 --cogs 11..14

Только стандартная библиотека Python 3.
"""
import argparse
import json
import sys


def rng(text):
    """«5» -> (5, 5); «3..7» -> (3, 7)."""
    parts = str(text).split("..")
    try:
        vals = [float(p.replace(",", ".").replace("_", "")) for p in parts]
    except ValueError:
        raise argparse.ArgumentTypeError(f"не число или диапазон: {text!r}")
    if len(vals) == 1:
        return (vals[0], vals[0])
    if len(vals) != 2 or vals[0] > vals[1]:
        raise argparse.ArgumentTypeError(f"диапазон должен быть low..high: {text!r}")
    return (vals[0], vals[1])


def fmt(v):
    if v is None:
        return "—"
    if v == float("inf"):
        return "∞"
    if abs(v) >= 100:
        return f"{v:,.0f}".replace(",", " ")
    return f"{v:,.2f}".replace(",", " ")


def both(fn, *pairs):
    """Применяет fn к нижним и к верхним границам."""
    lo = fn(*[p[0] for p in pairs])
    hi = fn(*[p[1] for p in pairs])
    return (min(lo, hi), max(lo, hi))


def tam(a):
    out = {}
    out["TAM_eur_per_year"] = both(lambda c, p, f: c * p * f, a.customers, a.price, a.purchases_per_year)
    if a.sam_share:
        out["SAM_eur_per_year"] = both(lambda t, s: t * s, out["TAM_eur_per_year"], a.sam_share)
    if a.som_share:
        base = out.get("SAM_eur_per_year", out["TAM_eur_per_year"])
        out["SOM_eur_per_year"] = both(lambda t, s: t * s, base, a.som_share)
        out["SOM_customers"] = both(lambda c, s1, s2: c * s1 * s2, a.customers,
                                    a.sam_share or (1, 1), a.som_share)
    formula = "TAM = клиенты × цена × покупок в год; SAM = TAM × доля SAM; SOM = SAM × доля SOM"
    return out, formula


def unit(a):
    out = {}
    out["margin_eur"] = both(lambda p, c: p - c, a.price, (a.cogs[1], a.cogs[0]))
    out["margin_pct"] = both(lambda m, p: m / p * 100 if p else 0, out["margin_eur"], a.price)
    if a.monthly_churn:
        out["lifetime_months"] = both(lambda ch: 1 / ch if ch else float("inf"),
                                      (a.monthly_churn[1], a.monthly_churn[0]))
        out["LTV_eur"] = both(lambda m, l: m * l, out["margin_eur"], out["lifetime_months"])
    if a.cac:
        out["payback_months"] = both(lambda cac, m: cac / m if m > 0 else float("inf"),
                                     a.cac, (out["margin_eur"][1], out["margin_eur"][0]))
        if "LTV_eur" in out:
            out["LTV_to_CAC"] = both(lambda l, cac: l / cac if cac else float("inf"),
                                     out["LTV_eur"], (a.cac[1], a.cac[0]))
    formula = ("маржа = цена − себестоимость; срок жизни = 1 / отток в месяц; "
               "LTV = маржа × срок жизни; окупаемость CAC = CAC / маржа; LTV/CAC")
    return out, formula


def breakeven(a):
    out = {}
    out["margin_eur"] = both(lambda p, c: p - c, a.price, (a.cogs[1], a.cogs[0]))
    out["units_per_month"] = both(lambda f, m: f / m if m > 0 else float("inf"),
                                  a.fixed_monthly, (out["margin_eur"][1], out["margin_eur"][0]))
    formula = "точка безубыточности = постоянные расходы в месяц / маржа с единицы"
    return out, formula


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--json", action="store_true", help="вывести JSON вместо Markdown")
    sub = ap.add_subparsers(dest="cmd", required=True)

    t = sub.add_parser("tam", help="TAM / SAM / SOM снизу вверх")
    t.add_argument("--customers", type=rng, required=True, help="число потенциальных клиентов")
    t.add_argument("--price", type=rng, required=True, help="цена одной покупки, €")
    t.add_argument("--purchases-per-year", type=rng, default=(1, 1))
    t.add_argument("--sam-share", type=rng, help="доля, достижимая нашей моделью (0–1)")
    t.add_argument("--som-share", type=rng, help="реалистичная доля за 3 года (0–1)")

    u = sub.add_parser("unit", help="unit-экономика подписки или продажи")
    u.add_argument("--price", type=rng, required=True)
    u.add_argument("--cogs", type=rng, required=True, help="себестоимость единицы, €")
    u.add_argument("--cac", type=rng, help="стоимость привлечения клиента, €")
    u.add_argument("--monthly-churn", type=rng, help="отток в месяц (0–1), для подписок")

    b = sub.add_parser("breakeven", help="точка безубыточности")
    b.add_argument("--fixed-monthly", type=rng, required=True)
    b.add_argument("--price", type=rng, required=True)
    b.add_argument("--cogs", type=rng, required=True)

    a = ap.parse_args(argv)
    for name in ("sam_share", "som_share", "monthly_churn"):
        v = getattr(a, name, None)
        if v and not (0 <= v[0] <= 1 and 0 <= v[1] <= 1):
            ap.error(f"--{name.replace('_', '-')} должен быть от 0 до 1")

    out, formula = {"tam": tam, "unit": unit, "breakeven": breakeven}[a.cmd](a)
    inputs = {k: v for k, v in vars(a).items() if k not in ("cmd", "json") and v is not None}

    if a.json:
        print(json.dumps({"command": a.cmd, "inputs": inputs, "results": out, "formula": formula},
                         ensure_ascii=False, indent=2, default=str))
        return 0
    print(f"### calc.py {a.cmd}\n")
    print("Входные данные: " + ", ".join(f"`{k}` = {fmt(v[0])}" + ("" if v[0] == v[1] else f"..{fmt(v[1])}")
                                         for k, v in inputs.items()))
    print(f"\nФормула: {formula}\n")
    print("| Показатель | Низ | Верх |\n|---|---|---|")
    for k, (lo, hi) in out.items():
        print(f"| {k} | {fmt(lo)} | {fmt(hi)} |")
    print("\nКоманда: `scripts/calc.py " + " ".join(sys.argv[1:] if argv is None else argv) + "`")
    return 0


if __name__ == "__main__":
    sys.exit(main())
