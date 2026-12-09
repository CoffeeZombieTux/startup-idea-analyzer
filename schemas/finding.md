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
confidence: high           # обязательно; high | medium | low
jurisdiction: CZ           # опционально; ISO-код страны, EU, global
tags: [regulation]         # опционально
supersedes: null           # опционально; ID факта, который этот заменяет
---
```

Тело (необязательно): короткое пояснение, оговорки, противоречия.

## Правила
- `sources: [model_knowledge]` ⇒ `confidence: low`. Без исключений.
- `sources: [author_answer]` — факт об авторе со слов автора (слой founder); дата ответа в теле.
- Факт не редактируют по смыслу: если картина изменилась, создают новый с `supersedes`.
- Факт старше 6 месяцев по `checked_at` считается устаревшим (`scripts/stale.sh`).
