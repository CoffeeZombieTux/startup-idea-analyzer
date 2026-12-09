# Schema: request

Запрос одного агента к другому слою. Агенты не пишут в чужие слои.
Путь: `project/requests/R-NNN.md`, плюс строка в `project/requests/index.md`.

```yaml
---
id: R-001
from: red-team
to: legal
status: open                # open | done | rejected
created_at: 2026-12-09
question: "..."
context: [F-REDTEAM-002]
answer_refs: []             # ID фактов, закрывших запрос
---
```
