# Инструменты стенда

## `vm_winrm.py`

Запуск PowerShell на лабораторных VM через WinRM.

```bash
python -m venv .venv
. .venv/bin/activate
pip install -r requirements.txt

python vm_winrm.py codesys-lab "hostname"
python vm_winrm.py alpha-lab "Get-Service Alpha* | Format-Table Name,Status"
python vm_winrm.py siemens-lab "Get-NetIPAddress -AddressFamily IPv4"
```

VM и доступы — в `../13_VM_стенд.md`. Пароли лабораторные.

## `modbus_sim.py` — эмулятор трёх контроллеров

Поднимает Modbus TCP на хосте и отдаёт три unit ID:

| Unit | Что эмулирует |
|---|---|
| 1 | АБАК |
| 2 | Siemens S7-1200 |
| 3 | SUPCON (DCS/SIS, только для SCADA-части) |

```bash
python3 modbus_sim.py 5020
# в Alpha: устройство Modbus TCP 192.168.122.1:5020, unit 1/2/3
```

Регистры: IR 0..4 — уровень, давление, температура, расход, ток;
HR 0..9 — уставки/команды; coils 0..8 — команды/лампа.

## `modbus_client.py` — проверка

```bash
python3 modbus_client.py 127.0.0.1 1 input 0 5
python3 modbus_client.py 127.0.0.1 2 coils 0 8
python3 modbus_client.py 127.0.0.1 3 write 10 55

# живой CODESYS: порт последним аргументом
python3 modbus_client.py 192.168.122.146 1 input 0 5 502
python3 modbus_client.py 192.168.122.146 1 coil 0 1 502
```

## `vm_guard.sh` — предохранитель по памяти

```bash
tools/vm_guard.sh status
tools/vm_guard.sh can-start alpha-lab
tools/vm_guard.sh start alpha-lab
```

Отказывается запускать третью VM и проверяет, что хватает доступной RAM
(память VM + 4 ГБ резерва хосту). Причина: 11.12.2026 три VM (20 ГБ из 23)
вызвали OOM и зависание хоста.

## Требования

- Python 3.9+
- `pywinrm`
- сеть `192.168.122.0/24` (libvirt `default`)
- WinRM на VM: порт 5985

## Если WinRM не отвечает

1. `nmap -Pn -p 5985 <ip>` — открыт ли порт.
2. На VM: `winrm quickconfig -q`.
3. Проверить пользователя `labadmin` и пароль.
4. Для `siemens-lab` — `transport=ntlm`, для остальных — `basic`.
