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
    echo "STATE: нет project/state.md, но интервью пройдено. Восстанови состояние по plan.md и git log."
  else
    echo "STATE: новый проект. Начни с Шага 0 (интервью)."
  fi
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
    layer=""; committed=0
    [ -n "$cur" ] && [ -d "project/layers/$cur" ] && layer="project/layers/$cur"
    if [ -n "$cp" ] && git cat-file -e "$cp^{commit}" 2>/dev/null; then
      echo; echo "Коммиты после чекпоинта $cp:"
      git log --oneline "$cp..HEAD" | sed 's/^/  /'
      if [ -n "$cur" ] && git log --format=%s "$cp..HEAD" | grep -q "^$cur: "; then
        committed=1
        echo "  → агент $cur успел закоммитить результат: шаг можно считать выполненным,"
        echo "    обнови state.md (step_status: done) и покажи автору отчёт по summary.md."
      fi
    fi
    echo; echo "Незакоммиченные изменения в project/:"
    git status --short -- project | sed 's/^/  /'
    [ -z "$(git status --porcelain -- project)" ] && echo "  (нет)"
    if [ -n "$layer" ] && [ -n "$(git status --porcelain -- "$layer")" ]; then
      echo "  → в слое $cur есть недописанная работа. Запусти $cur в режиме продолжения:"
      echo "    «Продолжи прерванный шаг: часть файлов уже записана, проверь их, не дублируй, доделай и закоммить»."
    elif [ -n "$layer" ] && [ $committed -eq 0 ]; then
      echo "  → в слое $cur ничего не записано: перезапусти шаг с начала."
    fi ;;
  *) echo "STATE: неизвестный step_status '$st' — проверь project/state.md вручную." ;;
esac

echo; echo "Проверка данных:"
scripts/validate.sh 2>&1 | sed 's/^/  /' | tail -n 15
