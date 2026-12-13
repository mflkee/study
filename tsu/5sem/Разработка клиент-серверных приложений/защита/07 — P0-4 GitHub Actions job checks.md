# 07. P0-4. GitHub Actions: job `checks` и гейт деплоя

**Workflow:** `.github/workflows/ci.yml`
**Страница Actions:** https://github.com/mflkee/metroLog/actions
**Зелёный run:** https://github.com/mflkee/metroLog/actions/runs/46799822678
**Job `checks`:** https://github.com/mflkee/metroLog/actions/runs/46799822678/job/143183099836

---

## 1. Зачем это на защите

Это доказательство, что тесты — не «я запустил у себя», а **обязательный этап доставки**:

- CI запускается на каждый push в `main` и `release/*`;
- job `checks` гоняет линтеры и тесты;
- `deploy-staging` и `deploy-prod` объявляют `needs: [checks, ...]`;
- красный `checks` = образ не собирается/не деплоится.

Формулировка для преподавателя:

> «Тесты гейтят деплой. Это не отчёт для галочки, а условие выпуска».

---

## 2. Структура workflow

Упрощённо:

```
push в main / release/*
        │
        ├── build-images ──────► GHCR (backend + frontend)
        ├── checks ────────────► ruff + pytest + eslint + vitest + check:ui
        ├── version-guard ─────► версии в package.json совпадают
        └── runner-preflight ──► self-hosted runner онлайн
                    │
                    ▼
        deploy-staging (main) / deploy-prod (release/*)
        needs: [checks, version-guard, build-images, runner-preflight]
```

Ключевая строка в `ci.yml`:

```yaml
deploy-staging:
  needs: [checks, version-guard, build-images, runner-preflight]

deploy-prod:
  needs: [checks, version-guard, build-images, runner-preflight]
```

---

## 3. Что делает job `checks`

| Шаг | Команда | Что доказывает |
|---|---|---|
| Backend lint | `uv run --directory backend ruff check .` | код проходит линтер |
| Backend tests | `uv run --directory backend pytest --cov=app --cov-report=term-missing:skip-covered` | 236 тестов + покрытие |
| Frontend lint | `npm --prefix frontend run lint` | eslint чистый |
| Frontend tests | `npm --prefix frontend run test -- --run` | 189 vitest-теста |
| Fleet UI guard | `npm --prefix frontend run check:ui` | UI-гард, проверка файлов образа |

Плюс `actions/checkout`, `astral-sh/setup-uv`, `actions/setup-node` — окружение
воспроизводится с нуля, без локальных зависимостей.

---

## 4. Мини-инструкция: как показать

### Шаг 1. Открой run

https://github.com/mflkee/metroLog/actions/runs/46799822678

Что видно:

- workflow `CI metroLog — build GHCR & deploy`;
- ветка `main`, commit `03374b5`, статус **success**;
- jobs: `build-images`, `runner-preflight`, `version-guard`, `checks`, `deploy-staging`;
- `deploy-prod` — skipped (это `main`, не `release/*`).

### Шаг 2. Открой job `checks`

https://github.com/mflkee/metroLog/actions/runs/46799822678/job/143183099836

Покажи:

1. Все шаги зелёные.
2. Раскрой `Backend tests` — в логе видно `236 passed`.
3. Раскрой `Frontend tests` — в логе видно `33 passed (33)` / `189 passed (189)`.
4. Раскрой `Backend lint` / `Frontend lint` — чисто.

### Шаг 3. Покажи гейт

Открой `ci.yml`, найди `needs: [checks, ...]` у `deploy-staging`/`deploy-prod`.

**Что сказать:**

> «Вот job `checks`: линтеры, pytest с покрытием, eslint, vitest, UI-гард. Вот деплой:
> он зависит от `checks`. Если тесты красные, деплой не стартует — это и есть гейт».

---

## 5. Команды, если есть `gh`

На этой машине `gh` не установлен, но на защите может быть. Команды:

```bash
gh run list -R mflkee/metroLog --limit 10
gh run view 46799822678 -R mflkee/metroLog
gh run view 46799822678 -R mflkee/metroLog --log
gh run view 46799822678 -R mflkee/metroLog --json jobs \
  --jq '.jobs[] | {name, conclusion}'
```

Если `gh` нет — браузер. Это нормально.

---

## 6. Команды без `gh` (GitHub API)

```bash
# последние run'ы
curl -s "https://api.github.com/repos/mflkee/metroLog/actions/runs?per_page=5" \
  | jq '.workflow_runs[] | {id, name, head_branch, head_sha: .head_sha[0:7], conclusion}'

# jobs конкретного run'а
curl -s "https://api.github.com/repos/mflkee/metroLog/actions/runs/46799822678/jobs" \
  | jq '.jobs[] | {name, conclusion, steps: [.steps[] | {name, conclusion}]}'
```

Это можно запустить на защите, если браузер неудобен.

---

## 7. Что сказать на защите (40 секунд)

> «CI — это не просто «где-то запускаются тесты». Job `checks` гоняет бэкенд- и
> фронтенд-тесты, линтеры и UI-гард. Деплой объявляет `needs: [checks, ...]`, поэтому
> красный `checks` останавливает выпуск. Вот зелёный run, вот шаги, вот зависимость.
>
> Это ответ на вопрос «как вы гарантируете, что тесты действительно проходят?» —
> они проходят в чистом окружении на каждый push, а не только на моей машине.»

---

## 8. Вопросы и ответы

| Вопрос | Ответ |
|---|---|
| Почему GitHub Actions, а не Jenkins? | Уже есть GitHub-репозиторий; Actions бесплатны для публичного репо, конфиг в репо. |
| Что такое self-hosted runner? | Машина `mkair-runner`, которая выполняет деплой на стенд; сборка/тесты — на GitHub-hosted. |
| Почему тесты на GitHub-hosted, а деплой на self-hosted? | Тесты не должны занимать прод-машину; деплой требует доступа к Docker/сети стенда. |
| Что если runner offline? | Есть `runner-preflight`: ждёт до ~10 минут и падает с понятной ошибкой, а не «job не стартовал». |
| Что если тест упал? | `checks` красный, `deploy-*` не стартует; нужно исправить и запушить снова. |
| Можно ли запустить вручную? | Да, `workflow_dispatch`. |
| Почему `deploy-prod` skipped? | Это `main`; prod деплоится с `release/*`. |
| Где артефакты? | Образы в GHCR: `ghcr.io/mflkee/metrolog-backend`, `...-frontend`. |
| Сколько идёт? | Обычно несколько минут; тесты ~53 секунды, сборка образов дольше. |

---

## 9. Если CI недоступен

Заранее сделай скриншоты:

1. Список jobs с зелёным `checks`.
2. Раскрытый шаг `Backend tests` с `236 passed`.
3. Раскрытый шаг `Frontend tests` с `189 passed`.
4. Фрагмент `ci.yml` с `needs: [checks, ...]`.

На защите покажи скриншоты и скажи: «Вот зелёный run, вот шаги, вот гейт». Это честный
fallback, если нет интернета.

---

## 10. Чек-лист

- [ ] Ссылка на run открывается.
- [ ] Job `checks` зелёный.
- [ ] Видно `Backend tests` и `Frontend tests`.
- [ ] Можешь показать `needs: [checks, ...]`.
- [ ] Знаешь, что `deploy-prod` только для `release/*`.
- [ ] Есть скриншоты на случай отсутствия интернета.
