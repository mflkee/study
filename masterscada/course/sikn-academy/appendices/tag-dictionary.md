# Словарь тегов мини-СИКН

> Единый справочник параметров. Используйте его при создании проекта,
> SQL-схемы и отчётов. Имена — латиницей, подписи — по-русски.
>
> Внутри типа «Измерительная линия» параметры могут называться коротко
> (`G_m`, `Rho`, `T`), а на уровне экземпляра/тега — с префиксом
> (`L1_G_tph`, `L2_Rho_kgm3`). Это нормально: короткие имена — для формулы,
> полные — для дерева, SQL и OPC UA.

## Линия (`L1`, `L2`, `L3`)

| Тег | Тип | Ед. | Источник | Формула/смысл |
|---|---|---|---|---|
| `Lx_G_tph` | REAL | т/ч | CMF400/5700 (импульсный) | массовый расход |
| `Lx_Rho_kgm3` | REAL | кг/м³ | CDM100P (БИК, импульсный) | плотность |
| `Lx_T_degC` | REAL | °C | TT (4–20 мА) | температура |
| `Lx_P_MPa` | REAL | МПа | PT (4–20 мА) | давление |
| `Lx_W_pct` | REAL | % | влагомер (4–20 мА) | вода |
| `Lx_Q_m3h` | REAL | м³/ч | расчёт | `G_m * 1000 / Rho` |
| `Lx_Gset_tph` | REAL | т/ч | HMI | задание расхода |
| `Lx_SimMode` | INT | — | HMI | 0 норма, 1 колебания, 2 отказ, 3 утечка, 4 останов |
| `Lx_Status` | INT | — | имитатор/расчёт | 0 останов, 1 работа, 2 неисправность |
| `Lx_Valid` | BOOL | — | имитатор/расчёт | достоверность |
| `Lx_Vtotal_m3` | LREAL | м³ | расчёт | интеграл `Q_v` |
| `Lx_Mgross_t` | LREAL | т | расчёт | интеграл `G_m` |
| `Lx_Mnet_t` | LREAL | т | расчёт | интеграл `G_m*(1-W/100)` |
| `Lx_QualityCode` | INT | — | канал/расчёт | 0 good, 1 invalid, 2 questionable, 3 frozen, 4 comm lost, 5 config |
| `Lx_Ack` | BOOL | — | HMI | квитирование |

## Качество (`Q`)

| Тег | Тип | Ед. | Источник |
|---|---|---|---|
| `Q_Rho15_kgm3` | REAL | кг/м³ | плотномер/лаборатория |
| `Q_Rho20_kgm3` | REAL | кг/м³ | плотномер/лаборатория |
| `Q_Water_pct` | REAL | % масс. | лаборатория |
| `Q_Salt_mgdm3` | REAL | мг/дм³ | лаборатория |
| `Q_Solids_pct` | REAL | % | лаборатория |
| `Q_Sulfur_pct` | REAL | % | лаборатория |
| `Q_H2S_ppm` | REAL | ppm | лаборатория |
| `Q_Mercaptans_ppm` | REAL | ppm | лаборатория |
| `Q_VaporPressure_kPa` | REAL | кПа | лаборатория |
| `Q_Fraction200_pct` | REAL | % | лаборатория |
| `Q_Fraction300_pct` | REAL | % | лаборатория |
| `Q_Paraffin_pct` | REAL | % | лаборатория |
| `Q_OrganicChlorides_ppm` | REAL | ppm | лаборатория |

## Общие (`Common`)

| Тег | Тип | Ед. | Смысл |
|---|---|---|---|
| `Common_Vsum_m3` | LREAL | м³ | сумма объёмов по линиям |
| `Common_MgrossSum_t` | LREAL | т | сумма массы брутто |
| `Common_MnetSum_t` | LREAL | т | сумма массы нетто |
| `Common_Imbalance_pct` | REAL | % | расбаланс рабочих линий |
| `Common_ShiftNo` | INT | — | номер смены |
| `Common_ReportPeriod` | STRING | — | период отчёта |

## Соглашения

- `Lx` — `L1`, `L2`, `L3`.
- `_tph` — тонн в час; `_m3h` — м³/ч; `_kgm3` — кг/м³; `_degC` — °C;
  `_MPa` — МПа; `_pct` — проценты.
- В SQL те же величины: `mass_flow_tph`, `volume_flow_m3h`,
  `density_kgm3`, `temp_c`, `pressure_mpa`, `water_pct`.
- Для отчётов используйте `numeric`, для быстрых трендов — `REAL`.
- Не называйте параметры `T`, `P`, `Q` без префикса: в ST они могут
  конфликтовать с именами/типами.

## Минимальный набор для MVP

`L1_G_tph`, `L1_Rho_kgm3`, `L1_T_degC`, `L1_P_MPa`, `L1_W_pct`,
`L1_Q_m3h`, `L1_Gset_tph`, `L1_SimMode`, `L1_Status`, `L1_Valid`,
`L1_Vtotal_m3`, `L1_Mgross_t`, `L1_Mnet_t`.
