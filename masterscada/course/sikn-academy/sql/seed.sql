-- Учебные данные «Мини-СИКН»: 3 линии, 24 часа минутных измерений.
-- Запуск: psql -d sikn_course -f seed.sql

TRUNCATE sikn.documents, sikn.kmh, sikn.equipment, sikn.journal_si,
         sikn.acts, sikn.passports, sikn.reports, sikn.alarms,
         sikn.shifts, sikn.quality, sikn.totals, sikn.measurements,
         sikn.tech_card, sikn.lines RESTART IDENTITY CASCADE;

INSERT INTO sikn.lines
    (line_id, line_name, role, flowmeter_model, flowmeter_serial,
     range_min_tph, range_max_tph, accuracy_pct)
VALUES
    (1, 'ИЛ №1', 'working', 'Micro Motion CMF400M + 5700C', '21164798-19011908', 0, 400, 0.25),
    (2, 'ИЛ №2', 'working', 'Micro Motion CMF400M + 5700C', '21142909-19011909', 0, 400, 0.25),
    (3, 'ИЛ №3', 'reserve', 'Micro Motion CMF400M + 5700C', '21202377-19011936', 0, 400, 0.25);

-- 24 часа, 1 минута, 3 линии.
INSERT INTO sikn.measurements
    (ts, line_id, mass_flow_tph, volume_flow_m3h, density_kgm3,
     temp_c, pressure_mpa, water_pct, valid, quality_code)
SELECT
    g.ts,
    l.line_id,
    round((
        CASE WHEN l.line_id = 3 THEN 0.0
             ELSE CASE l.line_id
                      WHEN 1 THEN 80.0
                      WHEN 2 THEN 78.0
                      ELSE 0.0
                  END
                  + 5.0 * sin(2 * pi() * extract(epoch FROM g.ts) / 3600.0)
                  + 2.0 * sin(2 * pi() * extract(epoch FROM g.ts) / 600.0)
        END
    )::numeric, 3) AS mass_flow_tph,
    round((
        CASE WHEN l.line_id = 3 THEN 0.0
             ELSE (
                 CASE l.line_id
                     WHEN 1 THEN 80.0
                     WHEN 2 THEN 78.0
                     ELSE 0.0
                 END
                 + 5.0 * sin(2 * pi() * extract(epoch FROM g.ts) / 3600.0)
                 + 2.0 * sin(2 * pi() * extract(epoch FROM g.ts) / 600.0)
             ) * 1000.0 /
             (860.0 + 3.0 * sin(2 * pi() * extract(epoch FROM g.ts) / 7200.0))
        END
    )::numeric, 3) AS volume_flow_m3h,
    round((860.0 + 3.0 * sin(2 * pi() * extract(epoch FROM g.ts) / 7200.0))::numeric, 2) AS density_kgm3,
    round((20.0 + 1.5 * sin(2 * pi() * extract(epoch FROM g.ts) / 10800.0))::numeric, 2) AS temp_c,
    round((0.6 + 0.03 * sin(2 * pi() * extract(epoch FROM g.ts) / 5400.0))::numeric, 3) AS pressure_mpa,
    round((0.5 + 0.1 * sin(2 * pi() * extract(epoch FROM g.ts) / 14400.0))::numeric, 3) AS water_pct,
    NOT (l.line_id = 1 AND g.ts >= '2026-12-01 10:00:00+03'
                         AND g.ts <  '2026-12-01 10:05:00+03') AS valid,
    CASE WHEN l.line_id = 1 AND g.ts >= '2026-12-01 10:00:00+03'
                            AND g.ts <  '2026-12-01 10:05:00+03'
         THEN 1 ELSE 0 END AS quality_code
FROM generate_series(
        '2026-12-01 00:00:00+03'::timestamptz,
        '2026-12-01 23:59:00+03'::timestamptz,
        interval '1 minute'
     ) AS g(ts)
CROSS JOIN sikn.lines l;

-- Сценарии для лабораторий:
-- 0) «Обрыв сигнала» на линии 1 с 10:00 до 10:05: расход 0, данные недостоверны.
UPDATE sikn.measurements
SET mass_flow_tph = 0.0,
    volume_flow_m3h = 0.0,
    valid = false,
    quality_code = 1
WHERE line_id = 1
  AND ts >= '2026-12-01 10:00:00+03'
  AND ts <  '2026-12-01 10:05:00+03';

-- 1) «Заморозка» расхода на линии 1 с 12:00 до 12:10.
UPDATE sikn.measurements
SET mass_flow_tph = 80.0,
    volume_flow_m3h = round(80.0 * 1000.0 / density_kgm3, 3),
    valid = true,
    quality_code = 3
WHERE line_id = 1
  AND ts >= '2026-12-01 12:00:00+03'
  AND ts <  '2026-12-01 12:10:00+03';

-- 2) «Утечка» на линии 2 с 18:00 до 18:30: расход −15 %.
UPDATE sikn.measurements
SET mass_flow_tph = round(mass_flow_tph * 0.85, 3),
    volume_flow_m3h = round(mass_flow_tph * 0.85 * 1000.0 / density_kgm3, 3)
WHERE line_id = 2
  AND ts >= '2026-12-01 18:00:00+03'
  AND ts <  '2026-12-01 18:30:00+03';

-- Накопительные итоги (по минутам).
-- Упрощённо: масса нетто считается по воде; соли/мехпримеси — в quality.
INSERT INTO sikn.totals
    (ts, line_id, volume_total_m3, mass_gross_total_t, mass_net_total_t)
SELECT
    ts,
    line_id,
    round(sum(volume_flow_m3h / 60.0) OVER w, 3),
    round(sum(mass_flow_tph / 60.0) OVER w, 3),
    round(sum(mass_flow_tph * (1.0 - water_pct / 100.0) / 60.0) OVER w, 3)
FROM sikn.measurements
WINDOW w AS (PARTITION BY line_id ORDER BY ts)
ORDER BY line_id, ts;

-- Качество: по одной записи на линию за смену.
INSERT INTO sikn.quality
    (ts, line_id, density15_kgm3, density20_kgm3, water_mass_pct,
     salt_mgdm3, solids_pct, sulfur_pct, h2s_ppm, mercaptans_ppm)
VALUES
    ('2026-12-01 12:00:00+03', 1, 862.1, 860.0, 0.50, 45.0, 0.010, 0.55, 2.0, 4.0),
    ('2026-12-01 12:00:00+03', 2, 861.8, 859.7, 0.52, 47.0, 0.012, 0.54, 2.1, 4.2),
    ('2026-12-01 12:00:00+03', 3, 862.0, 859.9, 0.51, 46.0, 0.011, 0.55, 2.0, 4.1);

-- Смены.
INSERT INTO sikn.shifts (start_ts, end_ts, shift_name)
VALUES
    ('2026-12-01 00:00:00+03', '2026-12-01 12:00:00+03', '1 смена'),
    ('2026-12-01 12:00:00+03', '2026-12-02 00:00:00+03', '2 смена');

-- Тревоги.
INSERT INTO sikn.alarms (ts, line_id, code, severity, message, ack_ts, ack_user)
VALUES
    ('2026-12-01 10:01:00+03', 1, 'FLOW_LOW', 2, 'Расход линии 1 ниже границы', NULL, NULL),
    ('2026-12-01 10:02:00+03', 1, 'SIGNAL_INVALID', 3, 'Обрыв сигнала расхода', NULL, NULL),
    ('2026-12-01 14:00:00+03', 2, 'DENSITY_HIGH', 1, 'Плотность выше 880 кг/м3', '2026-12-01 14:10:00+03', 'oper'),
    ('2026-12-01 18:00:00+03', NULL, 'IMBALANCE', 2, 'Расбаланс линий > 5 %', NULL, NULL),
    ('2026-12-01 22:00:00+03', 2, 'PRESS_LOW', 2, 'Давление ниже 0,4 МПа', '2026-12-01 22:05:00+03', 'oper');

-- Журнал регистрации показаний СИ: каждые 12 часов.
INSERT INTO sikn.journal_si
    (ts, line_id, volume_interval_m3, mass_interval_t,
     avg_temp_c, avg_pressure_mpa, avg_density_kgm3)
SELECT
    CASE WHEN extract(hour FROM ts) < 12
         THEN date_trunc('day', ts)
         ELSE date_trunc('day', ts) + interval '12 hours'
    END AS bucket,
    line_id,
    round(sum(volume_flow_m3h) / 60.0, 3),
    round(sum(mass_flow_tph) / 60.0, 3),
    round(avg(temp_c), 2),
    round(avg(pressure_mpa), 3),
    round(avg(density_kgm3), 2)
FROM sikn.measurements
GROUP BY 1, line_id
ORDER BY 1, line_id;

-- Оборудование.
INSERT INTO sikn.equipment
    (tag, equipment_type, model, serial_no, range_min, range_max,
     accuracy_pct, last_verification, next_verification, status)
VALUES
    ('FT-321', 'расходомер', 'CMF400M + 5700C', '21164798-19011908', 0, 400, 0.25, '2026-09-16', '2027-09-16', 'active'),
    ('DT-531', 'плотномер', 'CDM100P', '87771776', 600, 1100, 0.10, '2026-07-20', '2027-07-20', 'active'),
    ('TT-121', 'температура', 'ТПУ 0304', '50203224764', 0, 50, 0.50, '2026-06-10', '2027-06-10', 'active'),
    ('PT-211', 'давление', '3051TG', '4081583', 0, 4, 0.25, '2026-04-05', '2027-02-15', 'active'),
    ('ME-531', 'влагомер', 'УДВН-1пм', '3252', 0.01, 2, 1.00, '2026-05-01', '2027-05-01', 'active');

-- КМХ.
INSERT INTO sikn.kmh (ts, equipment_tag, result, protocol_no, note)
VALUES
    ('2026-11-01 10:00:00+03', 'FT-321', 'годен', 'КМХ-2026-11-01/1', 'отклонение в допуске'),
    ('2026-10-15 09:00:00+03', 'DT-531', 'годен', 'КМХ-2026-10-15/2', 'плотность в норме'),
    ('2026-09-20 11:00:00+03', 'ME-531', 'не годен', 'КМХ-2026-09-20/3', 'требуется ТО');

-- Технологическая карта (учебные уставки).
INSERT INTO sikn.tech_card (parameter, unit, low_limit, high_limit, alarm_delay_s, action)
VALUES
    ('Давление в ИЛ', 'МПа', 0.4, 3.6, 10, 'сигнализация, останов при сохранении'),
    ('Температура в ИЛ', '°C', 5.0, 30.0, 10, 'сигнализация'),
    ('Плотность', 'кг/м3', 760, 880, 5, 'сигнализация'),
    ('Расбаланс линий', '%', NULL, 5.0, 60, 'сигнализация, проверка линий'),
    ('Расход', 'т/ч', 0, 400, 5, 'сигнализация при выходе за диапазон');

-- Документы (пример).
INSERT INTO sikn.documents (doc_type, doc_no, doc_date, storage_until, file_path)
VALUES
    ('Свидетельство о поверке', 'С-АС/16-09-2026/559147928', '2026-09-16', '2027-09-16', '/docs/verification/ft321.pdf'),
    ('Протокол КМХ', 'КМХ-2026-11-01/1', '2026-11-01', '2027-11-01', '/docs/kmh/ft321-2026-11-01.pdf'),
    ('Паспорт качества', 'ПК-2026-12-01/1', '2026-12-01', '2031-12-01', '/docs/passports/pk-2026-12-01-1.pdf'),
    ('Акт приёма-сдачи', 'АПС-2026-12-01/1', '2026-12-01', '2031-12-01', '/docs/acts/aps-2026-12-01-1.pdf');

-- Пример отчёта и паспорта (payload — упрощённый).
INSERT INTO sikn.reports (report_type, period_start, period_end, payload)
VALUES
    ('shift', '2026-12-01 00:00:00+03', '2026-12-01 12:00:00+03',
     jsonb_build_object('shift', '1 смена', 'note', 'учебный пример'));

INSERT INTO sikn.passports (passport_no, ts, report_id, payload)
SELECT 'ПК-2026-12-01/1', '2026-12-01 12:00:00+03', report_id,
       jsonb_build_object(
           'temperature_c', 20.1,
           'pressure_mpa', 0.60,
           'density_kgm3', 860.0,
           'density20_kgm3', 859.7,
           'density15_kgm3', 861.8,
           'water_pct', 0.52,
           'salt_mgdm3', 47.0,
           'solids_pct', 0.012,
           'sulfur_pct', 0.54,
           'h2s_ppm', 2.1,
           'mercaptans_ppm', 4.2
       )
FROM sikn.reports
WHERE report_type = 'shift' AND period_start = '2026-12-01 00:00:00+03';

INSERT INTO sikn.acts (act_no, ts, report_id, payload)
SELECT 'АПС-2026-12-01/1', '2026-12-01 12:00:00+03', report_id,
       jsonb_build_object(
           'mass_gross_t', 960.000,
           'mass_net_t', 954.912,
           'volume_m3', 1116.279,
           'passport_no', 'ПК-2026-12-01/1'
       )
FROM sikn.reports
WHERE report_type = 'shift' AND period_start = '2026-12-01 00:00:00+03';
