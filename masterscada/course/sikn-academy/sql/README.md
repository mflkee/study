# SQL-практикум «Мини-СИКН»

## Файлы

| Файл | Что делает |
|---|---|
| `schema.sql` | создаёт схему `sikn` и 14 таблиц |
| `seed.sql` | 3 линии, 24 часа минутных данных (4 320 строк), тревоги, качество, оборудование |
| `queries.sql` | 20 запросов: итоги, расбаланс, простои, паспорт, JSON, индексы |

## Запуск

```bash
# из корня репозитория
docker exec masterscada-pg psql -U course -d course -c "CREATE DATABASE sikn_course"
docker exec -i masterscada-pg psql -U course -d sikn_course < course/sikn-academy/sql/schema.sql
docker exec -i masterscada-pg psql -U course -d sikn_course < course/sikn-academy/sql/seed.sql
docker exec -i masterscada-pg psql -U course -d sikn_course < course/sikn-academy/sql/queries.sql
```

Если PostgreSQL установлен локально:

```bash
createdb sikn_course
psql -d sikn_course -f schema.sql
psql -d sikn_course -f seed.sql
psql -d sikn_course -f queries.sql
```

## Проверка

```sql
SELECT count(*) FROM sikn.measurements;  -- 4320
SELECT count(*) FROM sikn.lines;         -- 3
SELECT count(*) FROM sikn.alarms;        -- 5
```

## Данные

- 3 линии: ИЛ1/ИЛ2 рабочие, ИЛ3 резервная.
- Период: `2026-12-01` (московское время).
- Сценарии:
  - 10:00–10:04 — обрыв сигнала на ИЛ1 (расход 0, `quality_code=1`);
  - 12:00–12:09 — заморозка расхода на ИЛ1 (`quality_code=3`);
  - 18:00–18:29 — «утечка» на ИЛ2 (−15 %).
- Оборудование: 5 позиций; у PT-211 поверка в ближайшие 90 дней; у ME-531
  КМХ «не годен».

## Ограничения

- Схема учебная, не для боевого применения.
- Нет TimescaleDB/партиционирования; для больших объёмов добавьте
  партиционирование по месяцам.
- `jsonb`-payload — упрощённый; в реальном отчёте больше полей.
