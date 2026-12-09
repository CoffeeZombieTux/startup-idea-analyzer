# Schema: decision (ADR)

Путь: `project/decisions/D-NNN-<slug>.md`, плюс строка в `project/decisions/index.md`.

```yaml
---
id: D-001
title: "..."
topic: legal_form           # опционально; тема из повестки grill-me (schemas/grill.md)
status: accepted            # proposed | accepted | superseded | needs_review
date: 2026-12-09
because: [F-LEGAL-001, F-MARKET-003]    # обязательно, хотя бы один факт
author_reasoning: "..."     # опционально; почему выбрал автор, его словами
rejected_alternatives:
  - option: "..."
    why_not: "..."
    refs: [F-LEGAL-002]
supersedes: null
---
```

Тело: контекст, решение, последствия.

## Правила
- Если любой факт из `because` устарел или заменён — `status: needs_review`.
- Строка в index.md: `| D-001 | title | status | date |`.
