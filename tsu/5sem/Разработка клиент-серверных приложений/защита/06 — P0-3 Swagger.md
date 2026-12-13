# 06. P0-3. Swagger: как показать HTTP/REST

**Локально:** http://localhost:8000/docs
**OpenAPI JSON локально:** http://localhost:8000/api/v1/openapi.json
**OpenAPI JSON стенда:** https://metrolog.mkair-it.ru/api/v1/openapi.json
**Важно:** на стенде `/docs` — это SPA-заглушка, а не Swagger (см. раздел 6).

---

## 1. Зачем это на защите

Разбалловка для 3/4/5 требует:

> «Используется протокол взаимодействия HTTP/REST (демонстрация работы через, например,
> Postman/Swagger). Реализован базовый CRUD».

Swagger — самый быстрый способ показать:

- все эндпоинты и их группировку;
- схемы запросов/ответов;
- авторизацию через `HTTPBearer`;
- коды ошибок и единый конверт;
- живой запрос без Postman.

---

## 2. Что открыть

### 2.1. Swagger UI

`http://localhost:8000/docs`

Что видно:

- title `metroLog` (или `metroLog API` — зависит от `APP_NAME`), version `0.1.0`;
- теги: `auth`, `equipment`, `events`, `health`, `stats`, `tasks`, `users`, `arshin`;
- 94 пути / 127 операций;
- кнопка **Authorize** (замок) — `HTTPBearer`;
- у каждого эндпоинта — **Try it out**.

### 2.2. OpenAPI JSON

`http://localhost:8000/api/v1/openapi.json`

Это машинная схема: пути, параметры, `requestBody`, `responses`, `components.schemas`,
`securitySchemes.HTTPBearer`. Можно показать, что документация не написана руками, а
генерируется FastAPI.

### 2.3. ReDoc

`http://localhost:8000/redoc`

Альтернативный вид, если Swagger не нравится. Для защиты достаточно Swagger.

---

## 3. Мини-инструкция: сценарий на 2–3 минуты

### Шаг 1. Health

1. Открой `GET /api/v1/health`.
2. **Try it out** → **Execute**.
3. Ожидаемо: 200, `{"status":"ok","service":"backend","environment":"..."}`.

**Что сказать:** «Это liveness, процесс жив».

### Шаг 2. Логин

1. Открой `POST /api/v1/auth/login`.
2. **Try it out**.
3. Тело:

```json
{
  "email": "admin@example.com",
  "password": "********"
}
```

4. **Execute**.
5. Ожидаемо: 200, `access_token`, `user`.

**Что сказать:** «Токен — HMAC-SHA256, stateless, в заголовке `Authorization: Bearer`».

### Шаг 3. Authorize

1. Скопируй `access_token` из ответа.
2. Нажми **Authorize** (замок справа сверху).
3. Вставь токен в поле `Value`.
4. **Authorize** → **Close**.

Теперь все запросы идут с токеном.

### Шаг 4. Список оборудования

1. Открой `GET /api/v1/equipment/page`.
2. **Try it out**.
3. Параметры: `limit=5`, `offset=0`.
4. **Execute**.
5. Ожидаемо: 200, `items`, `total`, `limit`, `offset`.

**Что сказать:** «Пагинация, метаданные, права на папки — всё в одном эндпоинте».

### Шаг 5. Ошибка 422

1. Открой `GET /api/v1/equipment/page`.
2. `per_page=0`.
3. **Execute**.
4. Ожидаемо: 422,

```json
{
  "detail": "Validation failed for field 'per_page': ...",
  "error_code": "VALIDATION_ERROR",
  "field": "per_page"
}
```

**Что сказать:** «Валидация query-параметров и единый формат ошибок».

### Шаг 6. Ошибка 401

1. Нажми **Authorize** → **Logout**.
2. Повтори `GET /api/v1/equipment/page`.
3. Ожидаемо: 401, `error_code=UNAUTHORIZED`.

**Что сказать:** «Без токена — 401; с чужими правами — 404, чтобы не раскрывать объект».

---

## 4. Что сказать на защите (40 секунд)

> «FastAPI генерирует OpenAPI из кода: 94 пути, 127 операций, схемы Pydantic, security-схема
> `HTTPBearer`. В Swagger можно выполнить любой запрос: вот health, вот логин, вот список
> оборудования с пагинацией. Ошибки тоже типизированы: 422 возвращает `error_code` и `field`.
> Это и есть демонстрация HTTP/REST из требований — без Postman, но при необходимости API
> можно дергать curl или Slumber».

---

## 5. Полезные curl-команды (если Swagger недоступен)

```bash
BASE=http://localhost:8000/api/v1

# health
curl -s "$BASE/health" | jq

# login
TOKEN=$(curl -s -X POST "$BASE/auth/login" \
  -H "Content-Type: application/json" \
  -d '{"email":"'"$BOOTSTRAP_ADMIN_EMAIL"'","password":"'"$BOOTSTRAP_ADMIN_PASSWORD"'"}' \
  | jq -r .access_token)

# список
curl -s "$BASE/equipment/page?limit=5&offset=0" \
  -H "Authorization: Bearer $TOKEN" \
  | jq '{total, limit, offset, n:(.items|length)}'

# 422
curl -s "$BASE/equipment/page?per_page=0" \
  -H "Authorization: Bearer $TOKEN" | jq

# OpenAPI
curl -s "$BASE/openapi.json" | jq '.info, (.paths | keys | length)'
```

---

## 6. Важно: `/docs` на стенде — не Swagger

Проверено 30.11.2026:

- `https://metrolog.mkair-it.ru/api/v1/health` → 200, JSON;
- `https://metrolog.mkair-it.ru/api/v1/openapi.json` → 200, OpenAPI;
- `https://metrolog.mkair-it.ru/docs` → 200, **HTML React-приложения** (SPA-заглушка).

Причина: nginx проксирует только `/api/`, а `/docs` отдаёт фронтенду. Поэтому:

- **Swagger UI показывай локально:** `http://localhost:8000/docs`;
- на стенде можно показать **OpenAPI JSON** и `curl`;
- не говори «вот Swagger» на `https://metrolog.mkair-it.ru/docs` — там его нет.

Если хочется красивый Swagger на стенде, можно временно поднять локальный backend или
открыть OpenAPI JSON в онлайн-редакторе Swagger. Но это не обязательно.

---

## 7. Как поднять локальный backend (заранее)

```bash
cd ~/projects/metroLog
cp -n .env.example .env
npm run docker:up
npm run docker:migrate
```

Проверка:

```bash
curl -s http://localhost:8000/api/v1/health | jq
open http://localhost:8000/docs
```

Если Docker не работает — используй fallback из раздела 6.

---

## 8. Вопросы и ответы

| Вопрос | Ответ |
|---|---|
| Откуда берётся Swagger? | FastAPI генерирует OpenAPI из аннотаций, Pydantic-схем и роутов. Руками не пишется. |
| Где security? | `HTTPBearer`: кнопка Authorize, заголовок `Authorization: Bearer <token>`. |
| Почему 94 пути, а операций 127? | У части путей несколько методов (GET/POST/PATCH/DELETE); OpenAPI считает операции. |
| Это REST? | Да: ресурсы, HTTP-методы, статусы, JSON, stateless-токен. |
| Где версия API? | Префикс `/api/v1`; OpenAPI — `/api/v1/openapi.json`. |
| Можно ли использовать Postman? | Да, но Swagger уже встроен и всегда синхронизирован с кодом. |
| Что такое `slumber.yml`? | Коллекция запросов к **внешнему Аршину**, не к API metroLog. Не путать. |
| Почему на стенде docs — React? | Nginx проксирует только `/api/`; `/docs` попадает в SPA-fallback. |

---

## 9. Чек-лист

- [ ] Локальный backend поднят, `/docs` открывается.
- [ ] Знаешь, что на стенде `/docs` — не Swagger.
- [ ] Умеешь логиниться через Swagger и нажимать Authorize.
- [ ] Показываешь `/equipment/page` и 422.
- [ ] Можешь объяснить, откуда берётся OpenAPI.
- [ ] Знаешь, что `slumber.yml` — про Аршин, а не про metroLog.
