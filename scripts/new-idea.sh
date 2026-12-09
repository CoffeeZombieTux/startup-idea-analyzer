#!/usr/bin/env bash
# Очищает пример и создаёт пустую структуру project/ для новой идеи.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
read -r -p "Удалить пример в project/ и начать новую идею? [y/N] " ok
[ "$ok" = "y" ] || exit 0
rm -rf "$ROOT/project"
mkdir -p "$ROOT"/project/{decisions,requests}
for l in customer market competitors graveyard distribution tech legal finance founder investor stats red-team experiments; do
  mkdir -p "$ROOT/project/layers/$l"/{sources,findings}
  touch "$ROOT/project/layers/$l"/{sources,findings}/.gitkeep
  printf -- "---\nlayer: %s\nupdated_at: null\nconfidence: insufficient\nbased_on: []\nopen_questions: 0\n---\n\nЕщё не исследовано.\n" "$l" > "$ROOT/project/layers/$l/summary.md"
  printf "# %s log\n\n| Дата | Что исследовано | По запросу |\n|---|---|---|\n" "$l" > "$ROOT/project/layers/$l/log.md"
done
printf "# Реестр проверок чисел\n\n| Факт | Статус | Проверка | Почему |\n|---|---|---|---|\n" > "$ROOT/project/layers/stats/registry.md"
mkdir -p "$ROOT/project/layers/experiments"/{experiments,assets}
touch "$ROOT/project/layers/experiments"/{experiments,assets}/.gitkeep
printf "# Решения\n\n| ID | Решение | Статус | Дата |\n|---|---|---|---|\n" > "$ROOT/project/decisions/index.md"
printf "# Запросы между слоями\n\n| ID | От | Кому | Статус | Вопрос |\n|---|---|---|---|---|\n" > "$ROOT/project/requests/index.md"
cat > "$ROOT/project/idea.md" <<'IDEA'
---
intake: draft
goal: unknown
updated_at: null
type: null
model: null
geography: []
segment: null
monetization: null
open_questions: []
---

# Идея

## Одной фразой

## Проблема (кому и как болит)

## Решение

## Целевой клиент и рынок (страна)

## Как зарабатываем

## Откуда первые 100 клиентов

## Почему мы (навыки, опыт, доступ)
IDEA
cat > "$ROOT/project/state.md" <<'STATE'
---
stage: intake
round: null
step: idle
current: null
step_status: idle
started_at: null
checkpoint: null
pending_question: null
next_action: "Шаг 0: интервью об идее"
---

## Журнал
STATE
git -C "$ROOT" rev-parse HEAD > "$ROOT/.engine-version" 2>/dev/null || true
echo "Готово. Запустите claude: он задаст уточняющие вопросы и заполнит project/idea.md."
