# AGENTS.md — как работать с этим каталогом (инструкция для ИИ-ассистента)

Этот каталог — учебный стенд по **MasterSCADA 4D 2.0** (среда разработки DT 2.0) на
Arch Linux + Wayland/niri. Здесь живут: установочные артефакты, конспекты, офлайн/онлайн
документация и курс обучения (`course/`).

> Читай этот файл первым. Он объясняет, **где брать документацию** и **как проверять факты**,
> чтобы не выдумывать API и не путать версии линейки 1.3.x и 2.0.

---

## 1. Что установлено и где

| Item | Значение |
|---|---|
| Продукт | **MasterSCADA 4D DT 2.0** (кроссплатформенная среда разработки), версия в курсе — **2.0.4** |
| Дистрибутив | пакет `.deb`: `MS4D_DT_2.0_astralin-x64_2.0.4.<build>.deb` (~830 МБ) |
| Куда ставится | **`/opt/MasterSCADA 4D DT 2.0/`** (в 2.0.3 было `/opt/MasterSCADA 4D 2.0/`; установка ~2 ГБ) |
| Ярлык | `/usr/share/applications/MasterSCADA4D_2.0.desktop` → меню «Разработка» |
| Скрипт запуска курса | [`scripts/run-masterscada.sh`](scripts/run-masterscada.sh) |
| Данные приложения | `~/.config/MasterSCADA 4D DT 2.0/` (Electron user-data: кэш, cookies, DevTools; настройки IDE — `~/.config/MPSSoft/MasterSCADA4D_DT_2.0/`) |
| Проекты | хранятся в **PostgreSQL** (не в файлах! — см. §5) |

Источник `.deb` (у пользователя): `~/Downloads/`, `~/projects/SIKN1520SCADA/`, сетевая «Папка группы/АСУ ТП/Дистрибутивы/`.

### 1.1. Референсный проект (реальный объект)

Учебный проект — с действующего объекта: `~/projects/SIKN1520SCADA/СИКН 1520 ИНК/`
(MasterSCADA 4D **1.3.x**, хранилище **Firebird** `.fdb` 248 МБ + `info.xml`, `База данных.sql`).
В 2.0 открывается через **миграцию из 1.3.x**. Хранилище `.fdb` в git не коммитим.
Полный разбор — [`course/projects/sikn-1520-ink.md`](course/projects/sikn-1520-ink.md).

## 2. Технологический стек (проверено вскрытием `.deb`)

Среда разработки — это **не монолит**, а связка из трёх частей. Это важно: определяет,
что она переносима на любой Linux x64, а не только на Astra.

| Слой | Технология | Расположение |
|---|---|---|
| UI/редактор | **Electron 28.3.3** (Chromium 120.0.6099.291) | `MasterSCADA4D_2.0` + `resources/app.asar` |
| Ядро RT/сервер | **.NET 8.0 (CoreCLR, self-contained)** | `resources/MasterSCADA4D_Server/` |
| Драйверы/плагины | C++ (**Boost 1.86**), SQLite, soci | `.../MasterSCADA4D_Server/Config/MasterPLC/linux/*.so` (138 `.so`) |
| БД проектов | **PostgreSQL ≥ 10** | внешний сервер |

Зависимости `.deb` (все штатные, есть в Arch через `pacman`):
`libgtk-3-0 libnotify4 libnss3 libxss1 libxtst6 xdg-utils libatspi2.0-0 libuuid1 libsecret-1-0`
(+ recommends `libappindicator3-1`).
Требования к glibc мизерные: Electron — `GLIBC_2.17`, CoreCLR — `GLIBC_2.16`;
единственное «свежее» — `GLIBCXX_3.4.32` (GCC 13+, в Arch есть).

## 3. ГДЕ ДОКУМЕНТАЦИЯ (главное)

### 3.1. Онлайн-справка (актуальная, для 2.0) — ОСНОВНОЙ ИСТОЧНИК
- **База:** `https://support.mps-soft.ru/ms4d_web/`
- **Оглавление (ToC) в виде списка тем:** `https://support.mps-soft.ru/ms4d_web/hmcontent.html`
- Каждая тема — отдельный файл, напр. `.../ms4d_web/sistemnwe_trebovaniya_dt.html`.
- Скачать тему целиком: `fetch("https://support.mps-soft.ru/ms4d_web/<файл>.html")`
  (это WebHelp: полезный текст лежит в `<body>`, ссылки вида `<a href="...html">` — по ним ходи).

**Как найти нужную страницу:** скачай `hmcontent.html`, вытащи все `href="*.html"`,
отфильтруй по имени (имена латиницей-транслитом, напр. `ustanovka_dt_linux.html`,
`ust_postgresql_linux.html`, `redaktor_st.html`). Полный список тем — в
[`docs/reference/`](docs/reference/) и в скрипте [`docs/fetch-docs.sh`](docs/fetch-docs.sh).

Полезные страницы-«якоря»:

| Тема | Файл |
|---|---|
| Системные требования среды разработки | `sistemnwe_trebovaniya_dt.html` |
| Системные требования среды исполнения (RT) | `sistemnwe_trebovaniya_rt.html` |
| Установка DT на Linux | `ustanovka_dt_linux.html` |
| Установка PostgreSQL (сервера) для Linux | `ust_postgresql_linux.html` |
| Описание ярлыков / запуск | `zapusk_dt_win.html`, `opisanie_yarlwkov_rt.html` |
| Редакторы: ST / FBD / C# / HMI | `redaktor_st.html`, `redaktor_fbd.html`, `redaktor_c.html`, `redactor_hmi.html` |
| Быстрый старт (уроки) | `БС. Урок …` → см. ToC |
| Поддерживаемые ОС (продукт) | см. §4 |

### 3.2. Веб-справка интернет (старая линейка 1.3.x)
- `https://help.iek-digital.ru/Help-web/` — **осторожно: это версия 1.3.x**, не 2.0.
  Для 2.0 бери `support.mps-soft.ru/ms4d_web/`.

### 3.3. Продуктовые страницы вендора
- MasterSCADA 4D DT 2.0: `https://iek-digital.ru/products/masterscada-4d-dt-2-0/`
- MasterSCADA 4D (1.3.x): `https://iek-digital.ru/products/masterscada-4d/`
- Дистрибутивы/демо/лицензии — по регистрации на `https://iekid.iek.ru/`.

### 3.4. Офлайн-зеркало (по желанию)
Скрипт [`docs/fetch-docs.sh`](docs/fetch-docs.sh) качает всю справку 2.0 (~1050 страниц)
в `docs/offline/` (каталог в `.gitignore`). Запускать при необходимости:
```bash
bash docs/fetch-docs.sh
```
Локальные авторские конспекты (читать в первую очередь, они короче): [`docs/reference/`](docs/reference/).

## 4. Ключевые факты (чтобы не ошибаться)

- **Официально поддерживаемые ОС среды разработки DT 2.0:** Windows 10+, **Astra Linux SE 1.7x / 1.8x**.
- **Фактически:** Electron-пакет запускается и на **Arch + niri/Wayland** (проверено, см. `course/00-orientation/lessons/02-*`). Это **не** поддерживаемая вендором конфигурация — потенциальные проблемы возможны и официальной поддержки не будет.
- **Среда исполнения (RT)** официально поддерживает Linux шире: AstraLinux, Debian, AltLinux, РЕД ОС (ядро ≥ 3.18, x86/x64/arm/arm64).
- **Работа в виртуальной машине** разрешена, но вендор **не гарантирует** производительность.
- **Разработка** — только через среду разработки (DT). На Linux исторически RT-only; DT 2.0 — первый кроссплатформенный редактор (это бета).
- **Лицензии:** среда разработки бесплатна; лицензируется число внешних каналов/клиентов. RT — демо 1 час (`RT Demo`) или по ключу.

## 5. PostgreSQL — обязателен
В DT 2.0 **все проекты сохраняются в PostgreSQL** (в 1.3.x было в файлах). Версия ≥ 10,
вендор рекомендует свежую; в инструкции — **PostgresPro 1C-14**. См. тему
`ust_postgresql_linux.html`. Для курса поднимаем PostgreSQL в Docker (изолированно от хоста).

## 6. Конвенции курса (`course/`)

- Модули идут строго по номерам: `NN-название/`. Каждый модуль: `README.md` (цели+чеклист),
  `theory.md` (конспект), `lessons/` (пошаговые уроки), `examples/`, `exercises/`
  (решения в `solutions/`), `labs/`.
- Соотношение **30% чтения / 70% практики**. Каждый урок заканчивается заданием.
- Факты о версиях/горячих клавишах/меню — **только из справки**, не выдумывать. Если
  утверждение не проверено на стенде — пометить **`UNVERIFIED`**.
- Прогресс — в [`course/PROGRESS.md`](course/PROGRESS.md).

## 7. Правила для ИИ-ассистента
1. Перед ответом про интерфейс/функции SCADA — **сверься со справкой** (см. §3.1), не полагайся на память.
2. Не смешивай версии: 2.0 (DT, PostgreSQL-проекты) ≠ 1.3.x (старая веб-справка).
3. Правки — в файлы этого каталога; приложение и систему без спроса не трогать.
4. Всё, что запускалось/проверялось — фиксировать (команда + результат), отмечать `UNVERIFIED` иначе.
5. Коммиты в репозиторий `study` — по явной просьбе.
