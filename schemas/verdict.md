# Schema: verdict (v1)

Финальный вердикт идеи. Путь: `project/verdict.md`.
**Формат фиксирован**, чтобы вердикты разных идей (разных репозиториев) можно было
сравнивать скриптом `scripts/compare.sh`. Не добавляй, не переименовывай и не удаляй ключи.
Неизвестное значение — `null`, а не пропуск ключа.

```yaml
---
schema: verdict/v1
idea: "Наборы БАДов по подписке в Чехии"        # одной фразой
date: 2026-12-09
rounds_completed: 3
verdict: go_with_conditions      # go | go_with_conditions | pivot | stop
conditions: []                   # условия для go_with_conditions
dimensions:                      # оценка 1–5 и уверенность по каждому измерению; без общей цифры
  problem:       {score: 3, confidence: medium}
  market:        {score: 3, confidence: medium}
  competition:   {score: 2, confidence: high}
  distribution:  {score: 2, confidence: low}
  monetization:  {score: 3, confidence: low}
  founder_fit:   {score: 2, confidence: high}
  risks:         {score: 2, confidence: medium}   # 5 = риски низкие
key_numbers:                     # число, диапазон [min, max] или null
  startup_capital_eur: [3000, 8000]
  time_to_first_revenue_months: null
  break_even_months: null
  cac_eur: null
  price_eur: 29
numbers_basis:                   # для КАЖДОГО ненулевого key_numbers — ID проверки stats со stats_status: verified
  startup_capital_eur: F-STATS-001
  price_eur: F-STATS-002
decisions:
  legal_form: s.r.o.
  funding: own_funds
  first_segment: "..."
  first_market: CZ
  pricing: subscription
  channel: "..."
top_risks:                       # ровно 3, самый опасный первым
  - {risk: "...", refs: [F-REDTEAM-001]}      # refs не пустые: ID фактов
  - {risk: "...", refs: [F-REDTEAM-002]}
  - {risk: "...", refs: [F-MARKET-004, F-COMP-002]}
kill_criteria: ["..."]           # при каких результатах останавливаемся
next_experiments: [E-001]        # существующие E-NNN или []
arena_result: idea_holds_with_conditions
---
```

В `key_numbers` попадают только числа со `stats_status: verified`; непроверенное — `null`.
`scripts/validate.sh` проверяет: каждому ненулевому числу соответствует ключ в `numbers_basis`,
этот ID — существующий факт `F-STATS-*` со `stats_status: verified`; `score` 1–5;
`confidence` из `high | medium | low | insufficient | conflicting`; у каждого риска есть `refs`;
`next_experiments` существуют.

## Шкала score
1 — убивает идею · 2 — серьёзная проблема · 3 — нейтрально / непонятно · 4 — сильная сторона · 5 — явное преимущество.

## Тело (свободный текст, не для сравнения)
`## Вердикт в двух абзацах`, `## Почему не выше`, `## Что изменит вердикт`.
Каждое утверждение — с ID фактов или решений.
