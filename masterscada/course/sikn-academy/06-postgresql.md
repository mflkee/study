# Глава 6. PostgreSQL для СИКН

> **Что вы освоите:** проектировать схему данных СИКН и писать SQL-запросы,
> которые отвечают на рабочие вопросы: сколько сдали, где расбаланс, когда
> был простой, что заморозилось, у кого просрочена поверка.

---

## 6.1. Зачем СИКН нужна база

SCADA показывает «сейчас». Отчётность живёт во времени: смена, сутки,
месяц, год. Для этого нужны:

- архив измерений;
- накопительные итоги;
- журнал тревог;
- журнал показаний СИ;
- отчёты, паспорта, акты;
- справочник оборудования и поверок.

PostgreSQL — удобный выбор: открытый, надёжный, поддерживает `jsonb`,
оконные функции и хорошую аналитику. В курсе используется Docker-стенд
PostgreSQL 16.

> **Почему это важно.** Если данные лежат только в архиве SCADA, вы не
> сможете быстро ответить на вопрос «покажи все смены, где расбаланс был
> больше 5 %». SQL превращает архив в инструмент.

---

## 6.2. Схема `sikn`

Учебная схема — в [`sql/schema.sql`](sql/schema.sql). Основные таблицы:

| Таблица | Назначение | Ключ |
|---|---|---|
| `lines` | справочник линий | `line_id` |
| `measurements` | минутные измерения | `(ts, line_id)` |
| `totals` | накопительные итоги | `(ts, line_id)` |
| `quality` | качество за смену | `(ts, line_id)` |
| `shifts` | смены | `shift_id` |
| `alarms` | тревоги | `alarm_id` |
| `reports` | отчёты (JSON) | `report_id` |
| `passports` | паспорта качества | `passport_id` |
| `acts` | акты приёма-сдачи | `act_id` |
| `journal_si` | журнал показаний СИ | `journal_id` |
| `equipment` | оборудование и поверки | `equipment_id` |
| `kmh` | протоколы КМХ | `kmh_id` |
| `tech_card` | уставки | `tech_card_id` |
| `documents` | документы | `document_id` |

Связи:

```text
lines 1───N measurements
lines 1───N totals
lines 1───N quality
lines 1───N journal_si
equipment 1───N kmh
reports 1───N passports
reports 1───N acts
```

> **Совет.** Начинайте с `measurements` и `lines`. Остальные таблицы
> добавляйте по мере появления отчётов. Не пытайтесь сразу сделать
> «идеальную» схему на 50 таблиц.

---

## 6.3. Базовые запросы

### Сколько сдали за сутки

```sql
SELECT
    l.line_name,
    round(sum(m.mass_flow_tph) / 60.0, 3) AS mass_gross_t,
    round(sum(m.volume_flow_m3h) / 60.0, 3) AS volume_m3
FROM sikn.measurements m
JOIN sikn.lines l USING (line_id)
WHERE m.ts >= '2026-12-01 00:00:00+03'
  AND m.ts <  '2026-12-02 00:00:00+03'
GROUP BY l.line_id, l.line_name
ORDER BY l.line_id;
```

Почему `/60.0`: измерения минутные, расход в т/ч. `sum(расход)/60` даёт
тонны за минуты.

> **Упрощение.** В учебном запросе масса нетто считается только по воде.
> В боевом отчёте добавьте соли и мехпримеси по формуле МИ 3532-2015
> (см. главу 2 и таблицу `quality`).

### Сменный отчёт

```sql
SELECT
    s.shift_name,
    l.line_name,
    round(sum(m.mass_flow_tph) / 60.0, 3) AS mass_gross_t,
    round(avg(m.temp_c), 2) AS avg_temp_c,
    round(avg(m.pressure_mpa), 3) AS avg_pressure_mpa,
    round(avg(m.density_kgm3), 2) AS avg_density_kgm3
FROM sikn.shifts s
CROSS JOIN sikn.lines l
JOIN sikn.measurements m
  ON m.line_id = l.line_id
 AND m.ts >= s.start_ts
 AND m.ts <  s.end_ts
GROUP BY s.shift_id, s.shift_name, l.line_id, l.line_name
ORDER BY s.start_ts, l.line_id;
```

> **Типичная ошибка.** Забыть `m.ts < s.end_ts` и получить 13 часов вместо
> 12. Границы интервала должны быть полуоткрытыми: `[start, end)`.

---

## 6.4. CTE и оконные функции

### Расбаланс линий

```sql
WITH piv AS (
    SELECT
        ts,
        max(mass_flow_tph) FILTER (WHERE line_id = 1) AS l1,
        max(mass_flow_tph) FILTER (WHERE line_id = 2) AS l2
    FROM sikn.measurements
    WHERE ts >= '2026-12-01 00:00:00+03'
      AND ts <  '2026-12-02 00:00:00+03'
    GROUP BY ts
)
SELECT
    ts, l1, l2,
    round(abs(l1 - l2) / nullif((l1 + l2) / 2.0, 0) * 100.0, 2) AS imbalance_pct
FROM piv
ORDER BY imbalance_pct DESC
LIMIT 10;
```

`FILTER (WHERE ...)` — удобный способ развернуть строки в колонки.
`nullif(...,0)` защищает от деления на ноль.

### Скользящее среднее

```sql
SELECT
    ts,
    mass_flow_tph,
    round(avg(mass_flow_tph) OVER (
        PARTITION BY line_id
        ORDER BY ts
        ROWS BETWEEN 59 PRECEDING AND CURRENT ROW
    ), 3) AS moving_avg_60m
FROM sikn.measurements
WHERE line_id = 1
  AND ts >= '2026-12-01 00:00:00+03'
  AND ts <  '2026-12-01 02:00:00+03'
ORDER BY ts;
```

### Накопительный итог

```sql
SELECT
    ts,
    round(sum(mass_flow_tph) OVER (
        PARTITION BY line_id ORDER BY ts
    ) / 60.0, 3) AS running_mass_t
FROM sikn.measurements
WHERE line_id = 1
  AND ts >= '2026-12-01 00:00:00+03'
  AND ts <  '2026-12-01 01:00:00+03'
ORDER BY ts;
```

---

## 6.5. Качество данных

### Пропущенные минуты

```sql
WITH expected AS (
    SELECT generate_series(
        '2026-12-01 00:00:00+03'::timestamptz,
        '2026-12-01 23:59:00+03'::timestamptz,
        interval '1 minute'
    ) AS ts
)
SELECT e.ts
FROM expected e
LEFT JOIN sikn.measurements m
       ON m.ts = e.ts AND m.line_id = 1
WHERE m.ts IS NULL
ORDER BY e.ts;
```

### Замороженные значения

```sql
WITH x AS (
    SELECT ts, line_id, mass_flow_tph,
           lag(mass_flow_tph) OVER (PARTITION BY line_id ORDER BY ts) AS prev
    FROM sikn.measurements
    WHERE line_id = 1
)
SELECT ts, mass_flow_tph
FROM x
WHERE mass_flow_tph = prev
ORDER BY ts;
```

В учебных данных специально «заморожен» расход линии 1 с 12:00 до 12:10 —
запрос должен вернуть 9 строк.

### Простои

См. запрос 11 в [`sql/queries.sql`](sql/queries.sql): «острова» из
последовательных строк, где `valid=false` или расход 0.

> **Почему это важно.** Простой и «нулевой расход» — разные вещи. Если
> линия остановлена по плану, это не отказ. Если расход 0, а давление есть —
> это может быть потеря сигнала.

---

## 6.6. Тревоги и оборудование

### Сводка тревог

```sql
SELECT
    code,
    severity,
    count(*) AS total,
    count(*) FILTER (WHERE ack_ts IS NULL) AS not_acked
FROM sikn.alarms
GROUP BY code, severity
ORDER BY severity DESC, total DESC;
```

### Поверки в ближайшие 90 дней

```sql
SELECT tag, equipment_type, next_verification,
       next_verification - current_date AS days_left
FROM sikn.equipment
WHERE status = 'active'
  AND next_verification <= current_date + interval '90 days'
ORDER BY next_verification;
```

### КМХ: просрочен или не годен

```sql
SELECT e.tag, e.equipment_type, k.ts AS last_kmh, k.result
FROM sikn.equipment e
LEFT JOIN LATERAL (
    SELECT * FROM sikn.kmh
    WHERE equipment_tag = e.tag
    ORDER BY ts DESC LIMIT 1
) k ON true
WHERE e.status = 'active'
  AND (k.ts IS NULL OR k.ts < current_date - interval '12 months'
       OR k.result = 'не годен');
```

---

## 6.7. Отчёты и паспорт

### JSON-пакет смены

```sql
WITH period AS (
    SELECT '2026-12-01 00:00:00+03'::timestamptz AS start_ts,
           '2026-12-01 12:00:00+03'::timestamptz AS end_ts
),
agg AS (
    SELECT l.line_id, l.line_name,
           round(sum(m.mass_flow_tph) / 60.0, 3) AS mass_gross_t,
           round(sum(m.volume_flow_m3h) / 60.0, 3) AS volume_m3
    FROM sikn.lines l
    JOIN sikn.measurements m ON m.line_id = l.line_id
    CROSS JOIN period p
    WHERE m.ts >= p.start_ts AND m.ts < p.end_ts
    GROUP BY l.line_id, l.line_name
)
SELECT jsonb_build_object(
    'report_type', 'shift',
    'period_start', (SELECT start_ts FROM period),
    'period_end', (SELECT end_ts FROM period),
    'lines', jsonb_agg(jsonb_build_object(
        'line_id', line_id,
        'line_name', line_name,
        'mass_gross_t', mass_gross_t,
        'volume_m3', volume_m3
    ) ORDER BY line_id)
) AS payload
FROM agg;
```

`jsonb` удобно хранить как «снимок» отчёта: даже если схема изменится,
старый отчёт останется читаемым.

### Паспорт качества

Запрос 14 в [`sql/queries.sql`](sql/queries.sql) собирает:
- средние `temp`, `pressure`, `density` за смену;
- `density15`, `density20`, воду, соли, мехпримеси, серу, H₂S, меркаптаны
  из `quality`.

> **Типичная ошибка.** Брать качество за «последнюю минуту» вместо
> сменного протокола испытаний. В паспорте качество относится к смене
> (объединённая проба), а не к мгновенному значению на 11:59. В учебной
> схеме одна запись `quality` на смену.

---

## 6.8. Индексы и производительность

Базовые индексы:

```sql
CREATE INDEX ON sikn.measurements (line_id, ts DESC);
CREATE INDEX ON sikn.measurements (ts DESC);
CREATE INDEX ON sikn.alarms (ts DESC);
CREATE INDEX ON sikn.alarms (code);
```

Проверка:

```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM sikn.measurements
WHERE line_id = 1
  AND ts >= '2026-12-01 10:00:00+03'
  AND ts <  '2026-12-01 11:00:00+03'
ORDER BY ts;
```

Что смотреть:

- `Index Scan` вместо `Seq Scan` на большой таблице;
- `rows` близко к реальному числу;
- `Buffers: shared hit` — данные в кэше;
- `Execution Time` — приемлемое.

> **Совет.** Не оптимизируйте запросы на 4 320 строках. Сначала проверьте
> на миллионе. Тогда индексы и `EXPLAIN` станут осмысленными.

---

## 6.9. Лаборатория: 10 вопросов к базе

1. Сколько массы брутто сдано по каждой линии за сутки?
2. Какой был расбаланс в 18:00–18:30 и какая линия «просела»?
3. Сколько минут линия 1 была недостоверна?
4. В какие интервалы расход линии 1 был заморожен?
5. Какие тревоги не квитированы?
6. У какого оборудования поверка в ближайшие 90 дней?
7. У какого оборудования КМХ не годен или просрочен?
8. Соберите JSON-пакет сменного отчёта.
9. Найдите пропущенные минуты (удалите 3 строки и проверьте).
10. Постройте view `v_shift_totals` и выведите её.

**Критерий:** каждый запрос возвращает осмысленный результат, а не ошибку.

---

## 6.10. Резюме

- PostgreSQL превращает архив в инструмент анализа.
- `measurements` — основа; `reports/passports/acts` — снимки.
- CTE, `FILTER`, оконные функции решают 80 % задач СИКН.
- Качество данных (пропуски, заморозка, коды) важнее «красивых» итогов.
- Индексы и `EXPLAIN` — на больших данных, не на учебных 4 320 строках.

## Проверь себя

1. Почему `sum(расход)/60` даёт тонны?
2. Чем `FILTER` удобнее `CASE`?
3. Как найти расбаланс за час?
4. Как отличить простой от потери сигнала?
5. Зачем хранить отчёт в `jsonb`?

## Файлы

- [`sql/schema.sql`](sql/schema.sql)
- [`sql/seed.sql`](sql/seed.sql)
- [`sql/queries.sql`](sql/queries.sql)
- [`appendices/sql-cookbook.md`](appendices/sql-cookbook.md)
