"""Онтология «Диагностика серверов»: граф знаний и логический вывод.

Практика 5 (МИИ): вариант Б — граф знаний на NetworkX + функция вывода на Python.
Классы, свойства и правила повторяют онтологию из презентации практики:
Hardware → Server, Component → CPU/RAM/PSU/Disk; Diagnostic → Symptom, Fault;
плюс расширение из ДЗ — Action и Specialist.
"""
from __future__ import annotations

from dataclasses import dataclass, field


# ---------------------------------------------------------------- онтология
CLASS_TREE: dict[str, str | None] = {
    "Thing": None,
    "Hardware": "Thing",
    "Server": "Hardware",
    "Component": "Hardware",
    "CPU": "Component",
    "RAM": "Component",
    "PSU": "Component",
    "Disk": "Component",
    "Diagnostic": "Thing",
    "Symptom": "Diagnostic",
    "Fault": "Diagnostic",
    "Action": "Thing",
    "Specialist": "Thing",
}

OBJECT_PROPERTIES = {
    "hasComponent": ("Server", "Component"),
    "hasSymptom": ("Server", "Symptom"),
    "indicatesFault": ("Server", "Fault"),
    "requiresAction": ("Server", "Action"),
    "requiresSpecialist": ("Server", "Specialist"),
}

DATA_PROPERTIES = {
    "temperature": ("Component", int),
    "error_count": ("Component", int),
}


@dataclass
class KnowledgeGraph:
    """Граф знаний: индивиды (узлы), связи (рёбра) и данные (атрибуты узлов)."""

    types: dict[str, str] = field(default_factory=dict)
    data: dict[str, dict[str, int]] = field(default_factory=dict)
    relations: set[tuple[str, str, str]] = field(default_factory=set)
    log: list[str] = field(default_factory=list)

    # -- построение -----------------------------------------------------
    def add_entity(self, name: str, cls: str, **values: int) -> str:
        self.types[name] = cls
        self.data.setdefault(name, {}).update(values)
        return name

    def add_relation(self, src: str, rel: str, dst: str) -> bool:
        triple = (src, rel, dst)
        if triple in self.relations:
            return False
        self.relations.add(triple)
        return True

    # -- запросы --------------------------------------------------------
    def objects_of(self, cls: str) -> list[str]:
        return [n for n, t in self.types.items() if t == cls]

    def related(self, src: str, rel: str) -> list[str]:
        return [d for s, r, d in self.relations if s == src and r == rel]

    def has(self, src: str, rel: str, dst: str) -> bool:
        return (src, rel, dst) in self.relations

    # -- вывод ----------------------------------------------------------
    def infer(self) -> list[str]:
        """Применяет правила до неподвижной точки. Возвращает список новых фактов."""
        self.log.clear()
        changed = True
        while changed:
            before = len(self.relations) + len(self.types)
            for rule in RULES:
                rule(self)
            changed = len(self.relations) + len(self.types) > before
        return self.log


# ---------------------------------------------------------------- правила
def _ensure(kg: KnowledgeGraph, name: str, cls: str) -> str:
    if name not in kg.types:
        kg.add_entity(name, cls)
    return name


def _fact(kg: KnowledgeGraph, src: str, rel: str, dst: str) -> None:
    if kg.add_relation(src, rel, dst):
        kg.log.append(f"{src} —{rel}→ {dst}")


def rule_overheat_cpu(kg: KnowledgeGraph) -> None:
    """R1: CPU с температурой > 85 → симптом и неисправность «Перегрев CPU»."""
    for server in kg.objects_of("Server"):
        for comp in kg.related(server, "hasComponent"):
            if kg.types.get(comp) != "CPU":
                continue
            if kg.data.get(comp, {}).get("temperature", 0) <= 85:
                continue
            symptom = _ensure(kg, "Symptom_Перегрев_CPU", "Symptom")
            fault = _ensure(kg, "Fault_Перегрев_CPU", "Fault")
            _fact(kg, server, "hasSymptom", symptom)
            _fact(kg, server, "indicatesFault", fault)


def rule_high_temperature(kg: KnowledgeGraph) -> None:
    """R1b: 70 < t ≤ 85 → предупреждающий симптом «Повышенная температура»."""
    for server in kg.objects_of("Server"):
        for comp in kg.related(server, "hasComponent"):
            if kg.types.get(comp) != "CPU":
                continue
            temperature = kg.data.get(comp, {}).get("temperature", 0)
            if not 70 < temperature <= 85:
                continue
            symptom = _ensure(kg, "Symptom_Повышенная_температура", "Symptom")
            _fact(kg, server, "hasSymptom", symptom)


def rule_ram_errors(kg: KnowledgeGraph) -> None:
    """R2: RAM с error_count > 10 → симптом и неисправность «Ошибки памяти»."""
    for server in kg.objects_of("Server"):
        for comp in kg.related(server, "hasComponent"):
            if kg.types.get(comp) != "RAM":
                continue
            if kg.data.get(comp, {}).get("error_count", 0) <= 10:
                continue
            symptom = _ensure(kg, "Symptom_Ошибки_памяти", "Symptom")
            fault = _ensure(kg, "Fault_Неисправность_RAM", "Fault")
            _fact(kg, server, "hasSymptom", symptom)
            _fact(kg, server, "indicatesFault", fault)


def rule_disk_wear(kg: KnowledgeGraph) -> None:
    """R3: HDD/SSD с error_count > 5 → неисправность «Износ диска»."""
    for server in kg.objects_of("Server"):
        for comp in kg.related(server, "hasComponent"):
            if kg.types.get(comp) != "Disk":
                continue
            if kg.data.get(comp, {}).get("error_count", 0) <= 5:
                continue
            symptom = _ensure(kg, "Symptom_Ошибки_диска", "Symptom")
            fault = _ensure(kg, "Fault_Износ_диска", "Fault")
            _fact(kg, server, "hasSymptom", symptom)
            _fact(kg, server, "indicatesFault", fault)


def rule_actions(kg: KnowledgeGraph) -> None:
    """R4 (ДЗ): неисправность → действие и специалист."""
    mapping = {
        "Fault_Перегрев_CPU": ("Action_Очистка_системы_охлаждения", "Specialist_Сисадмин"),
        "Fault_Неисправность_RAM": ("Action_Замена_модуля_памяти", "Specialist_Сисадмин"),
        "Fault_Износ_диска": ("Action_Замена_диска", "Specialist_Сисадмин"),
    }
    for server in kg.objects_of("Server"):
        for fault in list(kg.related(server, "indicatesFault")):
            if fault not in mapping:
                continue
            action, specialist = mapping[fault]
            _ensure(kg, action, "Action")
            _ensure(kg, specialist, "Specialist")
            _fact(kg, server, "requiresAction", action)
            _fact(kg, server, "requiresSpecialist", specialist)


def rule_escalation(kg: KnowledgeGraph) -> None:
    """R5: две и более неисправности у сервера → вызов инженера."""
    for server in kg.objects_of("Server"):
        if len(kg.related(server, "indicatesFault")) >= 2:
            action = _ensure(kg, "Action_Вызов_инженера", "Action")
            _fact(kg, server, "requiresAction", action)


RULES = (
    rule_overheat_cpu,
    rule_high_temperature,
    rule_ram_errors,
    rule_disk_wear,
    rule_actions,
    rule_escalation,
)


# ---------------------------------------------------------------- утилиты
def describe(kg: KnowledgeGraph, server: str) -> dict[str, list[str]]:
    """Сводка по серверу для отчёта и проверок."""
    return {
        "components": sorted(kg.related(server, "hasComponent")),
        "symptoms": sorted(kg.related(server, "hasSymptom")),
        "faults": sorted(kg.related(server, "indicatesFault")),
        "actions": sorted(kg.related(server, "requiresAction")),
        "specialists": sorted(kg.related(server, "requiresSpecialist")),
    }
