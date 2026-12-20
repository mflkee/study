# Связка CODESYS ↔ Alpha по Modbus TCP

> **Вводный материал по механике Modbus.** Имена тегов и карта здесь
> упрощённые/устаревшие. Актуальная карта ДНС-1 (INT-масштаб, МПа, Unit ID 1)
> — в `04_Заготовка_АБАК.md`; план — `../../20_План_и_статус.md`.

## Схема

```
CODESYS Control Win V3 (codesys-lab, 192.168.122.146)
  Modbus TCP Slave, порт 502, Unit ID 1
        ↑ Modbus TCP
Alpha.Server (alpha-lab, 192.168.122.68)
  modbus-tcp-master → external-runtime/PLC1 → modbus-link-map
        ↑
Alpha.HMI
```

CODESYS — **slave** (отдаёт регистры/катушки), Alpha — **master** (опрашивает).

## Часть 1. CODESYS: Modbus TCP Slave

1. Открой проект `Lab1_PLC`.
2. В дереве: правый клик по `Device` или `Application` → **Add Device**.
3. Найди **Modbus TCP Slave** (Fieldbuses → Modbus → Modbus TCP Slave).
4. Добавь. В настройках:
   - **Port**: `502`;
   - **Unit ID**: `1`;
   - остальное по умолчанию.
5. Открой **I/O Mapping** устройства Modbus TCP Slave.

### Как читать области Modbus в CODESYS

| Modbus | CODESYS | Кто пишет | Кто читает |
|--------|----------|-----------|------------|
| Coils (0x) | `%QX` | Alpha (master) | CODESYS (программа) |
| Discrete Inputs (1x) | `%IX` | CODESYS (программа) | Alpha |
| Input Registers (3x) | `%IW` | CODESYS (программа) | Alpha |
| Holding Registers (4x) | `%QW` | Alpha | CODESYS (программа) |

> Проверь на стенде: в разных версиях/документации обозначения могут отличаться. Если команда не доходит — сначала проверь, в какую область пишет master и какую читает slave.

### GVL_Modbus

```iecst
VAR_GLOBAL
    (* CODESYS → Alpha: измерения *)
    mwPT101      AT %IW0 : INT;    (* Input Register 0 *)
    mwLT102      AT %IW1 : INT;

    (* CODESYS → Alpha: состояния *)
    mxPumpRun    AT %IX0.0 : BOOL; (* Discrete Input 0 *)
    mxPAHH101    AT %IX0.1 : BOOL; (* Discrete Input 1 *)

    (* Alpha → CODESYS: команды/уставки *)
    mxPumpCmd    AT %QX0.0 : BOOL; (* Coil 0 *)
    mwSP101      AT %QW0 : INT;    (* Holding Register 0 *)
END_VAR
```

В `PRG_Main`:

```iecst
(* измерение 4–20 мА → 0..27648, потом в бар *)
mwPT101 := REAL_TO_INT(fbAI_PT101.PV * 2764.8);
mwLT102 := 6000; (* 60.0 % * 100 *)
mxPumpRun := fbPump1.xRunning;
mxPAHH101 := fbAI_PT101.PV > GVL_Setpoints.SP_PT_101_PAHH;

(* команды от Alpha *)
fbPump1(xStart := mxPumpCmd, xStop := NOT mxPumpCmd, ...);
(* уставка от Alpha *)
GVL_Setpoints.SP_PT_101_PAHH := INT_TO_REAL(mwSP101) / 100.0;
```

> В реальном проекте команды — не «уровень», а импульсы/фронты; для лаборатории можно уровень, но помни про `R_TRIG` и восстановление после ребута.

### Firewall

Разреши входящий TCP 502 в Windows:

```powershell
New-NetFirewallRule -DisplayName "CODESYS Modbus TCP 502" `
  -Direction Inbound -Protocol TCP -LocalPort 502 -Action Allow
```

Проверь из `alpha-lab`:

```powershell
Test-NetConnection 192.168.122.146 -Port 502
```

`TcpTestSucceeded : True`.

## Часть 2. Alpha: Modbus TCP Master

1. В `Station` открой `io-server SRV1`.
2. Добавь **Modbus TCP Master** (`modbus-tcp-master`), имя `MB_PLC1`.
   - `active = true`;
   - таймаут/период опроса — по умолчанию.
3. Добавь **external-runtime** (или `plc`) `PLC1` — это CODESYS.
4. Внутри `PLC1`:
   - `application-object "App"` — модель данных;
   - `modbus-tcp-slave` — параметры подключения:
     - адрес `192.168.122.146`;
     - порт `502`;
     - Unit ID `1`.
5. В `PLC1.App` создай атрибуты, которые будешь читать/писать:

```
PT_101_PV      REAL
LT_102_PV      REAL
PUMP1_RUN      BOOL
PUMP1_CMD      BOOL
PAHH_101_ACT   BOOL
SP_PT_101      REAL
```

6. Свяжи `PLC1.App` с мастером через `ref-to`/`deliver-with` (`MB_PLC1`).
7. Создай **modbus-link-map** (файл `plc_map.xml` или через UI).

### Формат link-map

Пример из `ModbusSimulator\ipes_map.xml`:

```xml
<root format-version="1">
  <item Binding="Introduced">
    <node-path>GlassError</node-path>
    <table>Holding Registers</table>
    <address>2</address>
    <bitposition>2</bitposition>
  </item>
</root>
```

Для нашей задачи:

```xml
<root format-version="1">
  <!-- CODESYS %IW0 -> PT_101 -->
  <item Binding="Introduced">
    <node-path>PT_101_PV</node-path>
    <table>Input Registers</table>
    <address>0</address>
  </item>

  <!-- CODESYS %IX0.0 -> PUMP1_RUN -->
  <item Binding="Introduced">
    <node-path>PUMP1_RUN</node-path>
    <table>Discrete Inputs</table>
    <address>0</address>
  </item>

  <!-- CODESYS %IX0.1 -> PAHH -->
  <item Binding="Introduced">
    <node-path>PAHH_101_ACT</node-path>
    <table>Discrete Inputs</table>
    <address>1</address>
  </item>

  <!-- Alpha -> CODESYS %QX0.0 -->
  <item Binding="Introduced">
    <node-path>PUMP1_CMD</node-path>
    <table>Coils</table>
    <address>0</address>
  </item>

  <!-- Alpha -> CODESYS %QW0 -->
  <item Binding="Introduced">
    <node-path>SP_PT_101</node-path>
    <table>Holding Registers</table>
    <address>0</address>
  </item>
</root>
```

> Для `REAL` обычно нужно 2 регистра и согласование порядка слов (big-endian/word-swap). Если значение «огромное» или «нулевое» — проверь порядок слов и тип.

## Часть 3. Проверка

- [ ] `Test-NetConnection 192.168.122.146 -Port 502` — True.
- [ ] CODESYS `Modbus TCP Slave` активен.
- [ ] В Alpha мастер `active=true`.
- [ ] `PT_101_PV` меняется при изменении `rSimPT` в CODESYS.
- [ ] `PUMP1_RUN` меняется при `xRunFb`.
- [ ] `PUMP1_CMD` из Alpha меняет `mxPumpCmd` в CODESYS.
- [ ] `SP_PT_101` из Alpha меняет уставку в CODESYS.
- [ ] Останов `CODESYS Control Win V3` → в Alpha качество `Bad`, а не `0`.
- [ ] После восстановления связи качество снова `Good`.

## Типовые ошибки

| Симптом | Причина |
|---------|---------|
| Нет связи | Firewall 502, не тот IP, Unit ID |
| Значение «сдвинуто» | 0-based vs 1-based адресация |
| Огромные числа | Word-swap / REAL в двух регистрах |
| Команда не доходит | Alpha пишет в coil, CODESYS читает `%IW` (или наоборот) |
| После рестарта команда «залипла» | Уровень вместо фронта, нет сброса |
| Качество не `Bad` при обрыве | Не настроен таймаут/качество в мастере |
