#!/usr/bin/env bash
# Обновляет движок (агенты, схемы, скрипты, CLAUDE.md) из upstream, НЕ трогая project/.
#
# Почему не `git pull upstream main`: в upstream лежит пример в project/, и pull смешал бы
# его с данными вашей идеи. Этот скрипт берёт из upstream только файлы движка.
#
# Использование:  scripts/update-engine.sh [remote] [branch]   (по умолчанию upstream main)
#                 scripts/update-engine.sh --dry-run            только показать, что изменится
set -euo pipefail
DRY=0
[ "${1:-}" = "--dry-run" ] && { DRY=1; shift; }
REMOTE="${1:-upstream}"
BRANCH="${2:-main}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

ENGINE=(CLAUDE.md README.md .gitignore .claude schemas scripts config)
STAMP=".engine-version"

git remote get-url "$REMOTE" >/dev/null 2>&1 || {
  echo "Нет remote '$REMOTE'. Добавьте: git remote add upstream https://github.com/CoffeeZombieTux/startup-idea-analyzer.git"; exit 1; }

if [ -n "$(git status --porcelain -- "${ENGINE[@]}")" ]; then
  echo "В файлах движка есть незакоммиченные изменения:"; git status --short -- "${ENGINE[@]}"
  echo "Закоммитьте или отмените их, затем запустите снова."; exit 1
fi

git fetch --quiet "$REMOTE" "$BRANCH"
NEW="$(git rev-parse "$REMOTE/$BRANCH")"
OLD="$(cat "$STAMP" 2>/dev/null || true)"

if [ "$OLD" = "$NEW" ]; then echo "Движок уже актуален ($NEW)."; exit 0; fi

# Что изменилось в движке upstream с прошлой синхронизации
echo "Движок: ${OLD:-неизвестно} → $NEW"
if [ -n "$OLD" ] && git cat-file -e "$OLD^{commit}" 2>/dev/null; then
  echo; echo "Изменения upstream:"; git log --oneline "$OLD..$NEW" -- "${ENGINE[@]}" | sed 's/^/  /'
  DELETED="$(git diff --name-only --diff-filter=D "$OLD" "$NEW" -- "${ENGINE[@]}")"
else
  echo "(прошлая версия движка неизвестна — удалённые в upstream файлы не будут удалены)"
  DELETED=""
fi
echo; echo "Файлы, которые изменятся у вас:"
git diff --stat HEAD "$NEW" -- "${ENGINE[@]}" | sed 's/^/  /'
if [ -n "$DELETED" ]; then echo "Будут удалены (удалены в upstream):"; echo "$DELETED" | sed 's/^/  /'; fi

if [ $DRY -eq 1 ]; then echo; echo "--dry-run: ничего не изменено."; exit 0; fi

for p in "${ENGINE[@]}"; do
  if git cat-file -e "$NEW:$p" 2>/dev/null; then git checkout "$NEW" -- "$p"; fi
done
if [ -n "$DELETED" ]; then
  while read -r f; do
    if [ -e "$f" ]; then git rm -q -- "$f"; fi
  done <<< "$DELETED"
fi
echo "$NEW" > "$STAMP"
git add -- "${ENGINE[@]}" "$STAMP" 2>/dev/null || git add -- "$STAMP"
# Новые файлы агентов приходят с моделями движка — возвращаем ваши из models.local.json
python3 scripts/models.py apply >/dev/null && git add .claude/agents
git commit -q -m "engine: update from $REMOTE/$BRANCH ${NEW:0:7}"
echo; echo "Готово: коммит $(git rev-parse --short HEAD). project/ не тронут."

# Проверяем данные идеи по новым схемам
if ! scripts/validate.sh; then
  echo
  echo "Новые схемы движка не совпадают с вашими данными. Попросите Claude:"
  echo "  «Движок обновился, приведи project/ к новым схемам, ничего не выдумывая»."
fi
