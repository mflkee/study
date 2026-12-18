-- SQL-практикум «Мини-СИКН».
-- Запуск: psql -d sikn_course -f queries.sql
-- Каждый запрос можно выполнять отдельно.

-- ============================================================
-- 1. Суточные итоги по линиям
-- ============================================================
-- Упрощённо: масса нетто по воде; соли/мехпримеси — в quality.
SELECT
    l.line_name,
    l.role,
    round(sum(m.mass_flow_tph) / 60.0, 3) AS mass_gross_t,
    round(sum(m.mass_flow_tph * (1 - m.water_pct / 100.0)) / 60.0, 3) AS mass_net_t,
    round(sum(m.volume_flow_m3h) / 60.0, 3) AS volume_m3,
    count(*) AS minutes,
    count(*) FILTER (WHERE NOT m.valid) AS invalid_minutes
FROM sikn.measurements m
JOIN sikn.lines l USING (line_id)
WHERE m.ts >= '2026-12-01 00:00:00+03'
  AND m.ts <  '2026-12-02 00:00:00+03'
GROUP BY l.line_id, l.line_name, l.role
ORDER BY l.line_id;

-- ============================================================
-- 2. Сменный отчёт (12 часов)
-- ============================================================
SELECT
    s.shift_name,
    l.line_name,
    round(sum(m.mass_flow_tph) / 60.0, 3) AS mass_gross_t,
    round(sum(m.volume_flow_m3h) / 60.0, 3) AS volume_m3,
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

-- ============================================================
-- 3. Расбаланс рабочих линий по минутам
-- ============================================================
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
    ts,
    l1,
    l2,
    round(abs(l1 - l2) / nullif((l1 + l2) / 2.0, 0) * 100.0, 2) AS imbalance_pct
FROM piv
WHERE l1 IS NOT NULL AND l2 IS NOT NULL
ORDER BY imbalance_pct DESC
LIMIT 10;

-- ============================================================
-- 4. Среднечасовой расбаланс
-- ============================================================
WITH piv AS (
    SELECT
        date_trunc('hour', ts) AS hour,
        max(mass_flow_tph) FILTER (WHERE line_id = 1) AS l1,
        max(mass_flow_tph) FILTER (WHERE line_id = 2) AS l2
    FROM sikn.measurements
    WHERE ts >= '2026-12-01 00:00:00+03'
      AND ts <  '2026-12-02 00:00:00+03'
    GROUP BY 1
)
SELECT
    hour,
    round(avg(l1), 2) AS avg_l1,
    round(avg(l2), 2) AS avg_l2,
    round(avg(abs(l1 - l2) / nullif((l1 + l2) / 2.0, 0) * 100.0), 2) AS avg_imbalance_pct
FROM piv
GROUP BY hour
ORDER BY hour;

-- ============================================================
-- 5. Качество за смену (средние по линии)
-- ============================================================
SELECT
    q.line_id,
    round(avg(q.density15_kgm3), 2) AS avg_density15,
    round(avg(q.density20_kgm3), 2) AS avg_density20,
    round(avg(q.water_mass_pct), 3) AS avg_water_pct,
    round(avg(q.salt_mgdm3), 2) AS avg_salt_mgdm3,
    round(avg(q.solids_pct), 4) AS avg_solids_pct,
    round(avg(q.sulfur_pct), 3) AS avg_sulfur_pct
FROM sikn.quality q
WHERE q.ts >= '2026-12-01 00:00:00+03'
  AND q.ts <  '2026-12-02 00:00:00+03'
GROUP BY q.line_id
ORDER BY q.line_id;

-- ============================================================
-- 6. Журнал регистрации показаний СИ
-- ============================================================
SELECT
    j.ts AS interval_start,
    l.line_name,
    j.volume_interval_m3,
    j.mass_interval_t,
    j.avg_temp_c,
    j.avg_pressure_mpa,
    j.avg_density_kgm3
FROM sikn.journal_si j
JOIN sikn.lines l USING (line_id)
ORDER BY j.ts, j.line_id;

-- ============================================================
-- 7. Пропущенные минуты (ожидаемые vs фактические)
-- ============================================================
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

-- ============================================================
-- 8. Замороженные значения (одинаковые подряд)
-- ============================================================
WITH x AS (
    SELECT
        ts,
        line_id,
        mass_flow_tph,
        lag(mass_flow_tph) OVER (PARTITION BY line_id ORDER BY ts) AS prev
    FROM sikn.measurements
    WHERE line_id = 1
      AND ts >= '2026-12-01 00:00:00+03'
      AND ts <  '2026-12-02 00:00:00+03'
)
SELECT ts, line_id, mass_flow_tph, prev
FROM x
WHERE mass_flow_tph = prev
ORDER BY ts;

-- ============================================================
-- 9. Сводка тревог по коду и важности
-- ============================================================
SELECT
    code,
    severity,
    count(*) AS total,
    count(*) FILTER (WHERE ack_ts IS NULL) AS not_acked,
    min(ts) AS first_ts,
    max(ts) AS last_ts
FROM sikn.alarms
GROUP BY code, severity
ORDER BY severity DESC, total DESC;

-- ============================================================
-- 10. Топ-5 тревог
-- ============================================================
SELECT
    a.ts,
    l.line_name,
    a.code,
    a.severity,
    a.message,
    a.ack_ts,
    a.ack_user
FROM sikn.alarms a
LEFT JOIN sikn.lines l USING (line_id)
ORDER BY a.severity DESC, a.ts
LIMIT 5;

-- ============================================================
-- 11. Простои (острова «нет данных/ноль»)
-- Линия 3 — резерв, поэтому её «простой» ожидаем.
-- ============================================================
WITH flags AS (
    SELECT
        ts,
        line_id,
        CASE WHEN valid AND mass_flow_tph > 0 THEN 0 ELSE 1 END AS down,
        lag(CASE WHEN valid AND mass_flow_tph > 0 THEN 0 ELSE 1 END)
            OVER (PARTITION BY line_id ORDER BY ts) AS prev_down
    FROM sikn.measurements
    WHERE ts >= '2026-12-01 00:00:00+03'
      AND ts <  '2026-12-02 00:00:00+03'
),
islands AS (
    SELECT
        ts,
        line_id,
        down,
        sum(CASE WHEN down = 1 AND (prev_down IS NULL OR prev_down = 0)
                 THEN 1 ELSE 0 END)
            OVER (PARTITION BY line_id ORDER BY ts) AS grp
    FROM flags
)
SELECT
    line_id,
    min(ts) AS down_from,
    max(ts) AS down_to,
    count(*) AS minutes
FROM islands
WHERE down = 1
GROUP BY line_id, grp
ORDER BY down_from;

-- ============================================================
-- 12. Оборудование с поверкой в ближайшие 90 дней
-- ============================================================
SELECT
    tag,
    equipment_type,
    model,
    next_verification,
    (next_verification - current_date) AS days_left
FROM sikn.equipment
WHERE status = 'active'
  AND next_verification <= current_date + interval '90 days'
ORDER BY next_verification;

-- ============================================================
-- 13. КМХ: просроченные / не годен
-- ============================================================
SELECT
    e.tag,
    e.equipment_type,
    e.next_verification,
    k.ts AS last_kmh,
    k.result,
    k.protocol_no
FROM sikn.equipment e
LEFT JOIN LATERAL (
    SELECT *
    FROM sikn.kmh
    WHERE equipment_tag = e.tag
    ORDER BY ts DESC
    LIMIT 1
) k ON true
WHERE e.status = 'active'
  AND (k.ts IS NULL OR k.ts < current_date - interval '12 months' OR k.result = 'не годен')
ORDER BY e.tag;

-- ============================================================
-- 14. Данные для паспорта качества (за смену)
-- ============================================================
WITH period AS (
    SELECT '2026-12-01 00:00:00+03'::timestamptz AS start_ts,
           '2026-12-01 12:00:00+03'::timestamptz AS end_ts
),
meas AS (
    SELECT
        m.line_id,
        round(avg(m.temp_c), 2) AS temp_c,
        round(avg(m.pressure_mpa), 3) AS pressure_mpa,
        round(avg(m.density_kgm3), 2) AS density_kgm3,
        round(avg(m.water_pct), 3) AS water_pct
    FROM sikn.measurements m, period p
    WHERE m.ts >= p.start_ts AND m.ts < p.end_ts
    GROUP BY m.line_id
)
SELECT
    meas.line_id,
    meas.temp_c,
    meas.pressure_mpa,
    meas.density_kgm3,
    q.density20_kgm3,
    q.density15_kgm3,
    q.water_mass_pct,
    q.salt_mgdm3,
    q.solids_pct,
    q.sulfur_pct,
    q.h2s_ppm,
    q.mercaptans_ppm
FROM meas
LEFT JOIN sikn.quality q
       ON q.line_id = meas.line_id
      AND q.ts = (SELECT end_ts FROM period)
ORDER BY meas.line_id;

-- ============================================================
-- 15. JSON-пакет сменного отчёта
-- ============================================================
WITH period AS (
    SELECT '2026-12-01 00:00:00+03'::timestamptz AS start_ts,
           '2026-12-01 12:00:00+03'::timestamptz AS end_ts
),
agg AS (
    SELECT
        l.line_id,
        l.line_name,
        round(sum(m.mass_flow_tph) / 60.0, 3) AS mass_gross_t,
        round(sum(m.mass_flow_tph * (1 - m.water_pct / 100.0)) / 60.0, 3) AS mass_net_t,
        round(sum(m.volume_flow_m3h) / 60.0, 3) AS volume_m3,
        round(avg(m.temp_c), 2) AS avg_temp_c,
        round(avg(m.pressure_mpa), 3) AS avg_pressure_mpa,
        round(avg(m.density_kgm3), 2) AS avg_density_kgm3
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
    'lines', jsonb_agg(
        jsonb_build_object(
            'line_id', line_id,
            'line_name', line_name,
            'mass_gross_t', mass_gross_t,
            'mass_net_t', mass_net_t,
            'volume_m3', volume_m3,
            'avg_temp_c', avg_temp_c,
            'avg_pressure_mpa', avg_pressure_mpa,
            'avg_density_kgm3', avg_density_kgm3
        ) ORDER BY line_id
    )
) AS report_payload
FROM agg;

-- ============================================================
-- 16. Скользящее среднее расхода (60 минут)
-- ============================================================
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

-- ============================================================
-- 17. Накопительный итог (running total)
-- ============================================================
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

-- ============================================================
-- 18. Качество данных: распределение кодов
-- ============================================================
SELECT
    quality_code,
    count(*) AS rows,
    round(100.0 * count(*) / sum(count(*)) OVER (), 2) AS pct
FROM sikn.measurements
GROUP BY quality_code
ORDER BY quality_code;

-- ============================================================
-- 19. Проверка индексов (EXPLAIN)
-- ============================================================
EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM sikn.measurements
WHERE line_id = 1
  AND ts >= '2026-12-01 10:00:00+03'
  AND ts <  '2026-12-01 11:00:00+03'
ORDER BY ts;

-- ============================================================
-- 20. View для отчётов
-- ============================================================
CREATE OR REPLACE VIEW sikn.v_shift_totals AS
SELECT
    date_trunc('day', m.ts) AS day,
    CASE WHEN extract(hour FROM m.ts) < 12 THEN 1 ELSE 2 END AS shift_no,
    l.line_id,
    l.line_name,
    round(sum(m.mass_flow_tph) / 60.0, 3) AS mass_gross_t,
    round(sum(m.mass_flow_tph * (1 - m.water_pct / 100.0)) / 60.0, 3) AS mass_net_t,
    round(sum(m.volume_flow_m3h) / 60.0, 3) AS volume_m3,
    round(avg(m.temp_c), 2) AS avg_temp_c,
    round(avg(m.pressure_mpa), 3) AS avg_pressure_mpa,
    round(avg(m.density_kgm3), 2) AS avg_density_kgm3
FROM sikn.measurements m
JOIN sikn.lines l USING (line_id)
GROUP BY 1, 2, l.line_id, l.line_name;

SELECT * FROM sikn.v_shift_totals ORDER BY day, shift_no, line_id;
