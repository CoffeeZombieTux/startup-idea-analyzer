#!/usr/bin/env bash
# Показывает, где остановился процесс, и что делать, чтобы продолжить.
# Оркестратор запускает его в начале каждой сессии. Ничего не меняет.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
S="project/state.md"
field() { sed -n "s/^$2:[[:space:]]*//p" "$1" | head -n1 | sed 's/[[:space:]]*#.*$//' | tr -d '"'; }

if [ ! -f "$S" ]; then
  if [ -f project/idea.md ] && grep -q "^intake: complete" project/idea.md; then
    echo "STATE: RECOVER — нет project/state.md, но интервью пройдено. Восстанови state.md по plan.md и git log, покажи автору и продолжай."
  else
    echo "STATE: новый проект. Начни с Шага 0 (интервью)."
  fi
  exit 0
fi

if [ "$(field "$S" example)" = "true" ]; then
  echo "STATE: EXAMPLE — в project/ лежит пример из шаблона, а не идея автора."
  echo "  Спроси автора, разбираем ли новую идею. Если да — запусти scripts/new-idea.sh --yes,"
  echo "  закоммить «intake: new idea» и начни Шаг 0. Пример не продолжай."
  exit 0
fi

stage="$(field "$S" stage)"; round="$(field "$S" round)"; step="$(field "$S" step)"
cur="$(field "$S" current)"; st="$(field "$S" step_status)"; cp="$(field "$S" checkpoint)"
pq="$(field "$S" pending_question)"; na="$(field "$S" next_action)"

echo "Этап: $stage · раунд: ${round:-—} · шаг: $step · текущий: ${cur:-—} · статус: $st"
echo "Дальше по плану: ${na:-—}"

case "$st" in
  done|idle|"")
    echo "STATE: OK — шаг завершён. Продолжай с next_action." ;;
  waiting_author)
    echo "STATE: WAITING — ждём ответа автора. Задай вопрос заново:"
    echo "  $pq" ;;
  running)
    echo "STATE: INTERRUPTED — шаг «$step $cur» оборвался."
    # Кто пишет на этом шаге: агент слоя, stats, triage или сам оркестратор
    agent=""; paths=()
    case "$step" in
      stats) agent="stats"; paths=(project/layers/stats) ;;
      agent)
        agent="$cur"
        if [ "$cur" = "triage" ]; then paths=(project/triage.md)
        elif [ -n "$cur" ] && [ -d "project/layers/$cur" ]; then paths=("project/layers/$cur"); fi ;;
    esac
    committed=0
    if [ -n "$cp" ] && git cat-file -e "$cp^{commit}" 2>/dev/null; then
      echo; echo "Коммиты после чекпоинта $cp:"
      git log --oneline "$cp..HEAD" | sed 's/^/  /'
      if [ -n "$agent" ] && git log --format=%s "$cp..HEAD" | grep -q "^$agent: "; then
        committed=1
        echo "  → $agent успел закоммитить результат: шаг можно считать выполненным,"
        echo "    обнови state.md (step_status: done) и покажи автору отчёт по summary.md."
      fi
    fi
    echo; echo "Незакоммиченные изменения в project/:"
    git status --short -- project | sed 's/^/  /'
    [ -z "$(git status --porcelain -- project)" ] && echo "  (нет)"
    if [ -n "$(git status --porcelain -- project/requests)" ]; then
      echo "  → есть незакоммиченные запросы в project/requests/: их создал прерванный шаг,"
      echo "    проверь и закоммить вместе с ним (или удали, если шаг перезапускается с начала)."
    fi
    if [ -n "$agent" ] && [ ${#paths[@]} -gt 0 ]; then
      if [ -n "$(git status --porcelain -- "${paths[@]}")" ]; then
        echo "  → у $agent есть недописанная работа (${paths[*]}). Запусти $agent в режиме продолжения:"
        echo "    «Продолжи прерванный шаг: часть файлов уже записана, проверь их, не дублируй, доделай и закоммить»."
        [ "$step" = "stats" ] && echo "    Проверяемый слой: ${cur:-см. next_action}."
      elif [ $committed -eq 0 ]; then
        echo "  → $agent ничего не записал: перезапусти шаг с начала."
      fi
    else
      echo "  → шаг «$step» пишет сам оркестратор (plan.md, решения, арена, ответы автора)."
      echo "    Допиши по git diff ниже и закоммить; если не уверен — покажи автору git status."
      git diff --stat -- project | sed 's/^/    /'
    fi ;;
  *) echo "STATE: неизвестный step_status '$st' — проверь project/state.md вручную." ;;
esac

echo; echo "Устаревшие факты:"
scripts/stale.sh 2>&1 | sed 's/^/  /' | tail -n 10
echo; echo "Проверка данных:"
scripts/validate.sh 2>&1 | sed 's/^/  /' | tail -n 15
