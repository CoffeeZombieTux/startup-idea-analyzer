# Schema: finding

Атомарный факт. Один файл = одно утверждение.
Путь: `project/layers/<layer>/findings/F-<LAYER>-NNN.md`

```yaml
---
id: F-LEGAL-001            # обязательно; F-<LAYER>-<3 цифры>, уникален в слое
layer: legal               # обязательно; совпадает с папкой слоя
claim: "..."               # обязательно; одно проверяемое утверждение
sources: [S-LEGAL-001]     # обязательно; ID из sources/, [model_knowledge] или [author_answer]
checked_at: 2026-12-09     # обязательно; дата последней проверки (YYYY-MM-DD)
confidence: high           # обязательно; high | medium | low (нет данных — факт не создаём, см. ниже)
jurisdiction: CZ           # опционально; ISO-код страны, EU, global
tags: [regulation]         # опционально
supersedes: null           # опционально; ID факта, который этот заменяет
estimate: false            # опционально; true, если число — оценка, а не цифра из источника
calc: null                 # обязательно при estimate: true — как посчитано (лучше команда scripts/calc.py)
# только для слоя stats:
verifies: null             # ID проверенного факта
stats_status: null         # verified | disputed | unsupported
corrected_value: null
---
```

Тело (необязательно): короткое пояснение, оговорки, противоречия.

## Правила для чисел
- Любое число в `claim` — либо из источника в `sources`, либо `estimate: true` с `calc`.
  Число «из головы» без расчёта запрещено.
- Производные показатели (TAM/SAM/SOM, маржа, LTV, окупаемость, безубыточность) считаются
  через `scripts/calc.py`, а не в уме.
- Статус проверки ставит только агент `stats` (в своём слое, `project/layers/stats/registry.md`).

## Префиксы ID по слоям
Факт `F-<PREFIX>-NNN`, источник `S-<PREFIX>-NNN`. Другие префиксы — ошибка `validate.sh`.

| Слой | Префикс | Слой | Префикс |
|---|---|---|---|
| customer | CUST | finance | FIN |
| market | MARKET | founder | FOUNDER |
| competitors | COMP | investor | INV |
| graveyard | GRAVE | stats | STATS |
| distribution | DIST | red-team | REDTEAM |
| tech | TECH | experiments | EXP |
| legal | LEGAL | | |

## Правила
- Списки (`sources`, `tags`) пишутся в одну строку: `[S-LEGAL-001, S-LEGAL-002]`.
- Нет данных — факт не создаётся: вопрос идёт в «Открытые вопросы» `summary.md`,
  а `confidence: insufficient` ставится у summary, не у факта.
- `sources: [model_knowledge]` ⇒ `confidence: low`. Без исключений.
- `sources: [author_answer]` — факт об авторе со слов автора (слой founder); дата ответа в теле.
- Факт не редактируют по смыслу: если картина изменилась, создают новый с `supersedes`.
- Факт старше 6 месяцев по `checked_at` считается устаревшим (`scripts/stale.sh`).
