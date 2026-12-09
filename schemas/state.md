# Schema: state

Состояние процесса для продолжения после обрыва (кончились лимиты, закрыли терминал,
упала сессия). Путь: `project/state.md`. Пишет только оркестратор.

```yaml
---
example: false             # true только у примера в шаблоне: resume.sh скажет начать новую идею
stage: research            # intake | triage | plan | research | grill | arena | final | verdict | done
round: 1                   # 1 | 2 | 3 | null
step: agent                # agent | stats | question | report | grill_topic | arena_turn | idle
current: market            # агент, тема grill-me или ход арены, который сейчас выполняется
step_status: running       # running | done | waiting_author | idle (новый проект)
started_at: 2026-12-09T18:40:00
checkpoint: a1b2c3d        # коммит, после которого начат текущий шаг
pending_question: null     # вопрос автору, на который ещё нет ответа (дословно)
next_action: "запустить stats на слой market"   # что делать дальше — одной строкой
---
```

## Тело
`## Журнал` — последние 10 шагов, новые сверху: `время · шаг · результат · коммит`.

## Протокол чекпоинтов
1. **Перед шагом:** `step_status: running`, `current`, `checkpoint` = текущий `HEAD`,
   коммит `state: start <шаг>`.
2. **Шаг** (агент пишет свой слой и коммитит `<agent>: …`).
3. **После шага:** `step_status: done` или `waiting_author`, `next_action`, строка в журнал,
   коммит `state: done <шаг>`.
4. **Вопрос автору:** `step_status: waiting_author`, вопрос дословно в `pending_question`,
   коммит. После ответа — ответ в `plan.md`, `pending_question: null`, коммит.

Так любой обрыв оставляет одно из трёх состояний — его распознаёт `scripts/resume.sh`:
- `done` / `idle` — шаг завершён, продолжаем с `next_action`;
- `waiting_author` — задать `pending_question` заново;
- `running` — шаг оборвался посередине: см. «Продолжение» в CLAUDE.md.
