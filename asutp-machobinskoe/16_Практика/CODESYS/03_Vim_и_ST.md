# Vim/Neovim и ST: рабочая схема

## Коротко

- В CODESYS 3.5 **нет Vim-режима**. Настраиваются только горячие клавиши и тема редактора.
- Neovim может быть **редактором** ST, но **не заменяет** CODESYS: target, сборка под АБАК, download, online change, отладка, HMI — только в CODESYS.
- Реалистичная схема: **Neovim пишет ST → CODESYS собирает/заливает**.

## Что есть для ST в Neovim

| Инструмент | Что даёт |
|------------|----------|
| `stplc.vim` | подсветка синтаксиса ST |
| `pirminbleiker/st-lsp`, `kropochev/st-lsp` | LSP для IEC 61131-3 ST: диагностика, подсказки |
| `trust-platform` | набор тулинга для ST |
| `bartei/rust-plc` | компилятор + LSP + отладчик, но свой рантайм |

Важно: LSP для ST **не знает проект CODESYS** (библиотеки, target, device tree, ABAC). Он проверяет язык, а не проект. Возможны ложные срабатывания на прагмах и библиотеках CODESYS.

## Схема работы

1. На Linux-хосте: Neovim + `stplc.vim` (+ LSP, если настроен).
2. Исходники ST — в git:
   ```
   ~/projects/plc-lab/
   ├── st/
   │   ├── FB_Valve.decl.st
   │   ├── FB_Valve.impl.st
   │   ├── FB_Pump.decl.st
   │   ├── FB_Pump.impl.st
   │   ├── FB_AI.decl.st
   │   ├── FB_AI.impl.st
   │   ├── PRG_Main.impl.st
   │   └── GVL_IO.decl.st
   ├── templates/
   └── README.md
   ```
3. В CODESYS: declaration — во вкладку объявлений, implementation — во вкладку кода.
4. Сборка/логин/запуск — в CODESYS.
5. Периодически экспорт из CODESYS в PLCopenXML/`.st` и сверка с git.

## Разделение declaration/implementation

В CODESYS у POU две вкладки. В одном `.st` делай маркеры:

```st
(* === DECLARATION === *)
FUNCTION_BLOCK FB_Valve
VAR_INPUT
    xOpenCmd : BOOL;
END_VAR

(* === IMPLEMENTATION === *)
xOpenOut := xOpenCmd;
```

Или два файла: `FB_Valve.decl.st` и `FB_Valve.impl.st`. Так меньше шансов вставить код не туда.

## Копипаст: что учесть

- Единый отступ (4 пробела или табы — как в проекте).
- Не вставлять declaration в implementation и наоборот.
- CODESYS-прагмы (`{attribute ...}`), библиотеки и типы ABAC LSP не знает.
- Имена — латиница/цифры/`_`; без кириллицы и пробелов.
- После вставки — Build; не «на глаз».

## PLCopenXML

- Экспорт POU в PLCopenXML → правка ST в Neovim → импорт обратно.
- Плюс: сохраняется структура проекта.
- Минус: XML-обёртка, не чистый `.st`.

## CODESYS Scripting

Сборку можно автоматизировать без кликов:

```bat
CODESYS.exe --runscript="build.py"
```

В скрипте — открыть проект, `project.build()`, экспорт/импорт. Это всё равно CODESYS, но headless. Для CI — CODESYS Automation Server/Build Server (лицензии).

## Чего Neovim не заменит

- дерево устройств, задачи, I/O-мэппинг;
- target АБАК и компилятор под него;
- login/download/online change/boot application;
- watch/forcing/trends;
- HMI, тревоги, OPC UA/Modbus, лицензии.

## Чек-лист

- [ ] Установлен Neovim + `stplc.vim`.
- [ ] Есть папка `st/` и git.
- [ ] Declaration и implementation разделены.
- [ ] Вставка в CODESYS проверена Build'ом.
- [ ] Есть экспорт/бэкап проекта CODESYS.
- [ ] Понятно, что target/сборка — только в CODESYS.
