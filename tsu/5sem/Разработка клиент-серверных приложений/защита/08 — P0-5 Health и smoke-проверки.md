# 08. P0-5. Health и smoke-проверки

**Эндпоинты:** `GET /api/v1/health`, `GET /api/v1/health/ready`
**Код:** `backend/app/api/v1/routes/health.py`
**Тесты:** `backend/tests/test_health.py`

---

## 1. Зачем это на защите

Это быстрый и наглядный ответ на вопрос «как понять, что система жива и готова обслуживать
запросы». Плюс это часть деплоя: `deploy-staging` проверяет readiness после `up -d`.

Две разные проверки:

| Эндпоинт | Смысл | Что проверяет |
|---|---|---|
| `/health` | liveness | процесс жив, приложение отвечает |
| `/health/ready` | readiness | БД доступна, Redis (если включён) |

---

## 2. Код

`backend/app/api/v1/routes/health.py`:

```python
@router.get("/health", response_model=HealthStatus)
async def healthcheck() -> HealthStatus:
    return HealthStatus(status="ok", service="backend", environment=settings.app_env)


@router.get("/health/ready", response_model=ReadinessStatus)
async def readiness_check(db: DbSession) -> ReadinessStatus:
    try:
        db.execute(text("SELECT 1"))
    except Exception as exc:
        raise HTTPException(status_code=503, detail="Database connection failed.") from exc

    if not settings.notification_queue_enabled:
        return ReadinessStatus(status="ready", database="ok", redis="disabled")

    try:
        redis_ok = check_redis_connection()
    except Exception as exc:
        raise HTTPException(status_code=503, detail="Redis connection failed.") from exc

    if not redis_ok:
        raise HTTPException(status_code=503, detail="Redis connection failed.")

    return ReadinessStatus(status="ready", database="ok", redis="ok")
```

Что важно:

- readiness делает реальный `SELECT 1`;
- если БД недоступна — 503;
- если очередь включена — проверяется Redis;
- если очередь выключена — `redis: "disabled"`, и это нормально для тестов/локального режима.

---

## 3. Мини-инструкция: локально

### 3.1. Поднять стек

```bash
cd ~/projects/metroLog
cp -n .env.example .env
npm run docker:up
npm run docker:migrate
```

### 3.2. Проверить

```bash
curl -s http://localhost:8000/api/v1/health | jq
curl -s http://localhost:8000/api/v1/health/ready | jq
```

Ожидаемо:

```json
{"status":"ok","service":"backend","environment":"development"}
{"status":"ready","database":"ok","redis":"ok"}
```

### 3.3. Проверить негативный сценарий (по желанию)

Останови Postgres:

```bash
docker compose stop postgres
curl -i http://localhost:8000/api/v1/health/ready
```

Ожидаемо: 503, `Database connection failed.` Верни обратно:

```bash
docker compose start postgres
```

**Что сказать:** «Readiness реально проверяет БД, а не просто возвращает ok».

---

## 4. Мини-инструкция: стенд

```bash
curl -s https://metrolog.mkair-it.ru/api/v1/health | jq
curl -s https://metrolog.mkair-it.ru/api/v1/health/ready | jq
```

Проверено 30.11.2026: `/health` отвечает 200. Readiness может быть `redis: ok` или
`disabled` — зависит от конфигурации стенда.

---

## 5. Smoke-сценарий для деплоя

В `docker-compose.staging.yml` деплой после `up -d` делает:

```bash
curl -fsS http://127.0.0.1:9000/api/v1/health/ready
```

Если 503 — деплой падает. Это защита от «контейнер поднялся, но БД не подключилась».

**Что сказать:**

> «После деплоя проверяется не просто `docker ps`, а readiness. Если БД не готова, деплой
> считается неуспешным. Это лучше, чем узнать о проблеме от пользователей».

---

## 6. Порты и адреса

| Что | Локально | Стенд |
|---|---|---|
| Backend API | `http://localhost:8000/api/v1` | `https://metrolog.mkair-it.ru/api/v1` |
| Swagger | `http://localhost:8000/docs` | нет (SPA-заглушка) |
| Frontend | `http://localhost:5173` | `https://metrolog.mkair-it.ru` |
| Staging backend | `http://localhost:9000/api/v1` | — |
| PostgreSQL | `localhost:5432` (docker) | внутри compose |
| Redis | `localhost:6379` (docker) | внутри compose |

---

## 7. Что сказать на защите (30 секунд)

> «Есть две проверки: liveness и readiness. `/health` просто говорит, что процесс жив.
> `/health/ready` делает `SELECT 1` в БД и, если очередь включена, проверяет Redis. Если БД
> недоступна — 503. Деплой использует именно readiness, поэтому контейнер не получает трафик,
> пока не готов.»

---

## 8. Вопросы и ответы

| Вопрос | Ответ |
|---|---|
| Зачем два эндпоинта? | Liveness и readiness решают разные задачи: «жив» и «готов обслуживать». |
| Почему readiness делает `SELECT 1`? | Проверить реальное соединение с БД, а не только наличие конфига. |
| Почему Redis иногда `disabled`? | Очередь уведомлений выключена в тестах/локально; это штатный режим. |
| Что если Redis упал? | Readiness вернёт 503, деплой/оркестратор не отправит трафик. |
| Это тестируется? | Да, `tests/test_health.py`: `test_healthcheck`, `test_readiness`. |
| Почему 503, а не 500? | 503 Service Unavailable — временная недоступность зависимости. |

---

## 9. Чек-лист

- [ ] `/health` открывается локально или на стенде.
- [ ] `/health/ready` открывается.
- [ ] Знаешь разницу liveness/readiness.
- [ ] Знаешь, что readiness проверяет БД и Redis.
- [ ] Можешь показать 503 при остановленной БД (если успеешь).
- [ ] Знаешь, что деплой проверяет readiness.
