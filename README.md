# Startup Idea Analyzer

Шаблон репозитория для разбора одной идеи стартапа командой ИИ-агентов
(Claude Code сабагенты). Каждый агент хранит исследования в своём слое,
в общий контекст попадает только одностраничное заключение, а решения
ссылаются на конкретные факты с источниками.

## Быстрый старт

```bash
git clone https://github.com/CoffeeZombieTux/startup-idea-analyzer.git ProjectA
cd ProjectA
git remote rename origin upstream          # движок
git remote add origin <репозиторий-идеи>   # данные этой идеи
scripts/new-idea.sh                        # очистить пример и начать свою идею
```

Запустите `claude`: сначала он задаст уточняющие вопросы об идее
(для кого, страна, B2B/B2C, монетизация) и запишет ответы в `project/idea.md`.
Затем агент `triage` даст быструю предоценку: барьеры (лицензии, аккредитации),
перегретость рынка, варианты смены вектора. Вы решаете: go, pivot или stop.
После go:
«Проанализируй идею: market, competitors, legal, затем red-team».

Обновить движок: `git pull upstream main`.

## Структура

```
CLAUDE.md               правила оркестратора (что читать, чего не читать)
.claude/agents/         определения агентов (движок)
schemas/                форматы source / finding / summary / decision / request
scripts/                stale.sh (устаревшие факты), new-idea.sh, validate.sh
project/                данные идеи
  idea.md
  triage.md             быстрая предоценка и решение автора
  decisions/            ADR: index.md + D-XXX-*.md
  requests/             межслойные запросы
  layers/<agent>/
    summary.md          ← только это видит оркестратор
    findings/           атомарные факты F-<LAYER>-NNN
    sources/            сырьё S-<LAYER>-NNN
    log.md              что исследовалось и когда
```

Цепочка «почему»: `D-001` → `because: [F-LEGAL-001, …]` → `sources: [S-LEGAL-001]` → URL + выдержка.

## Пример

В `project/` лежит заполненный пример на тестовой идее
«персональные наборы БАДов по подписке в Чехии» (слой legal + решение D-001).
Данные примера иллюстративные, проверьте их перед реальным использованием.
