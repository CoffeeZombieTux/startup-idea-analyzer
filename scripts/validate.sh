#!/usr/bin/env bash
# Минимальная проверка схем: обязательные поля, ID совпадает с именем файла,
# все ссылки F-/S- существуют, model_knowledge ⇒ confidence: low.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
errors=0
err() { echo "ERROR: $*"; errors=$((errors+1)); }
field() { sed -n "s/^$2:[[:space:]]*//p" "$1" | head -n1 | tr -d '"'; }

check_required() { # file fields...
  local f="$1"; shift
  for k in "$@"; do grep -q "^$k:" "$f" || err "${f#$ROOT/}: нет поля $k"; done
}

for f in "$ROOT"/project/layers/*/findings/F-*.md; do
  [ -e "$f" ] || continue
  check_required "$f" id layer claim sources checked_at confidence
  [ "$(field "$f" id)" = "$(basename "$f" .md)" ] || err "${f#$ROOT/}: id не совпадает с именем файла"
  if [ "$(field "$f" estimate)" = "true" ] && { [ -z "$(field "$f" calc)" ] || [ "$(field "$f" calc)" = "null" ]; }; then
    err "${f#$ROOT/}: estimate: true требует calc"
  fi
  if grep -q "^stats_status:" "$f"; then
    case "$(field "$f" stats_status)" in verified|disputed|unsupported|null) ;; *) err "${f#$ROOT/}: неверный stats_status";; esac
    if [ "$(field "$f" stats_status)" = "verified" ] && grep -q "^sources:.*model_knowledge" "$f"; then
      err "${f#$ROOT/}: model_knowledge не может быть verified"
    fi
  fi
  if grep -q "^sources:.*model_knowledge" "$f" && [ "$(field "$f" confidence)" != "low" ]; then
    err "${f#$ROOT/}: model_knowledge требует confidence: low"
  fi
done
rel_of() { # source ID -> reliability letter
  local sf; sf="$(ls "$ROOT"/project/layers/*/sources/"$1".md 2>/dev/null | head -n1)"
  [ -n "$sf" ] && field "$sf" reliability
}
for f in "$ROOT"/project/layers/*/sources/S-*.md; do
  [ -e "$f" ] || continue
  check_required "$f" id layer title type retrieved_at reliability
  case "$(field "$f" reliability)" in A|B|C|D|E) ;; *) err "${f#$ROOT/}: reliability должен быть A–E";; esac
done

# Уверенность факта не выше лучшего источника; legal — только A
for f in "$ROOT"/project/layers/*/findings/F-*.md; do
  [ -e "$f" ] || continue
  conf="$(field "$f" confidence)"; layer="$(field "$f" layer)"
  [ "$conf" = "high" ] || [ "$conf" = "medium" ] || continue
  best=""
  for sid in $(sed -n 's/^sources:[[:space:]]*//p' "$f" | tr -d '[],' ); do
    case "$sid" in S-*) r="$(rel_of "$sid")"; [ -n "$r" ] && best="$best$r";; author_answer) best="${best}A";; esac
  done
  if [ "$layer" = "legal" ]; then
    [[ "$best" == *A* ]] || err "${f#$ROOT/}: legal с confidence $conf требует источник уровня A"
  elif [ "$conf" = "high" ]; then
    [[ "$best" =~ [AB] ]] || err "${f#$ROOT/}: confidence high требует источник уровня A или B"
  elif [ "$layer" != "customer" ]; then
    [[ "$best" =~ [ABC] ]] || err "${f#$ROOT/}: confidence medium требует источник не ниже C"
  fi
done
for f in "$ROOT"/project/decisions/D-*.md; do
  [ -e "$f" ] || continue
  check_required "$f" id title status date because
done

if [ -f "$ROOT/project/idea.md" ]; then
  check_required "$ROOT/project/idea.md" intake
  case "$(field "$ROOT/project/idea.md" intake)" in draft|complete) ;; *) err "project/idea.md: intake должен быть draft или complete";; esac
fi

if [ -f "$ROOT/project/triage.md" ]; then
  t="$ROOT/project/triage.md"
  check_required "$t" date verdict author_decision
  case "$(field "$t" verdict)" in go|pivot|stop) ;; *) err "project/triage.md: verdict должен быть go, pivot или stop";; esac
  case "$(field "$t" author_decision)" in pending|go|pivot|stop) ;; *) err "project/triage.md: неверный author_decision";; esac
fi

if [ -f "$ROOT/project/plan.md" ]; then
  p="$ROOT/project/plan.md"
  check_required "$p" created_at current_round status order
  case "$(field "$p" status)" in running|waiting_author|stopped|done) ;; *) err "project/plan.md: неверный status";; esac
fi

for f in "$ROOT"/project/layers/experiments/experiments/E-*.md; do
  [ -e "$f" ] || continue
  check_required "$f" id assumption method metric success_criterion status
  case "$(field "$f" status)" in planned|running|passed|failed|inconclusive) ;; *) err "${f#$ROOT/}: неверный status";; esac
done

if [ -f "$ROOT/project/verdict.md" ]; then
  v="$ROOT/project/verdict.md"
  [ "$(field "$v" schema)" = "verdict/v1" ] || err "project/verdict.md: schema должна быть verdict/v1"
  check_required "$v" idea date rounds_completed verdict conditions dimensions key_numbers numbers_basis decisions top_risks kill_criteria next_experiments arena_result
  case "$(field "$v" verdict | sed 's/[[:space:]]*#.*//')" in go|go_with_conditions|pivot|stop) ;; *) err "project/verdict.md: неверный verdict";; esac
  for d in problem market competition distribution monetization founder_fit risks; do
    grep -qE "^[[:space:]]+$d:[[:space:]]*\{score:" "$v" || err "project/verdict.md: нет измерения $d"
  done
  [ "$(grep -cE '^[[:space:]]+- \{risk:' "$v")" -eq 3 ] || err "project/verdict.md: top_risks должно быть ровно 3"
fi
if [ -f "$ROOT/project/arena.md" ]; then
  check_required "$ROOT/project/arena.md" date defenders critics result
fi

if [ -f "$ROOT/project/state.md" ]; then
  st="$ROOT/project/state.md"
  check_required "$st" stage step step_status next_action
  case "$(field "$st" step_status | sed 's/[[:space:]]*#.*//')" in running|done|waiting_author|idle) ;; *) err "project/state.md: неверный step_status";; esac
  if [ "$(field "$st" step_status | sed 's/[[:space:]]*#.*//')" = "waiting_author" ] && [ "$(field "$st" pending_question)" = "null" ]; then
    err "project/state.md: waiting_author без pending_question"
  fi
fi

# Модели агентов совпадают с настройкой (config/models.json + models.local.json)
if command -v python3 >/dev/null && ! out="$(python3 "$ROOT/scripts/models.py" check 2>&1)"; then
  err "модели агентов расходятся с настройкой — выполните scripts/models.py apply: $(echo "$out" | tr '\n' ';')"
fi

# Все упомянутые ID должны существовать
for ref in $(grep -rhoE '\b[FS]-[A-Z]+-[0-9]{3}\b' "$ROOT/project" | sort -u); do
  ls "$ROOT"/project/layers/*/*/"$ref".md >/dev/null 2>&1 || err "ссылка на несуществующий $ref"
done

[ $errors -eq 0 ] && echo "OK" || { echo "$errors ошибок"; exit 1; }
