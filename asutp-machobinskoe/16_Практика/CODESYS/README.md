# CODESYS: лабораторный стенд

## Что установлено

| Компонент | Версия | Путь |
|-----------|--------|------|
| CODESYS Development System | 3.5.16.10 | `C:\Program Files (x86)\CODESYS 3.5.16.10\CODESYS\Common\CODESYS.exe` |
| CODESYS Control Win V3 | 3.5.16.10 | служба `CODESYS Control Win V3` |
| CODESYS Gateway V3 | 3.5.16.10 | служба `CODESYS Gateway V3` |
| CODESYS ServiceControl | 3.5.16.10 | служба `CODESYS ServiceControl` |
| CODESYS OPC Server 3 | — | `C:\Program Files (x86)\CODESYS 3.5.16.10\CODESYS OPC Server 3` |

Службы должны быть **Running**:

```powershell
Get-Service 'CODESYS*' | Format-Table Name,Status,StartType
```

## Как устроен проект

```
Device (CODESYS Control Win V3)
├── PLC_PRG
├── Task Configuration
│   ├── MainTask (циклическая)
│   └── ...
├── Application
│   ├── GVL_IO
│   ├── GVL_Setpoints
│   ├── GVL_Alarms
│   ├── PRG_Main
│   ├── FB_Valve / FB_Pump / FB_AI / FB_PID / FB_Interlock
│   └── DUT_*
└── Device configuration (модули, адреса)
```

Правило: **одна библиотека типовых FB** на все объекты. Различия — в данных, не в копипасте.

## Первый проект

Пошагово — в `01_Первый_проект.md`:

1. Новый проект → устройство **CODESYS Control Win V3**.
2. `PLC_PRG` на ST.
3. `FB_AI`, `FB_Valve`, `FB_Pump`.
4. Сборка → Login → Run.
5. Проверка online: значения, forcing, watchdog.

## Связь с Alpha

`02_Modbus_для_Альфы.md`:

- в CODESYS добавляется **Modbus TCP Slave**;
- регистры/катушки маппятся на переменные;
- в Alpha добавляется **Modbus TCP Master** и `modbus-link-map`;
- проверяется качество при обрыве.

## Заготовка для АБАК

`04_Заготовка_АБАК.md` — стартовый проект `ABAK_DNS1` и исходники в
`starter_ABAK/`: структура, карта INT-регистров, простая логика насоса и
защит, проверка через `17_Стек_и_поле/tools/modbus_client.py`. Это тот же
проект, который потом дополняется до общего узла АБАК + Siemens в Alpha.

## Vim / внешний редактор

CODESYS-редактор не поддерживает Vim-режим. Рабочая схема:

1. Писать ST в Neovim на Linux-хосте (буфер обмена через spice-vdagent).
2. Вставлять в CODESYS:
   - declaration — во вкладку объявлений;
   - implementation — во вкладку кода.
3. Собирать/заливать в CODESYS.
4. Держать `.st`-исходники в git; периодически сверять с CODESYS.

Подробнее — в `03_Vim_и_ST.md`.
