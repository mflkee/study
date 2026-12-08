# ССПО — практики 1–2

Сценарий: снятие наличных в банкомате.

| Что | Где |
|---|---|
| BPMN-процесс | `bpmn/atm-withdrawal.bpmn` (открыть в Camunda Modeler или bpmn.io) |
| Картинка BPMN | `bpmn/atm-withdrawal.png` / `.svg` |
| Диаграмма последовательности | `uml/sequence-withdrawal.puml` + `.png` / `.svg` |
| UseCase-диаграмма | `uml/usecase-atm.puml` + `.png` / `.svg` |
| Отчёт | `отчёт/Отчёт — ССПО, практики 1-2.docx` / `.pdf` / `.md` |
| Всё одним архивом | `ССПО — практики 1-2.zip` |

## Что отправлять Тарасову

Достаточно приложить к письму:

1. `ССПО — практики 1-2.zip` — там лежит всё;
2. или отдельно `atm-withdrawal.bpmn` и `Отчёт — ССПО, практики 1-2.pdf`.

Тема письма, например: «ССПО, практики 1–2, Макеев Г. Б.»

## Как пересобрать

```bash
# BPMN: координаты и PNG/SVG
cd bpmn
python3 add-di.py
# затем bpmn-to-image atm-withdrawal.bpmn:atm-withdrawal.png

# UML
cd ../uml
plantuml -tpng sequence-withdrawal.puml usecase-atm.puml
plantuml -tsvg sequence-withdrawal.puml usecase-atm.puml

# Отчёт
cd ../отчёт
/tmp/opencode/reportvenv/bin/python build_report.py
libreoffice --headless --convert-to pdf "Отчёт — ССПО, практики 1-2.docx"
```
