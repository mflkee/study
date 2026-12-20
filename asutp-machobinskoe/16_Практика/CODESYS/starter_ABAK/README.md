# starter_ABAK — исходники стартового проекта

Готовые ST-файлы для проекта `ABAK_DNS1` (CODESYS Control Win V3).

| Файл | Что | Куда в CODESYS |
|---|---|---|
| `GVL_IO.st` | сигналы процесса | GVL `GVL_IO` |
| `GVL_Setpoints.st` | уставки RETAIN | GVL `GVL_Setpoints` |
| `GVL_Modbus.st` | регистры Modbus TCP Slave | GVL `GVL_Modbus` |
| `FB_AI.st` | масштабирование 4..20 мА + обрыв | FB `FB_AI` |
| `FB_Pump.st` | пуск/стоп/самоблокировка/таймаут | FB `FB_Pump` |
| `PRG_Main.st` | заглушка процесса + защиты + насос | Program `PRG_Main` |
| `PRG_Modbus.st` | раскладка величин в регистры | Program `PRG_Modbus` |
| `PLC_PRG.st` | точка входа MainTask (20 мс) | Program `PLC_PRG` |

Полная инструкция, карта регистров и проверки — `../04_Заготовка_АБАК.md`.
