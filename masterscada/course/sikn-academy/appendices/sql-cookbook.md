# SQL-кухня СИКН

> Быстрые рецепты для PostgreSQL. Полные запросы — в
> [`../sql/queries.sql`](../sql/queries.sql). Схема — в
> [`../sql/schema.sql`](../sql/schema.sql).

---

## 1. Сколько сдали за сутки

```sql
SELECT line_id,
       round(sum(mass_flow_tph) / 60.0, 3) AS mass_t,
       round(sum(volume_flow_m3h) / 60.0, 3) AS volume_m3
FROM sikn.measurements
WHERE ts >= '2026-12-01 00:00+03'
  AND ts <  '2026-12-02 00:00+03'
GROUP BY line_id;
```

## 2. Суточный итог по сменам

```sql
SELECT date_trunc('day', ts) AS day,
       CASE WHEN extract(hour FROM ts) < 12 THEN 1 ELSE 2 END AS shift_no,
       line_id,
       round(sum(mass_flow_tph) / 60.0, 3) AS mass_t
FROM sikn.measurements
GROUP BY 1, 2, 3
ORDER BY 1, 2, 3;
```

## 3. Расбаланс по минутам

```sql
WITH piv AS (
    SELECT ts,
           max(mass_flow_tph) FILTER (WHERE line_id = 1) AS l1,
           max(mass_flow_tph) FILTER (WHERE line_id = 2) AS l2
    FROM sikn.measurements
    GROUP BY ts
)
SELECT ts, l1, l2,
       round(abs(l1 - l2) / nullif((l1 + l2) / 2.0, 0) * 100, 2) AS pct
FROM piv
ORDER BY pct DESC
LIMIT 10;
```

## 4. Средний расбаланс за час

```sql
WITH piv AS (
    SELECT date_trunc('hour', ts) AS hour,
           max(mass_flow_tph) FILTER (WHERE line_id = 1) AS l1,
           max(mass_flow_tph) FILTER (WHERE line_id = 2) AS l2
    FROM sikn.measurements
    GROUP BY 1
)
SELECT hour,
       round(avg(abs(l1 - l2) / nullif((l1 + l2) / 2.0, 0) * 100), 2) AS pct
FROM piv
GROUP BY hour
ORDER BY hour;
```

## 5. Пропущенные минуты

```sql
WITH expected AS (
    SELECT generate_series(
        '2026-12-01 00:00+03'::timestamptz,
        '2026-12-01 23:59+03'::timestamptz,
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

## 6. Замороженные значения

```sql
WITH x AS (
    SELECT ts, line_id, mass_flow_tph,
           lag(mass_flow_tph) OVER (PARTITION BY line_id ORDER BY ts) AS prev
    FROM sikn.measurements
)
SELECT ts, line_id, mass_flow_tph
FROM x
WHERE mass_flow_tph = prev
ORDER BY ts;
```

## 7. Простои (острова)

```sql
WITH flags AS (
    SELECT ts, line_id,
           CASE WHEN valid AND mass_flow_tph > 0 THEN 0 ELSE 1 END AS down,
           lag(CASE WHEN valid AND mass_flow_tph > 0 THEN 0 ELSE 1 END)
               OVER (PARTITION BY line_id ORDER BY ts) AS prev_down
    FROM sikn.measurements
),
islands AS (
    SELECT *,
           sum(CASE WHEN down = 1 AND (prev_down IS NULL OR prev_down = 0)
                    THEN 1 ELSE 0 END)
               OVER (PARTITION BY line_id ORDER BY ts) AS grp
    FROM flags
)
SELECT line_id, min(ts) AS from_ts, max(ts) AS to_ts, count(*) AS minutes
FROM islands
WHERE down = 1
GROUP BY line_id, grp
ORDER BY from_ts;
```

## 8. Сводка тревог

```sql
SELECT code, severity,
       count(*) AS total,
       count(*) FILTER (WHERE ack_ts IS NULL) AS not_acked
FROM sikn.alarms
GROUP BY code, severity
ORDER BY severity DESC, total DESC;
```

## 9. Тревоги за интервал

```sql
SELECT ts, line_id, code, severity, message, ack_ts, ack_user
FROM sikn.alarms
WHERE ts >= '2026-12-01 09:00+03'
  AND ts <  '2026-12-01 12:00+03'
ORDER BY ts;
```

## 10. Поверки в ближайшие 90 дней

```sql
SELECT tag, equipment_type, next_verification,
       next_verification - current_date AS days_left
FROM sikn.equipment
WHERE status = 'active'
  AND next_verification <= current_date + interval '90 days'
ORDER BY next_verification;
```

## 11. Последний КМХ по прибору

```sql
SELECT DISTINCT ON (equipment_tag)
       equipment_tag, ts, result, protocol_no
FROM sikn.kmh
ORDER BY equipment_tag, ts DESC;
```

## 12. КМХ не годен / просрочен

```sql
SELECT e.tag, e.equipment_type, k.ts, k.result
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

## 13. Журнал СИ за 12 часов

```sql
SELECT
    CASE WHEN extract(hour FROM ts) < 12
         THEN date_trunc('day', ts)
         ELSE date_trunc('day', ts) + interval '12 hours'
    END AS interval_start,
    line_id,
    round(sum(volume_flow_m3h) / 60.0, 3) AS volume_m3,
    round(sum(mass_flow_tph) / 60.0, 3) AS mass_t,
    round(avg(temp_c), 2) AS avg_temp,
    round(avg(pressure_mpa), 3) AS avg_pressure,
    round(avg(density_kgm3), 2) AS avg_density
FROM sikn.measurements
GROUP BY 1, line_id
ORDER BY 1, line_id;
```

## 14. Паспорт: средние за смену

```sql
SELECT line_id,
       round(avg(temp_c), 2) AS temp_c,
       round(avg(pressure_mpa), 3) AS pressure_mpa,
       round(avg(density_kgm3), 2) AS density_kgm3,
       round(avg(water_pct), 3) AS water_pct
FROM sikn.measurements
WHERE ts >= '2026-12-01 00:00+03'
  AND ts <  '2026-12-01 12:00+03'
GROUP BY line_id;
```

## 15. JSON-пакет отчёта

```sql
SELECT jsonb_build_object(
    'report_type', 'shift',
    'period_start', '2026-12-01 00:00+03',
    'period_end', '2026-12-01 12:00+03',
    'lines', (
        SELECT jsonb_agg(jsonb_build_object(
            'line_id', line_id,
            'mass_t', mass_t
        ) ORDER BY line_id)
        FROM (
            SELECT line_id,
                   round(sum(mass_flow_tph) / 60.0, 3) AS mass_t
            FROM sikn.measurements
            WHERE ts >= '2026-12-01 00:00+03'
              AND ts <  '2026-12-01 12:00+03'
            GROUP BY line_id
        ) s
    )
);
```

## 16. Скользящее среднее

```sql
SELECT ts, mass_flow_tph,
       round(avg(mass_flow_tph) OVER (
           PARTITION BY line_id ORDER BY ts
           ROWS BETWEEN 59 PRECEDING AND CURRENT ROW
       ), 3) AS avg_60m
FROM sikn.measurements
WHERE line_id = 1
ORDER BY ts;
```

## 17. Накопительный итог

```sql
SELECT ts,
       round(sum(mass_flow_tph) OVER (
           PARTITION BY line_id ORDER BY ts
       ) / 60.0, 3) AS running_mass_t
FROM sikn.measurements
WHERE line_id = 1
ORDER BY ts;
```

## 18. Итоги с `ROLLUP`

```sql
SELECT COALESCE(line_id::text, 'ИТОГО') AS line,
       round(sum(mass_flow_tph) / 60.0, 3) AS mass_t
FROM sikn.measurements
WHERE ts >= '2026-12-01 00:00+03'
  AND ts <  '2026-12-02 00:00+03'
GROUP BY ROLLUP (line_id)
ORDER BY line_id NULLS LAST;
```

## 19. Первая/последняя запись за день

```sql
SELECT line_id,
       min(ts) AS first_ts,
       max(ts) AS last_ts,
       count(*) AS rows
FROM sikn.measurements
WHERE ts >= '2026-12-01 00:00+03'
  AND ts <  '2026-12-02 00:00+03'
GROUP BY line_id;
```

## 20. Проверка индекса

```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM sikn.measurements
WHERE line_id = 1
  AND ts >= '2026-12-01 10:00+03'
  AND ts <  '2026-12-01 11:00+03';
```

---

> **Правило.** Сначала получите правильный результат, потом оптимизируйте.
> `EXPLAIN` на учебных 4 320 строках почти бесполезен; проверяйте на
> миллионе.
