#!/usr/bin/env python3
"""Оценка стоимости этапа исследования до его запуска.

Модель каждого агента — из config/models.json + models.local.json (scripts/models.py),
цены и профили токенов — из config/costs.json. Это грубая вилка, а не счёт:
калибруйте профили по факту (/cost в Claude Code).

Примеры:
  scripts/estimate.py round1 legal customer competitors market distribution red-team
  scripts/estimate.py round1 --from-plan          # агенты из order в project/plan.md
  scripts/estimate.py round1 legal market --stats-after legal market
  scripts/estimate.py arena customer market red-team graveyard --exchanges 2
  scripts/estimate.py full --from-plan            # весь цикл: triage + 3 раунда + арена

На подписке Claude (Pro/Max) деньги не списываются, но расходуются лимиты
использования — пропорционально тем же токенам.
"""
import argparse
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
CFG = json.loads((ROOT / "config" / "costs.json").read_text(encoding="utf-8"))
PRICES = CFG["prices_usd_per_mtok"]
PROFILES = CFG["profiles_ktok"]
NUMERIC_AGENTS = {"market", "finance", "distribution", "competitors", "investor", "graveyard", "customer"}


sys.dont_write_bytecode = True  # иначе __pycache__ пачкает движок и блокирует update-engine.sh
sys.path.insert(0, str(ROOT / "scripts"))
from models import effective  # noqa: E402

_, MODELS = effective()


def agent_model(name):
    if name not in MODELS:
        sys.exit(f"нет агента {name}: .claude/agents/{name}.md")
    model = MODELS[name]
    if model == "inherit":  # модель сессии — считаем как оркестратор
        model = CFG["orchestrator"]["model"]
    return model if model in PRICES else "opus"


def cost(model, prof):
    pr = PRICES[model]
    share = prof.get("cached_share", 0)
    out = []
    for i in (0, 1):
        inp = prof["input"][i] * 1000
        outt = prof["output"][i] * 1000
        usd = (inp * (1 - share) * pr["input"] + inp * share * pr["cache_read"] + outt * pr["output"]) / 1e6
        out.append(usd)
    return out


def plan_order():
    p = ROOT / "project" / "plan.md"
    if not p.exists():
        sys.exit("нет project/plan.md — перечислите агентов вручную")
    m = re.search(r"^order:\s*\[(.*?)\]", p.read_text(encoding="utf-8"), re.M)
    if not m:
        sys.exit("в project/plan.md нет поля order")
    return [a.strip() for a in m.group(1).split(",") if a.strip()]


def stage_rows(stage, agents, stats_after, exchanges):
    rows = []
    prof_name = stage if stage in PROFILES else "round1"
    for a in agents:
        if stage == "arena":
            prof = PROFILES["arena"]
            # вступление + опровержения
            lo, hi = cost(agent_model(a), prof)
            rows.append((f"{a} (арена ×{exchanges})", agent_model(a), lo * exchanges, hi * exchanges))
            continue
        p = PROFILES["historian"] if a == "historian" else PROFILES[prof_name]
        lo, hi = cost(agent_model(a), p)
        rows.append((a, agent_model(a), lo, hi))
        if a in stats_after:
            slo, shi = cost(agent_model("stats"), PROFILES["stats"])
            rows.append((f"  stats → {a}", agent_model("stats"), slo, shi))
    orch = CFG["orchestrator"]
    olo, ohi = cost(orch["model"], orch["per_agent_ktok"])
    n = len(rows)
    rows.append((f"оркестратор ({n} шагов)", orch["model"], olo * n, ohi * n))
    return rows


def print_table(title, rows):
    print(f"\n### {title}\n")
    print("| Шаг | Модель | $ мин | $ макс |\n|---|---|---|---|")
    for name, model, lo, hi in rows:
        print(f"| {name} | {model} | {lo:.2f} | {hi:.2f} |")
    lo = sum(r[2] for r in rows)
    hi = sum(r[3] for r in rows)
    print(f"| **Итого** | | **{lo:.2f}** | **{hi:.2f}** |")
    return lo, hi


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("stage", choices=["triage", "round1", "round2", "round3", "arena", "full"])
    ap.add_argument("agents", nargs="*")
    ap.add_argument("--from-plan", action="store_true", help="взять агентов из order в project/plan.md")
    ap.add_argument("--stats-after", nargs="*", default=None,
                    help="после каких агентов запускать stats (по умолчанию — агенты, которые обычно пишут цифры)")
    ap.add_argument("--exchanges", type=int, default=2, help="ходов на агента в арене (вступление + опровержение)")
    a = ap.parse_args()

    agents = plan_order() if a.from_plan else a.agents
    agents = [x for x in agents if x != "stats"]
    stats_after = set(a.stats_after) if a.stats_after is not None else (NUMERIC_AGENTS & set(agents))

    print("Цены:", ", ".join(f"{k} = {v['model_id']} ${v['input']}/${v['output']} за 1M" for k, v in PRICES.items()))
    if a.stage == "full":
        if not agents:
            sys.exit("укажите агентов или --from-plan")
        total = [0.0, 0.0]
        for title, st, ag in [("Triage", "triage", ["triage"]),
                              ("Раунд 1", "round1", agents),
                              ("Раунд 2 (обычно ~2/3 агентов)", "round2", agents[: max(1, len(agents) * 2 // 3)]),
                              ("Арена", "arena", [x for x in agents if x not in ("experiments",)][:8]),
                              ("Раунд 3 (обычно ~половина)", "round3", agents[: max(1, len(agents) // 2)])]:
            lo, hi = print_table(title, stage_rows(st, ag, stats_after if st.startswith("round") else set(), a.exchanges))
            total[0] += lo
            total[1] += hi
        print(f"\n**Весь цикл: ${total[0]:.0f}–{total[1]:.0f}**")
    else:
        if a.stage == "triage":
            agents = ["triage"]
        if not agents:
            sys.exit("укажите агентов или --from-plan")
        print_table(a.stage, stage_rows(a.stage, agents, stats_after if a.stage.startswith("round") else set(), a.exchanges))
    print("\nЭто грубая вилка по профилям из config/costs.json; на подписке тратятся лимиты, а не деньги.")


if __name__ == "__main__":
    main()
