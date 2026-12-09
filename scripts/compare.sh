#!/usr/bin/env bash
# Сравнивает вердикты нескольких идей (репозиториев) по фиксированной схеме verdict/v1.
# Использование: scripts/compare.sh ~/ideas/ProjectA ~/ideas/ProjectB ...
#                (без аргументов — все папки рядом с текущим репозиторием, где есть project/verdict.md)
set -euo pipefail
if [ $# -eq 0 ]; then
  ROOT="$(cd "$(dirname "$0")/.." && pwd)"
  set -- "$(dirname "$ROOT")"/*/
fi

get() { # file key  -> верхнеуровневое скалярное значение
  sed -n "s/^$2:[[:space:]]*//p" "$1" | head -n1 | sed 's/[[:space:]]*#.*$//' | tr -d '"'
}
dim() { # file dimension -> "score/conf"
  local line; line="$(grep -E "^[[:space:]]+$2:" "$1" | head -n1)"
  local sc cf
  sc="$(sed -n 's/.*score:[[:space:]]*\([^,}]*\).*/\1/p' <<<"$line")"
  cf="$(sed -n 's/.*confidence:[[:space:]]*\([^,}]*\).*/\1/p' <<<"$line")"
  printf "%s/%s" "${sc:--}" "${cf:0:1}"
}

dims=(problem market competition distribution monetization founder_fit risks)
printf "| Идея | Вердикт | Дата |"; for d in "${dims[@]}"; do printf " %s |" "$d"; done
printf " Капитал € | Юрформа | Финансирование |\n"
printf "%s" "|---|---|---|"; for d in "${dims[@]}"; do printf "%s" "---|"; done; printf "%s\n" "---|---|---|"

found=0
for dir in "$@"; do
  f="${dir%/}/project/verdict.md"
  [ -f "$f" ] || continue
  [ "$(get "$f" schema)" = "verdict/v1" ] || { echo "пропуск $f: не verdict/v1" >&2; continue; }
  found=1
  cap="$(sed -n 's/^[[:space:]]*startup_capital_eur:[[:space:]]*//p' "$f" | head -n1 | sed 's/[[:space:]]*#.*$//')"
  lf="$(sed -n 's/^[[:space:]]*legal_form:[[:space:]]*//p' "$f" | head -n1)"
  fu="$(sed -n 's/^[[:space:]]*funding:[[:space:]]*//p' "$f" | head -n1)"
  printf "| %s | %s | %s |" "$(get "$f" idea | sed 's/|/\\|/g')" "$(get "$f" verdict)" "$(get "$f" date)"
  for d in "${dims[@]}"; do printf " %s |" "$(dim "$f" "$d")"; done
  printf " %s | %s | %s |\n" "$cap" "$lf" "$fu"
done
[ $found -eq 1 ] || echo "Вердиктов не найдено." >&2
echo
echo "score/уверенность: 1–5 / h=high m=medium l=low i=insufficient c=conflicting"
