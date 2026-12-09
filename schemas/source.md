# Schema: source

Сырой материал. Его читает только агент-владелец слоя и historian.
Путь: `project/layers/<layer>/sources/S-<LAYER>-NNN.md`

```yaml
---
id: S-LEGAL-001            # обязательно
layer: legal               # обязательно
title: "..."               # обязательно
url: https://...           # обязательно, если источник онлайн
type: law                  # law | regulation | article | dataset | review | forum | report | interview | other
retrieved_at: 2026-12-09   # обязательно
---
```

Тело: дословные выдержки (в кавычках, с указанием раздела/параграфа) и краткий пересказ.
Не перефразируйте закон так, чтобы потерялся смысл, — цитируйте.
