-- Учебная схема «Мини-СИКН» для PostgreSQL.
-- Запуск: psql -d sikn_course -f schema.sql
-- Схема намеренно упрощена; в реальном СИКН добавляются журналы,
-- протоколы КМХ, пломбы, документы и роли.

CREATE SCHEMA IF NOT EXISTS sikn;

DROP TABLE IF EXISTS
    sikn.documents,
    sikn.kmh,
    sikn.equipment,
    sikn.journal_si,
    sikn.acts,
    sikn.passports,
    sikn.reports,
    sikn.alarms,
    sikn.shifts,
    sikn.quality,
    sikn.totals,
    sikn.measurements,
    sikn.tech_card,
    sikn.lines
CASCADE;

CREATE TABLE sikn.lines (
    line_id          smallint PRIMARY KEY,
    line_name        text NOT NULL,
    role             text NOT NULL CHECK (role IN ('working', 'reserve', 'control')),
    flowmeter_model  text,
    flowmeter_serial text,
    range_min_tph    numeric(10,3) NOT NULL,
    range_max_tph    numeric(10,3) NOT NULL,
    accuracy_pct     numeric(5,3) NOT NULL
);

CREATE TABLE sikn.measurements (
    ts               timestamptz NOT NULL,
    line_id          smallint NOT NULL REFERENCES sikn.lines(line_id),
    mass_flow_tph    numeric(10,3),
    volume_flow_m3h  numeric(10,3),
    density_kgm3     numeric(8,2),
    temp_c           numeric(6,2),
    pressure_mpa     numeric(6,3),
    water_pct        numeric(6,3),
    valid            boolean NOT NULL DEFAULT true,
    quality_code     smallint NOT NULL DEFAULT 0,
    PRIMARY KEY (ts, line_id)
);

CREATE INDEX measurements_line_ts_idx ON sikn.measurements (line_id, ts DESC);
CREATE INDEX measurements_ts_idx ON sikn.measurements (ts DESC);
CREATE INDEX measurements_quality_idx ON sikn.measurements (quality_code)
    WHERE quality_code <> 0;

CREATE TABLE sikn.totals (
    ts                 timestamptz NOT NULL,
    line_id            smallint NOT NULL REFERENCES sikn.lines(line_id),
    volume_total_m3    numeric(14,3) NOT NULL,
    mass_gross_total_t numeric(14,3) NOT NULL,
    mass_net_total_t   numeric(14,3) NOT NULL,
    PRIMARY KEY (ts, line_id)
);

CREATE TABLE sikn.quality (
    ts               timestamptz NOT NULL,
    line_id          smallint NOT NULL REFERENCES sikn.lines(line_id),
    density15_kgm3   numeric(8,2),
    density20_kgm3   numeric(8,2),
    water_mass_pct   numeric(6,3),
    salt_mgdm3       numeric(10,2),
    solids_pct       numeric(6,3),
    sulfur_pct       numeric(6,3),
    h2s_ppm          numeric(10,2),
    mercaptans_ppm   numeric(10,2),
    PRIMARY KEY (ts, line_id)
);

CREATE TABLE sikn.shifts (
    shift_id    serial PRIMARY KEY,
    start_ts    timestamptz NOT NULL,
    end_ts      timestamptz NOT NULL,
    shift_name  text NOT NULL,
    UNIQUE (start_ts, end_ts)
);

CREATE TABLE sikn.alarms (
    alarm_id   bigserial PRIMARY KEY,
    ts         timestamptz NOT NULL,
    line_id    smallint REFERENCES sikn.lines(line_id),
    code       text NOT NULL,
    severity   smallint NOT NULL CHECK (severity BETWEEN 1 AND 3),
    message    text NOT NULL,
    ack_ts     timestamptz,
    ack_user   text
);

CREATE INDEX alarms_ts_idx ON sikn.alarms (ts DESC);
CREATE INDEX alarms_code_idx ON sikn.alarms (code);

CREATE TABLE sikn.reports (
    report_id     bigserial PRIMARY KEY,
    report_type   text NOT NULL CHECK (report_type IN ('2h', 'shift', 'day', 'month')),
    period_start  timestamptz NOT NULL,
    period_end    timestamptz NOT NULL,
    payload       jsonb NOT NULL,
    created_ts    timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE sikn.passports (
    passport_id  bigserial PRIMARY KEY,
    passport_no  text NOT NULL UNIQUE,
    ts           timestamptz NOT NULL,
    report_id    bigint REFERENCES sikn.reports(report_id),
    payload      jsonb NOT NULL
);

CREATE TABLE sikn.acts (
    act_id     bigserial PRIMARY KEY,
    act_no     text NOT NULL UNIQUE,
    ts         timestamptz NOT NULL,
    report_id  bigint REFERENCES sikn.reports(report_id),
    payload    jsonb NOT NULL
);

CREATE TABLE sikn.journal_si (
    journal_id         bigserial PRIMARY KEY,
    ts                 timestamptz NOT NULL,
    line_id            smallint NOT NULL REFERENCES sikn.lines(line_id),
    volume_interval_m3 numeric(14,3),
    mass_interval_t    numeric(14,3),
    avg_temp_c         numeric(6,2),
    avg_pressure_mpa   numeric(6,3),
    avg_density_kgm3   numeric(8,2),
    UNIQUE (ts, line_id)
);

CREATE TABLE sikn.equipment (
    equipment_id      serial PRIMARY KEY,
    tag               text NOT NULL UNIQUE,
    equipment_type    text NOT NULL,
    model             text,
    serial_no         text,
    range_min         numeric(12,3),
    range_max         numeric(12,3),
    accuracy_pct      numeric(6,3),
    last_verification date,
    next_verification date,
    status            text NOT NULL DEFAULT 'active'
);

CREATE TABLE sikn.kmh (
    kmh_id        bigserial PRIMARY KEY,
    ts            timestamptz NOT NULL,
    equipment_tag text NOT NULL REFERENCES sikn.equipment(tag),
    result        text NOT NULL CHECK (result IN ('годен', 'не годен')),
    protocol_no   text,
    note          text
);

CREATE TABLE sikn.tech_card (
    tech_card_id  serial PRIMARY KEY,
    parameter     text NOT NULL,
    unit          text NOT NULL,
    low_limit     numeric(12,3),
    high_limit    numeric(12,3),
    alarm_delay_s integer,
    action        text
);

CREATE TABLE sikn.documents (
    document_id   serial PRIMARY KEY,
    doc_type      text NOT NULL,
    doc_no        text,
    doc_date      date,
    storage_until date,
    file_path     text
);

COMMENT ON SCHEMA sikn IS 'Учебная схема мини-СИКН (не для боевого применения)';
COMMENT ON TABLE sikn.measurements IS 'Минутные измерения по линиям';
COMMENT ON COLUMN sikn.measurements.quality_code IS
    '0 good, 1 invalid, 2 questionable, 3 frozen, 4 comm lost, 5 config error';
COMMENT ON TABLE sikn.totals IS 'Накопительные итоги по линии';
COMMENT ON TABLE sikn.journal_si IS 'Журнал регистрации показаний СИ (агрегат за интервал)';
