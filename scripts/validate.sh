#!/usr/bin/env bash
# Проверка данных project/ по схемам schemas/*.md: обязательные поля, допустимые значения,
# ID и префиксы, ссылки F-/S-/D-/E-/R-, правила уверенности и источников, правила вердикта.
# Работает на Linux и macOS (bash 3.2, BSD sed/awk/grep).
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
P="$ROOT/project"
errors=0
err() { echo "ERROR: $*"; errors=$((errors+1)); }
rel() { echo "${1#$ROOT/}"; }

# --- Чтение frontmatter -------------------------------------------------------------
# Только блок между первыми двумя строками «---»; комментарии « # …» и кавычки отрезаются.
fm() { awk 'NR==1 && /^---[[:space:]]*$/ {f=1; next} f && /^---[[:space:]]*$/ {exit} f' "$1"; }
field() {
  fm "$1" | sed -n "s/^$2:[[:space:]]*//p" | head -n1 \
    | sed -E 's/[[:space:]]+#.*$//; s/^#.*$//; s/[[:space:]]+$//' | tr -d '"'
}
has() { fm "$1" | grep -q "^$2:"; }
# Список: [a, b] в одну строку или блоком «- a» — по одному значению на строку
list_field() {
  fm "$1" | awk -v k="$2" '
    index($0, k ":") == 1 {
      v = substr($0, length(k) + 2); sub(/[[:space:]]+#.*$/, "", v)
      gsub(/\[/, " ", v); gsub(/\]/, " ", v); gsub(/[",]/, " ", v)
      if (v ~ /[^[:space:]]/) { print v; exit }
      blk = 1; next
    }
    blk && /^[[:space:]]*-[[:space:]]/ {
      v = $0; sub(/^[[:space:]]*-[[:space:]]*/, "", v); sub(/[[:space:]]+#.*$/, "", v)
      gsub(/[",]/, "", v); print v; next
    }
    blk { exit }' | tr -s ' \t' '\n\n' | sed '/^$/d'
}
# Вложенный блок верхнеуровневого ключа (строки с отступом под «key:»)
block() { fm "$1" | awk -v k="$2" 'index($0, k ":") == 1 {b=1; next} b && /^[^[:space:]]/ {exit} b'; }
in_list() { local x="$1"; shift; for y in "$@"; do [ "$x" = "$y" ] && return 0; done; return 1; }
check_required() { # file fields...
  local f="$1"; shift
  for k in "$@"; do has "$f" "$k" || err "$(rel "$f"): нет поля $k"; done
}
is_date() { [[ "$1" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; }

prefix_of() {
  case "$1" in
    customer) echo CUST;; market) echo MARKET;; competitors) echo COMP;; graveyard) echo GRAVE;;
    distribution) echo DIST;; tech) echo TECH;; legal) echo LEGAL;; finance) echo FIN;;
    founder) echo FOUNDER;; investor) echo INV;; stats) echo STATS;; red-team) echo REDTEAM;;
    experiments) echo EXP;; *) echo "";;
  esac
}
find_fact() { ls "$P"/layers/*/findings/"$1".md 2>/dev/null | head -n1; }
LAYERS=(); for d in "$P"/layers/*/; do [ -d "$d" ] && LAYERS+=("$(basename "$d")"); done
AGENTS=(); for a in "$ROOT"/.claude/agents/*.md; do [ -e "$a" ] && AGENTS+=("$(basename "$a" .md)"); done

[ -d "$P" ] || { echo "Нет project/ — запустите scripts/new-idea.sh"; exit 1; }

# --- Источники ------------------------------------------------------------------------
for f in "$P"/layers/*/sources/S-*.md; do
  [ -e "$f" ] || continue
  r="$(rel "$f")"; dir="$(basename "$(dirname "$(dirname "$f")")")"; pfx="$(prefix_of "$dir")"
  check_required "$f" id layer title type retrieved_at reliability
  id="$(field "$f" id)"
  [ "$id" = "$(basename "$f" .md)" ] || err "$r: id не совпадает с именем файла"
  [ "$(field "$f" layer)" = "$dir" ] || err "$r: layer должен быть $dir (папка слоя)"
  re="^S-${pfx}-[0-9]{3}$"; [ -z "$pfx" ] || [[ "$id" =~ $re ]] || err "$r: id должен быть S-$pfx-NNN"
  case "$(field "$f" reliability)" in A|B|C|D|E) ;; *) err "$r: reliability должен быть A–E";; esac
  is_date "$(field "$f" retrieved_at)" || err "$r: retrieved_at должен быть YYYY-MM-DD"
done
rel_of() { # source ID -> reliability letter
  local sf; sf="$(ls "$P"/layers/*/sources/"$1".md 2>/dev/null | head -n1)"
  [ -n "$sf" ] && field "$sf" reliability
}

# --- Факты ----------------------------------------------------------------------------
for f in "$P"/layers/*/findings/F-*.md; do
  [ -e "$f" ] || continue
  r="$(rel "$f")"; dir="$(basename "$(dirname "$(dirname "$f")")")"; pfx="$(prefix_of "$dir")"
  check_required "$f" id layer claim sources checked_at confidence
  id="$(field "$f" id)"; conf="$(field "$f" confidence)"
  [ "$id" = "$(basename "$f" .md)" ] || err "$r: id не совпадает с именем файла"
  [ "$(field "$f" layer)" = "$dir" ] || err "$r: layer должен быть $dir (папка слоя)"
  re="^F-${pfx}-[0-9]{3}$"; [ -z "$pfx" ] || [[ "$id" =~ $re ]] || err "$r: id должен быть F-$pfx-NNN"
  case "$conf" in high|medium|low) ;; *) err "$r: confidence факта — high | medium | low (нет данных — факт не создают)";; esac
  is_date "$(field "$f" checked_at)" || err "$r: checked_at должен быть YYYY-MM-DD"
  srcs="$(list_field "$f" sources)"
  [ -n "$srcs" ] || err "$r: sources пуст"
  mk=0; echo "$srcs" | grep -qx model_knowledge && mk=1
  if [ "$(field "$f" estimate)" = "true" ] && { [ -z "$(field "$f" calc)" ] || [ "$(field "$f" calc)" = "null" ]; }; then
    err "$r: estimate: true требует calc"
  fi
  ss="$(field "$f" stats_status)"
  if [ -n "$ss" ] && [ "$ss" != "null" ]; then
    case "$ss" in verified|disputed|unsupported) ;; *) err "$r: неверный stats_status";; esac
    [ "$dir" = "stats" ] || err "$r: stats_status ставит только слой stats"
    [ "$ss" = "verified" ] && [ $mk -eq 1 ] && err "$r: model_knowledge не может быть verified"
    v="$(field "$f" verifies)"
    { [ -n "$v" ] && [ "$v" != "null" ] && [ -n "$(find_fact "$v")" ]; } || err "$r: verifies должен ссылаться на существующий факт"
    [ -f "$P/layers/stats/registry.md" ] && ! grep -q -- "$id" "$P/layers/stats/registry.md" \
      && err "$r: нет строки в layers/stats/registry.md"
  fi
  [ $mk -eq 1 ] && [ "$conf" != "low" ] && err "$r: model_knowledge требует confidence: low"

  # Уверенность не выше лучшего источника; legal — только A; D-паттерн отзывов (customer,
  # competitors, tech) допускает medium — правило 5 независимых авторов проверяет stats/red-team
  if [ "$conf" = "high" ] || [ "$conf" = "medium" ]; then
    best=""
    for sid in $srcs; do
      case "$sid" in S-*) b="$(rel_of "$sid")"; [ -n "$b" ] && best="$best$b";; author_answer) best="${best}A";; esac
    done
    if [ "$dir" = "legal" ]; then
      [[ "$best" == *A* ]] || err "$r: legal с confidence $conf требует источник уровня A"
    elif [ "$conf" = "high" ]; then
      [[ "$best" =~ [AB] ]] || err "$r: confidence high требует источник уровня A или B"
    elif ! in_list "$dir" customer competitors tech; then
      [[ "$best" =~ [ABC] ]] || err "$r: confidence medium требует источник не ниже C"
    fi
  fi
done

# --- Summary слоёв ----------------------------------------------------------------------
for f in "$P"/layers/*/summary.md; do
  [ -e "$f" ] || continue
  r="$(rel "$f")"; dir="$(basename "$(dirname "$f")")"
  check_required "$f" layer updated_at confidence based_on
  [ "$(field "$f" layer)" = "$dir" ] || err "$r: layer должен быть $dir"
  case "$(field "$f" confidence)" in high|medium|low|insufficient|conflicting) ;;
    *) err "$r: confidence — high | medium | low | insufficient | conflicting";; esac
  # В «Ключевых фактах» и «Рисках» каждый пункт — со ссылкой [F-…]
  awk '/^## /{s=($0 ~ /^## (Ключевые факты|Риски)/)} s && /^[[:space:]]*[-*] / && !/\[F-/ {print}' "$f" \
    | while IFS= read -r line; do echo "ERROR: $r: утверждение без [F-…]: ${line:0:70}"; done
  n="$(awk '/^## /{s=($0 ~ /^## (Ключевые факты|Риски)/)} s && /^[[:space:]]*[-*] / && !/\[F-/' "$f" | wc -l | tr -d ' ')"
  errors=$((errors+n))
done

# --- Решения --------------------------------------------------------------------------
TOPICS=(legal_form funding first_segment first_market pricing channel mvp_scope team budget_runway kill_criteria)
for f in "$P"/decisions/D-*.md; do
  [ -e "$f" ] || continue
  r="$(rel "$f")"
  check_required "$f" id title status date because
  id="$(field "$f" id)"
  [[ "$id" =~ ^D-[0-9]{3}$ ]] || err "$r: id должен быть D-NNN"
  case "$(basename "$f")" in "$id".md|"$id"-*) ;; *) err "$r: имя файла должно начинаться с $id";; esac
  case "$(field "$f" status)" in proposed|accepted|superseded|needs_review) ;;
    *) err "$r: status — proposed | accepted | superseded | needs_review";; esac
  is_date "$(field "$f" date)" || err "$r: date должен быть YYYY-MM-DD"
  b="$(list_field "$f" because)"
  [ -n "$b" ] || err "$r: because пуст — нужен хотя бы один факт"
  for x in $b; do [[ "$x" =~ ^F- ]] || err "$r: because содержит не ID факта: $x"; done
  t="$(field "$f" topic)"
  [ -z "$t" ] || [ "$t" = "null" ] || in_list "$t" "${TOPICS[@]}" || err "$r: topic не из повестки schemas/grill.md: $t"
  [ -f "$P/decisions/index.md" ] && ! grep -q "| $id |" "$P/decisions/index.md" && err "$r: нет строки в decisions/index.md"
done

# --- Запросы между слоями -------------------------------------------------------------
for f in "$P"/requests/R-*.md; do
  [ -e "$f" ] || continue
  r="$(rel "$f")"
  check_required "$f" id from to status created_at question
  id="$(field "$f" id)"
  [ "$id" = "$(basename "$f" .md)" ] && [[ "$id" =~ ^R-[0-9]{3}$ ]] || err "$r: id должен быть R-NNN и совпадать с именем файла"
  in_list "$(field "$f" to)" "${LAYERS[@]}" || err "$r: to должен быть слоем из project/layers/"
  st="$(field "$f" status)"
  case "$st" in open|done|rejected) ;; *) err "$r: status — open | done | rejected";; esac
  [ "$st" = "done" ] && [ -z "$(list_field "$f" answer_refs)" ] && err "$r: status done требует answer_refs"
  [ -f "$P/requests/index.md" ] && ! grep -q "| $id |" "$P/requests/index.md" && err "$r: нет строки в requests/index.md"
done

# --- idea, triage, plan, state, arena -------------------------------------------------
if [ -f "$P/idea.md" ]; then
  i="$P/idea.md"
  check_required "$i" intake goal
  case "$(field "$i" intake)" in draft|complete) ;; *) err "project/idea.md: intake должен быть draft или complete";; esac
  g="$(field "$i" goal)"
  case "$g" in product|open-source|personal-tool|unknown) ;; *) err "project/idea.md: goal — product | open-source | personal-tool | unknown";; esac
fi

if [ -f "$P/triage.md" ]; then
  t="$P/triage.md"
  check_required "$t" date verdict author_decision
  case "$(field "$t" verdict)" in go|pivot|stop) ;; *) err "project/triage.md: verdict должен быть go, pivot или stop";; esac
  case "$(field "$t" author_decision)" in pending|go|pivot|stop) ;; *) err "project/triage.md: неверный author_decision";; esac
fi

if [ -f "$P/plan.md" ]; then
  p="$P/plan.md"
  check_required "$p" created_at current_round stage status order
  case "$(field "$p" status)" in running|waiting_author|stopped|done) ;; *) err "project/plan.md: неверный status";; esac
  case "$(field "$p" stage)" in research|grill|arena|final|verdict) ;; *) err "project/plan.md: stage — research | grill | arena | final | verdict";; esac
  case "$(field "$p" current_round)" in 1|2|3) ;; *) err "project/plan.md: current_round — 1 | 2 | 3";; esac
  seen=" "
  for a in $(list_field "$p" order); do
    in_list "$a" "${AGENTS[@]}" || err "project/plan.md: в order неизвестный агент $a"
    case "$seen" in *" $a "*) err "project/plan.md: агент $a в order дважды";; esac
    seen="$seen$a "
  done
fi

if [ -f "$P/state.md" ]; then
  s="$P/state.md"
  check_required "$s" stage step step_status next_action
  case "$(field "$s" stage)" in intake|triage|plan|research|grill|arena|final|verdict|done) ;; *) err "project/state.md: неверный stage";; esac
  case "$(field "$s" step)" in agent|stats|question|report|grill_topic|arena_turn|idle) ;; *) err "project/state.md: неверный step";; esac
  case "$(field "$s" step_status)" in running|done|waiting_author|idle) ;; *) err "project/state.md: неверный step_status";; esac
  if [ "$(field "$s" step_status)" = "waiting_author" ] && { [ -z "$(field "$s" pending_question)" ] || [ "$(field "$s" pending_question)" = "null" ]; }; then
    err "project/state.md: waiting_author без pending_question"
  fi
fi

if [ -f "$P/arena.md" ]; then
  a="$P/arena.md"
  check_required "$a" date defenders critics result
  case "$(field "$a" result)" in idea_holds|idea_holds_with_conditions|idea_falls|unresolved) ;; *) err "project/arena.md: неверный result";; esac
  list_field "$a" critics | grep -qx red-team || err "project/arena.md: red-team всегда среди critics"
  [ "$(list_field "$a" defenders | wc -l)" -le 4 ] || err "project/arena.md: defenders больше 4"
  [ "$(list_field "$a" critics | wc -l)" -le 4 ] || err "project/arena.md: critics больше 4"
fi

# --- Эксперименты ---------------------------------------------------------------------
for f in "$P"/layers/experiments/experiments/E-*.md; do
  [ -e "$f" ] || continue
  r="$(rel "$f")"
  check_required "$f" id assumption method metric success_criterion status
  [ "$(field "$f" id)" = "$(basename "$f" .md)" ] || err "$r: id не совпадает с именем файла"
  case "$(field "$f" status)" in planned|running|passed|failed|inconclusive) ;; *) err "$r: неверный status";; esac
done

# --- Вердикт --------------------------------------------------------------------------
if [ -f "$P/verdict.md" ]; then
  v="$P/verdict.md"; vr="project/verdict.md"
  [ "$(field "$v" schema)" = "verdict/v1" ] || err "$vr: schema должна быть verdict/v1"
  check_required "$v" idea date rounds_completed verdict conditions dimensions key_numbers numbers_basis decisions top_risks kill_criteria next_experiments arena_result
  case "$(field "$v" verdict)" in go|go_with_conditions|pivot|stop) ;; *) err "$vr: неверный verdict";; esac
  case "$(field "$v" rounds_completed)" in 0|1|2|3) ;; *) err "$vr: rounds_completed — 0..3";; esac
  for d in problem market competition distribution monetization founder_fit risks; do
    line="$(block "$v" dimensions | grep -E "^[[:space:]]+$d:" | head -n1)"
    if [ -z "$line" ]; then err "$vr: нет измерения $d"; continue; fi
    sc="$(echo "$line" | sed -nE 's/.*score:[[:space:]]*([^,}[:space:]]+).*/\1/p')"
    cf="$(echo "$line" | sed -nE 's/.*confidence:[[:space:]]*([^,}[:space:]]+).*/\1/p')"
    case "$sc" in 1|2|3|4|5|null) ;; *) err "$vr: $d.score — 1..5 или null (сейчас «$sc»)";; esac
    case "$cf" in high|medium|low|insufficient|conflicting) ;; *) err "$vr: $d.confidence — high | medium | low | insufficient | conflicting (сейчас «$cf»)";; esac
  done
  # Каждое ненулевое ключевое число — с verified-проверкой stats в numbers_basis
  if [ -n "$(list_field "$v" numbers_basis | grep -v ':' )" ] && [ -z "$(block "$v" numbers_basis)" ]; then
    err "$vr: numbers_basis должен быть словарём «ключ: F-STATS-NNN», а не списком"
  fi
  while IFS= read -r kl; do
    k="$(echo "$kl" | sed -nE 's/^[[:space:]]+([a-z_]+):.*/\1/p')"; [ -n "$k" ] || continue
    val="$(echo "$kl" | sed -E 's/^[^:]*:[[:space:]]*//; s/[[:space:]]+#.*$//; s/[[:space:]]+$//')"
    [ -z "$val" ] || [ "$val" = "null" ] && continue
    sid="$(block "$v" numbers_basis | sed -nE "s/^[[:space:]]+$k:[[:space:]]*([A-Z0-9-]+).*/\1/p" | head -n1)"
    if [ -z "$sid" ]; then err "$vr: key_numbers.$k = $val без ID в numbers_basis.$k (иначе null)"; continue; fi
    sf="$(find_fact "$sid")"
    if [ -z "$sf" ]; then err "$vr: numbers_basis.$k ссылается на несуществующий $sid"
    elif [ "$(field "$sf" stats_status)" != "verified" ]; then err "$vr: key_numbers.$k опирается на $sid со статусом «$(field "$sf" stats_status)», нужен verified"
    fi
  done < <(block "$v" key_numbers)
  nr=0
  while IFS= read -r rl; do
    nr=$((nr+1))
    refs="$(echo "$rl" | sed -nE 's/.*refs:[[:space:]]*\[([^]]*)\].*/\1/p' | tr -d ' ')"
    [ -n "$refs" ] || err "$vr: top_risks №$nr без refs — нужен хотя бы один ID факта"
  done < <(block "$v" top_risks | grep -E '^[[:space:]]+- ')
  [ "$nr" -eq 3 ] || err "$vr: top_risks должно быть ровно 3 (сейчас $nr)"
  for e in $(list_field "$v" next_experiments); do
    [ -e "$P/layers/experiments/experiments/$e.md" ] || err "$vr: next_experiments: нет $e"
  done
  case "$(field "$v" arena_result)" in idea_holds|idea_holds_with_conditions|idea_falls|unresolved|null) ;; *) err "$vr: неверный arena_result";; esac
fi

# --- Модели агентов совпадают с настройкой (config/models.json + models.local.json) -----
if command -v python3 >/dev/null; then
  if ! out="$(python3 "$ROOT/scripts/models.py" check 2>&1)"; then
    err "модели агентов расходятся с настройкой — выполните scripts/models.py apply: $(echo "$out" | tr '\n' ';')"
  fi
else
  echo "WARN: нет python3 — модели агентов не проверены, calc.py/estimate.py недоступны"
fi

# --- Все упомянутые ID существуют ------------------------------------------------------
# Граница слова без \b (его нет в BSD grep): символ перед ID не буква/цифра/дефис.
ids() { grep -rhoE "(^|[^A-Za-z0-9_-])$1" "$@" 2>/dev/null | sed -E 's/^[^A-Z]//' | sort -u; }
for ref in $(ids '[FS]-[A-Z][A-Z-]*-[0-9]{3}' "$P"); do
  ls "$P"/layers/*/*/"$ref".md >/dev/null 2>&1 || err "ссылка на несуществующий $ref"
done
# D-/E-/R- ищем вне sources/ (там сырой текст из интернета)
REFFILES=(); while IFS= read -r x; do REFFILES+=("$x"); done < <(find "$P" -name '*.md' -not -path '*/sources/*')
if [ ${#REFFILES[@]} -gt 0 ]; then
  for ref in $(ids '[DER]-[0-9]{3}' "${REFFILES[@]}"); do
    case "$ref" in
      D-*) ls "$P/decisions" 2>/dev/null | grep -qE "^$ref(-.*)?\.md$" || err "ссылка на несуществующее решение $ref";;
      E-*) [ -e "$P/layers/experiments/experiments/$ref.md" ] || err "ссылка на несуществующий эксперимент $ref";;
      R-*) [ -e "$P/requests/$ref.md" ] || err "ссылка на несуществующий запрос $ref";;
    esac
  done
fi

[ $errors -eq 0 ] && echo "OK" || { echo "$errors ошибок"; exit 1; }
