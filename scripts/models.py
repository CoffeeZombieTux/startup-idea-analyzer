#!/usr/bin/env python3
"""Модели агентов: одна модель по умолчанию плюс переопределения по агентам.

Где задаётся:
  config/models.json   — значения движка (по умолчанию все агенты на opus)
  models.local.json    — ваши настройки, переживают scripts/update-engine.sh
Итог: models.local.json поверх config/models.json. Claude Code читает модель из
`model:` в .claude/agents/<agent>.md, поэтому после правки настройки её нужно применить.

Использование:
  scripts/models.py                     показать итоговые модели
  scripts/models.py set default sonnet  модель по умолчанию для всех агентов
  scripts/models.py set historian haiku модель одного агента
  scripts/models.py unset historian     вернуть агенту модель по умолчанию
  scripts/models.py apply               записать модели в .claude/agents/*.md
  scripts/models.py check               ошибка, если агенты расходятся с настройкой
`set` и `unset` пишут в models.local.json и сразу применяют.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
ENGINE = ROOT / "config" / "models.json"
LOCAL = ROOT / "models.local.json"
AGENTS = ROOT / ".claude" / "agents"
ALLOWED = {"opus", "sonnet", "haiku", "inherit"}


def load(p):
    return json.loads(p.read_text(encoding="utf-8")) if p.exists() else {}


def effective():
    eng, loc = load(ENGINE), load(LOCAL)
    default = loc.get("default") or eng.get("default") or "opus"
    over = {**eng.get("agents", {}), **loc.get("agents", {})}
    res = {}
    for f in sorted(AGENTS.glob("*.md")):
        res[f.stem] = over.get(f.stem, default)
    for name, m in [("default", default), *over.items()]:
        if m not in ALLOWED:
            sys.exit(f"недопустимая модель '{m}' для {name}: допустимо {', '.join(sorted(ALLOWED))}")
    return default, res


def current(name):
    m = re.search(r"^model:\s*(\S+)", (AGENTS / f"{name}.md").read_text(encoding="utf-8"), re.M)
    return m.group(1) if m else None


def apply():
    _, res = effective()
    changed = []
    for name, model in res.items():
        p = AGENTS / f"{name}.md"
        text = p.read_text(encoding="utf-8")
        head, sep, body = text.partition("\n---")
        if re.search(r"^model:", head, re.M):
            head2 = re.sub(r"^model:.*$", f"model: {model}", head, count=1, flags=re.M)
        else:
            head2 = head.rstrip("\n") + f"\nmodel: {model}"
        if head2 != head:
            p.write_text(head2 + sep + body, encoding="utf-8")
            changed.append(f"{name} → {model}")
    print("Изменено: " + ", ".join(changed) if changed else "Модели агентов уже соответствуют настройке.")


def show():
    default, res = effective()
    src = "models.local.json" if LOCAL.exists() else "config/models.json"
    print(f"По умолчанию: {default}  (настройка: {src} поверх config/models.json)")
    for name, model in res.items():
        cur = current(name)
        mark = "" if cur == model else f"   ⚠ в агенте сейчас {cur} — выполните scripts/models.py apply"
        print(f"  {name:<12} {model}{mark}")


def set_local(key, model):
    loc = load(LOCAL)
    loc.setdefault("agents", {})
    if key == "default":
        loc["default"] = model
    elif not (AGENTS / f"{key}.md").exists():
        sys.exit(f"нет агента {key}")
    elif model is None:
        loc["agents"].pop(key, None)
    else:
        loc["agents"][key] = model
    LOCAL.write_text(json.dumps(loc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    effective()  # проверка значений
    apply()


def main(a):
    if not a or a[0] == "show":
        show()
    elif a[0] == "apply":
        apply()
    elif a[0] == "check":
        _, res = effective()
        bad = [f"{n}: в агенте {current(n)}, в настройке {m}" for n, m in res.items() if current(n) != m]
        if bad:
            print("\n".join(bad)); sys.exit(1)
        print("OK")
    elif a[0] == "set" and len(a) == 3:
        if a[2] not in ALLOWED:
            sys.exit(f"допустимо: {', '.join(sorted(ALLOWED))}")
        set_local(a[1], a[2])
    elif a[0] == "unset" and len(a) == 2:
        set_local(a[1], None)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
