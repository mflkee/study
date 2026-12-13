# 09. P0-6. SMTP как второй протокол

**Код:** `backend/app/services/notification_service.py`
**Настройки:** `backend/app/core/config.py` (`smtp_*`, `mention_notifications_enabled`)
**Эндпоинт проверки:** `POST /api/v1/auth/test-mention-email`
**Очередь:** Redis + RQ (`app/tasks/notifications.py`)

---

## 1. Зачем это на защите

Разбалловка для 4/5 требует **два протокола взаимодействия**, один из которых HTTP/REST.
В проекте:

- основной — **HTTP/REST** (JSON, `/api/v1`, Swagger);
- второй — **SMTP** (email-уведомления).

Это не «ещё один HTTP-эндпоинт», а другой транспорт и другой сценарий: сервер сам
инициирует исходящее соединение к почтовому серверу.

**Важно:** до защиты согласуй с преподавателем, зачитывается ли SMTP как второй протокол.
Если нет — нужен WebSocket/SSE, это отдельная работа (см. раздел 7).

---

## 2. Где это в коде

### 2.1. Настройки

`app/core/config.py`:

```python
smtp_host: str | None = None
smtp_port: int = 465
smtp_username: str | None = None
smtp_password: str | None = None
smtp_from_email: str | None = None
smtp_from_name: str = "metroLog Robot"
```

Плюс флаг `mention_notifications_enabled`.

### 2.2. Отправка

`app/services/notification_service.py`:

```python
def _send_message(self, message: EmailMessage) -> None:
    self._ensure_transport_configured()
    with smtplib.SMTP_SSL(settings.smtp_host, settings.smtp_port, timeout=20) as client:
        client.login(settings.smtp_username, settings.smtp_password)
        client.send_message(message)
```

Что важно:

- `SMTP_SSL` — шифрованное соединение;
- таймаут 20 секунд, чтобы не висеть вечно;
- `_ensure_transport_configured()` проверяет, что заданы host/username/password/from;
- ошибки заворачиваются в `NotificationDeliveryError` / `NotificationConfigurationError`.

### 2.3. Очередь

Обычные уведомления (упоминания, изменения статусов) ставятся в Redis + RQ, чтобы HTTP-запрос
не ждал SMTP. Если очередь выключена — есть fallback на прямую отправку.

Тестовое письмо через `POST /auth/test-mention-email` отправляется напрямую — это
диагностический эндпоинт, а не бизнес-поток.

---

## 3. Мини-инструкция: настроить и проверить

### 3.1. Задать переменные

В `.env` (не коммитить):

```dotenv
SMTP_HOST=smtp.example.com
SMTP_PORT=465
SMTP_USERNAME=robot@example.com
SMTP_PASSWORD=********
SMTP_FROM_EMAIL=robot@example.com
SMTP_FROM_NAME=metroLog Robot
MENTION_NOTIFICATIONS_ENABLED=true
NOTIFICATION_QUEUE_ENABLED=true
```

Для Gmail/Яндекса нужен пароль приложения, а не обычный пароль.

### 3.2. Перезапустить backend

```bash
cd ~/projects/metroLog
docker compose up -d backend backend-worker
```

### 3.3. Получить токен

```bash
BASE=http://localhost:8000/api/v1

TOKEN=$(curl -s -X POST "$BASE/auth/login" \
  -H "Content-Type: application/json" \
  -d '{"email":"'"$BOOTSTRAP_ADMIN_EMAIL"'","password":"'"$BOOTSTRAP_ADMIN_PASSWORD"'"}' \
  | jq -r .access_token)
```

### 3.4. Отправить тестовое письмо

```bash
curl -s -X POST "$BASE/auth/test-mention-email" \
  -H "Authorization: Bearer $TOKEN" | jq
```

Ожидаемо:

```json
{"message": "Тестовое письмо отправлено."}
```

Проверь почту. Если письмо пришло — покажи на защите.

### 3.5. Если SMTP не настроен

Ответ будет 400 с текстом, каких переменных не хватает:

```json
{
  "detail": "Почтовые уведомления не настроены. Не хватает: SMTP_HOST, SMTP_USERNAME, ...",
  "error_code": "BAD_REQUEST",
  "field": null
}
```

Это тоже полезно: показывает, что конфигурация проверяется, а не падает с 500.

---

## 4. Что сказать на защите (40 секунд)

> «Второй протокол — SMTP. HTTP/REST — основной, а SMTP — исходящие уведомления: упоминания,
> выдача временного пароля, изменения статусов. Отправка вынесена в Redis + RQ, чтобы
> HTTP-запрос не ждал почтовый сервер. Используется `SMTP_SSL` с таймаутом и проверкой
> конфигурации. Есть диагностический эндпоинт, который отправляет тестовое письмо.
>
> Если преподаватель не считает SMTP вторым протоколом — честно скажи: «Тогда нужен
> WebSocket/SSE, это следующий шаг; сейчас есть SMTP и HTTP/REST».»

---

## 5. Вопросы и ответы

| Вопрос | Ответ |
|---|---|
| Почему SMTP — протокол? | Это отдельный прикладной протокол и отдельное исходящее соединение, не HTTP. |
| Почему не отправляете письмо в HTTP-запросе? | SMTP может тормозить/падать; очередь RQ отделяет его от пользовательского запроса. |
| Что если SMTP упал? | Ошибка логируется/возвращается, HTTP-запрос не ломается; есть fallback и повтор. |
| Где шаблоны писем? | В `notification_service.py`: текст + HTML-альтернатива. |
| Как тестируется? | Отправка замокана в тестах, чтобы не зависеть от сети; проверяется конфигурация и ошибки. |
| Почему `SMTP_SSL`, а не STARTTLS? | Выбран SSL с портом 465; для 587 можно добавить STARTTLS. |
| Пароль в открытом виде? | В `.env`, не в git; в коде только чтение настроек. |
| Можно ли показать live? | Да, если настроен ящик. Если нет — покажи код и эндпоинт, не имитируй. |

---

## 6. Риск: преподаватель не зачтёт SMTP

Это реальный риск. План:

1. **Спросить заранее:** «Считается ли SMTP вторым протоколом, если основной HTTP/REST,
   а SMTP используется для уведомлений?»
2. Если нет — честно сказать на защите: «Второй протокол — SMTP; если он не зачитывается,
   я понимаю, что нужен WebSocket/SSE, и вот план».
3. План B: SSE для уведомлений в UI:
   - `GET /api/v1/notifications/stream` → `text/event-stream`;
   - события при комментариях/смене статуса;
   - фронтенд `EventSource`;
   - тест: подключение, получение события, отключение.
   Это 1–2 дня работы. Не начинай за день до защиты.

---

## 7. Чек-лист

- [ ] Знаешь, где настройки SMTP.
- [ ] Знаешь, где `smtplib.SMTP_SSL`.
- [ ] Знаешь, что обычные письма идут через RQ.
- [ ] Можешь показать `POST /auth/test-mention-email`.
- [ ] Есть настроенный ящик или скриншот письма.
- [ ] Знаешь план B (SSE/WebSocket), если SMTP не зачтут.
- [ ] Согласовал вопрос с преподавателем заранее.
