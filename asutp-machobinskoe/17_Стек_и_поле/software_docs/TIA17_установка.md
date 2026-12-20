# TIA Portal V17 — официальный trial и установка

## 1. Что качать

Официальная запись Siemens:

```
https://support.industry.siemens.com/cs/document/109784440/
  simatic-step-7-incl-safety-s7-plcsim-and-wincc-v17-trial-download
```

Нужен аккаунт **mySiemens** (бесплатный). Trial — **21 день**, полный
функционал.

Для S7-1200 достаточно:

- **STEP 7 V17** (DVD1; DVD2 — HSP/Open Source, можно позже);
- **S7-PLCSIM V17**;
- WinCC/Safety — по желанию, не обязательны для базовой лабы.

Скачивать в одну папку, например `~/Downloads/tia17/`.

## 2. Куда ставим

`siemens-lab`:

- Windows Server 2016 Desktop Experience;
- 8 ГБ RAM (минимум для V17), 4 vCPU;
- ~60 ГБ свободно — хватает;
- TIA нет.

Если установщик откажется из-за Server 2016 — соберём Win10 VM.

## 3. Установка (порядок)

1. Смонтировать/распаковать STEP 7 V17.
2. Запустить `Start.exe` от администратора.
3. Выбрать **STEP 7 Professional**; снять лишние опции (WinCC/Safety/Startdrive),
   если не нужны.
4. Дождаться установки, перезагрузить.
5. Установить **S7-PLCSIM V17**.
6. Запустить TIA, в окне лицензии выбрать **Trial**.
7. Сделать снапшот `clean-tia`.

## 4. Важно

- Trial стартует с первого запуска/активации; не запускать TIA заранее.
- Не ставить TIA в `codesys-lab`: конфликт с CODESYS/Control Win.
- Во время установки запущена только `siemens-lab` (RAM).
- Кряки/сторонние «full package» не используем.

## 5. Передача файлов в VM

- Вариант A: скачать прямо в `siemens-lab` (браузер/`Invoke-WebRequest`).
- Вариант B: скачать на хост, затем HTTP-сервер на `192.168.122.1:8000`
  или ISO и копирование внутри VM.
