# Startup Idea Analyzer — оркестратор

Этот репозиторий анализирует ОДНУ идею стартапа. Описание идеи: `project/idea.md`.
Задача — спорить с идеей на реальных данных, а не поддакивать. Оценка выдаётся
по измерениям с уверенностью по каждому, а не одной цифрой.

## Что ты читаешь (и только это)

- `project/idea.md`
- `project/layers/*/summary.md`
- `project/decisions/index.md`
- `project/requests/index.md`

**НЕ читай** `project/layers/*/findings/`, `project/layers/*/sources/`, `log.md` и
отдельные файлы решений. Если нужна детализация — делегируй агенту слоя
или `historian`. Так контекст оркестратора остаётся маленьким.

## Агенты

| Агент | Слой | Отвечает за |
|---|---|---|
| `market` | `project/layers/market/` | размер, рост, тренд, спрос |
| `competitors` | `project/layers/competitors/` | кто есть, слабые места, мёртвые аналоги |
| `legal` | `project/layers/legal/` | нормативы, лицензии, GDPR, юрисдикции |
| `red-team` | `project/layers/red-team/` | атакует идею, ранжирует риски по «что убьёт раньше» |
| `historian` | только чтение | «почему мы так решили»: решение → факты → источники |

Планируются позже: `customer`, `finance`, `tech`.

## Фреймворк оценки

Проблема · Рынок · Конкуренция · Дистрибуция · Монетизация · Founder-market fit · Риски.
По каждому измерению: вывод + уверенность (`high | medium | low | insufficient | conflicting`)
+ ID фактов, на которых он держится.

## Правила

1. **Один запуск агента = один коммит.** Формат: `<agent>: <что сделано>`,
   например `legal: researched GDPR for user analytics`.
2. **Агенты пишут только в свой слой.** Нужна работа другого слоя — создай
   запрос в `project/requests/` (схема `schemas/request.md`).
3. **Факты без источника** помечаются `confidence: low`, `sources: [model_knowledge]`.
   Цифры рынка без источника запрещены в summary.
4. **Срок годности.** Факт с `checked_at` старше 6 месяцев — устаревший.
   `scripts/stale.sh` выводит устаревшие факты и решения, которые на них опираются;
   такие решения получают `status: needs_review`.
5. **Решения** — это ADR в `project/decisions/` (схема `schemas/decision.md`).
   Поле `because` обязательно и содержит ID фактов.
6. Схемы в `schemas/` строже промптов: файл, не соответствующий схеме, — ошибка.

## Движок и данные

- Движок (обновляется через `git pull upstream main`): `CLAUDE.md`, `.claude/`, `schemas/`, `scripts/`.
- Данные идеи: `project/`. Движок не трогает `project/`, данные не трогают движок.
