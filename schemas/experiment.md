# Schema: experiment

Дешёвая проверка рискованного допущения.
Путь: `project/layers/experiments/experiments/E-NNN.md`.

```yaml
---
id: E-001
assumption: "Люди готовы платить €25 в месяц за набор"   # что проверяем
tests: [F-MARKET-003, F-REDTEAM-001]   # на каких фактах и рисках держится допущение
method: landing                       # landing | ads | interviews | preorder | concierge | survey | other
budget_eur: 50
duration_days: 7
metric: "конверсия посетителей в предзаказ"
success_criterion: ">= 3% при >= 300 посетителях"   # задаётся ДО запуска
status: planned                       # planned | running | passed | failed | inconclusive
result: null                          # фактические цифры после проведения
result_date: null
result_fact: null                     # F-EXP-NNN после записи результата
---
```

## Тело
- **Почему это допущение рискованное** — со ссылками на факты.
- **Как провести** — пошагово, чтобы автор мог сделать сам.
- **Материалы** — ссылки на `assets/` (лендинг, объявления, опрос).
- **Если успех / если провал** — что делаем дальше в каждом случае.

## Правила
- `success_criterion` не меняется после запуска.
- `passed` только если критерий выполнен полностью; на грани — `inconclusive`.
