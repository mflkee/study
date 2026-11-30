"""Тесты логического вывода онтологии «Диагностика серверов»."""
from __future__ import annotations

import pytest

from ontology import KnowledgeGraph, describe
from scenarios import (
    scenario_normal,
    scenario_overheat,
    scenario_ram,
    scenario_two_faults,
)


def test_overheat_cpu_chain():
    """S1: перегрев CPU даёт симптом, неисправность, действие и специалиста."""
    kg = scenario_overheat()
    kg.infer()
    info = describe(kg, "Server_Web-01")
    assert "Symptom_Перегрев_CPU" in info["symptoms"]
    assert "Fault_Перегрев_CPU" in info["faults"]
    assert "Action_Очистка_системы_охлаждения" in info["actions"]
    assert info["specialists"] == ["Specialist_Сисадмин"]


def test_ram_errors_chain():
    """S2: ошибки памяти дают свою неисправность и замену модуля."""
    kg = scenario_ram()
    kg.infer()
    info = describe(kg, "Server_DB-01")
    assert "Fault_Неисправность_RAM" in info["faults"]
    assert "Action_Замена_модуля_памяти" in info["actions"]
    assert "Fault_Перегрев_CPU" not in info["faults"]


def test_normal_server_has_no_faults():
    """S3: при нормальных показателях правил не срабатывает ни одно."""
    kg = scenario_normal()
    kg.infer()
    info = describe(kg, "Server_File-01")
    assert info["symptoms"] == []
    assert info["faults"] == []
    assert info["actions"] == []


def test_two_faults_escalate():
    """S4: две неисправности добавляют вызов инженера."""
    kg = scenario_two_faults()
    kg.infer()
    info = describe(kg, "Server_App-01")
    assert len(info["faults"]) == 2
    assert "Action_Вызов_инженера" in info["actions"]


@pytest.mark.parametrize(
    ("temperature", "expected"),
    [(84, False), (85, False), (86, True), (95, True)],
)
def test_overheat_threshold(temperature: int, expected: bool):
    """Граница правила: строго больше 85 °C."""
    kg = KnowledgeGraph()
    kg.add_entity("Server_S", "Server")
    kg.add_entity("CPU_C", "CPU", temperature=temperature)
    kg.add_relation("Server_S", "hasComponent", "CPU_C")
    kg.infer()
    has_fault = ("Server_S", "indicatesFault", "Fault_Перегрев_CPU") in kg.relations
    assert has_fault is expected


def test_warning_zone_gives_symptom_only():
    """70–85 °C: только предупреждающий симптом, без неисправности."""
    kg = KnowledgeGraph()
    kg.add_entity("Server_S", "Server")
    kg.add_entity("CPU_C", "CPU", temperature=78)
    kg.add_relation("Server_S", "hasComponent", "CPU_C")
    kg.infer()
    assert ("Server_S", "hasSymptom", "Symptom_Повышенная_температура") in kg.relations
    assert not any(rel == "indicatesFault" for _, rel, _ in kg.relations)


def test_inference_is_idempotent():
    """Повторный вывод не добавляет новых фактов (неподвижная точка)."""
    kg = scenario_two_faults()
    kg.infer()
    first = set(kg.relations)
    kg.infer()
    assert set(kg.relations) == first


def test_rules_do_not_fire_without_components():
    """Сервер без компонентов не диагностируется, но и не падает."""
    kg = KnowledgeGraph()
    kg.add_entity("Server_Empty", "Server")
    kg.infer()
    info = describe(kg, "Server_Empty")
    assert info["components"] == []
    assert info["faults"] == []
