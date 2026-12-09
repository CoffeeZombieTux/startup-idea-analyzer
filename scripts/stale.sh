#!/usr/bin/env bash
# Выводит факты с checked_at старше N месяцев (по умолчанию 6)
# и решения, которые на них опираются. Работает на Linux и macOS.
set -euo pipefail
MONTHS="${1:-6}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if date -v-1m +%F >/dev/null 2>&1; then
  CUTOFF="$(date -v-"${MONTHS}"m +%F)"          # BSD/macOS
else
  CUTOFF="$(date -d "-${MONTHS} months" +%F)"   # GNU/Linux
fi

field() { sed -n "s/^$2:[[:space:]]*//p" "$1" | head -n1 | tr -d '"'; }

stale_ids=()
echo "Факты с checked_at < $CUTOFF:"
for f in "$ROOT"/project/layers/*/findings/F-*.md; do
  [ -e "$f" ] || continue
  checked="$(field "$f" checked_at)"
  if [[ -n "$checked" && "$checked" < "$CUTOFF" ]]; then
    id="$(field "$f" id)"
    stale_ids+=("$id")
    echo "  $id  ($checked)  ${f#$ROOT/}"
  fi
done
[ ${#stale_ids[@]} -eq 0 ] && { echo "  нет"; exit 0; }

echo
echo "Решения, опирающиеся на устаревшие факты (нужен status: needs_review):"
for d in "$ROOT"/project/decisions/D-*.md; do
  [ -e "$d" ] || continue
  for id in "${stale_ids[@]}"; do
    if grep -q "\b$id\b" "$d"; then
      echo "  $(field "$d" id) ← $id"
    fi
  done
done
