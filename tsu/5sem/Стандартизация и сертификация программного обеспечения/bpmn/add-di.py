#!/usr/bin/env python3
"""Добавляет BPMNDI к atm-withdrawal.bpmn.

Семантическая модель лежит в atm-withdrawal.bpmn, координаты — ниже.
Скрипт идемпотентен: если BPMNDiagram уже есть, он заменяет его.
"""

from __future__ import annotations

import re
from pathlib import Path

HERE = Path(__file__).resolve().parent
SOURCE = HERE / "atm-withdrawal.bpmn"

# id: (x, y, width, height)
SHAPES: dict[str, tuple[int, int, int, int]] = {
    # Пулы
    "Participant_Client": (40, 40, 300, 1060),
    "Participant_ATM": (380, 40, 520, 1060),
    # Клиент
    "StartEvent_Client": (172, 80, 36, 36),
    "Task_InsertCard": (80, 150, 220, 60),
    "Task_EnterPin": (80, 300, 220, 60),
    "Task_ChooseWithdrawal": (80, 450, 220, 60),
    "Task_EnterAmount": (80, 600, 220, 60),
    "Task_TakeCash": (80, 750, 220, 60),
    "Task_TakeCard": (80, 900, 220, 60),
    "EndEvent_Client": (172, 1020, 36, 36),
    # Банкомат, основной поток
    "StartEvent_ATM": (502, 80, 36, 36),
    "Task_AcceptCard": (400, 150, 240, 60),
    "Task_RequestPin": (400, 230, 240, 60),
    "Task_CheckPin": (400, 310, 240, 60),
    "Gateway_Pin": (500, 390, 40, 40),
    "Task_RequestOperation": (400, 470, 240, 60),
    "Task_RequestAmount": (400, 600, 240, 60),
    "Task_CheckBalance": (400, 680, 240, 60),
    "Gateway_Funds": (500, 760, 40, 40),
    "Task_DispenseCash": (400, 840, 240, 60),
    "Task_ReturnCardSuccess": (400, 920, 240, 60),
    "EndEvent_ATM_Success": (502, 1010, 36, 36),
    # Банкомат, ошибки
    "Task_ShowErrorPin": (700, 390, 180, 60),
    "Task_ReturnCardPinError": (700, 480, 180, 60),
    "EndEvent_ATM_PinError": (772, 570, 36, 36),
    "Task_ShowErrorFunds": (700, 760, 180, 60),
    "Task_ReturnCardFundsError": (700, 850, 180, 60),
    "EndEvent_ATM_FundsError": (772, 940, 36, 36),
}

# id: [(x, y), ...]
EDGES: dict[str, list[tuple[int, int]]] = {
    # Клиент
    "ClientFlow_1": [(190, 116), (190, 150)],
    "ClientFlow_2": [(190, 210), (190, 300)],
    "ClientFlow_3": [(190, 360), (190, 450)],
    "ClientFlow_4": [(190, 510), (190, 600)],
    "ClientFlow_5": [(190, 660), (190, 750)],
    "ClientFlow_6": [(190, 810), (190, 900)],
    "ClientFlow_7": [(190, 960), (190, 1020)],
    # Банкомат, основной поток
    "AtmFlow_1": [(520, 116), (520, 150)],
    "AtmFlow_2": [(520, 210), (520, 230)],
    "AtmFlow_3": [(520, 290), (520, 310)],
    "AtmFlow_4": [(520, 370), (520, 390)],
    "AtmFlow_5_Yes": [(520, 430), (520, 470)],
    "AtmFlow_5_No": [(540, 410), (700, 410)],
    "AtmFlow_6": [(520, 530), (520, 600)],
    "AtmFlow_7": [(520, 660), (520, 680)],
    "AtmFlow_8": [(520, 740), (520, 760)],
    "AtmFlow_9_Yes": [(520, 800), (520, 840)],
    "AtmFlow_9_No": [(540, 780), (700, 780)],
    "AtmFlow_10": [(520, 900), (520, 920)],
    "AtmFlow_11": [(520, 980), (520, 1010)],
    "AtmFlow_12": [(790, 450), (790, 480)],
    "AtmFlow_13": [(790, 540), (790, 570)],
    "AtmFlow_14": [(790, 820), (790, 850)],
    "AtmFlow_15": [(790, 910), (790, 940)],
    # Сообщения между клиентом и банкоматом
    "MessageFlow_Card": [(300, 180), (400, 180)],
    "MessageFlow_PinRequest": [(400, 260), (300, 330)],
    "MessageFlow_Pin": [(300, 330), (400, 340)],
    "MessageFlow_OperationRequest": [(400, 500), (300, 480)],
    "MessageFlow_Operation": [(300, 480), (400, 630)],
    "MessageFlow_AmountRequest": [(400, 630), (300, 630)],
    "MessageFlow_Amount": [(300, 630), (400, 710)],
    "MessageFlow_Cash": [(400, 870), (300, 780)],
    "MessageFlow_ReturnCard": [(400, 950), (300, 930)],
}

# id: (x, y, width, height) для подписей «да»/«нет»
EDGE_LABELS: dict[str, tuple[int, int, int, int]] = {}

PARTICIPANTS = {"Participant_Client", "Participant_ATM"}


def shape_xml(element_id: str) -> str:
    x, y, width, height = SHAPES[element_id]
    extra = ' isHorizontal="true"' if element_id in PARTICIPANTS else ""
    return (
        f'    <bpmndi:BPMNShape id="{element_id}_di" bpmnElement="{element_id}"{extra}>\n'
        f'      <dc:Bounds x="{x}" y="{y}" width="{width}" height="{height}" />\n'
        "    </bpmndi:BPMNShape>"
    )


def edge_xml(element_id: str) -> str:
    lines = [
        f'    <bpmndi:BPMNEdge id="{element_id}_di" bpmnElement="{element_id}">'
    ]
    for x, y in EDGES[element_id]:
        lines.append(f'      <di:waypoint x="{x}" y="{y}" />')
    label = EDGE_LABELS.get(element_id)
    if label:
        x, y, width, height = label
        lines.append("      <bpmndi:BPMNLabel>")
        lines.append(
            f'        <dc:Bounds x="{x}" y="{y}" width="{width}" height="{height}" />'
        )
        lines.append("      </bpmndi:BPMNLabel>")
    lines.append("    </bpmndi:BPMNEdge>")
    return "\n".join(lines)


def main() -> None:
    xml = SOURCE.read_text(encoding="utf-8")
    xml = re.sub(
        r"\n  <bpmndi:BPMNDiagram.*?</bpmndi:BPMNDiagram>",
        "",
        xml,
        flags=re.S,
    )
    diagram = [
        "  <bpmndi:BPMNDiagram id=\"BPMNDiagram_1\">",
        "    <bpmndi:BPMNPlane id=\"BPMNPlane_1\" bpmnElement=\"Collaboration_ATM\">",
    ]
    diagram.extend(shape_xml(element_id) for element_id in SHAPES)
    diagram.extend(edge_xml(element_id) for element_id in EDGES)
    diagram.extend(
        [
            "    </bpmndi:BPMNPlane>",
            "  </bpmndi:BPMNDiagram>",
        ]
    )
    xml = xml.replace("</bpmn:definitions>", "\n".join(diagram) + "\n</bpmn:definitions>")
    SOURCE.write_text(xml, encoding="utf-8")
    print(f"DI добавлен: {len(SHAPES)} фигур, {len(EDGES)} связей")


if __name__ == "__main__":
    main()
