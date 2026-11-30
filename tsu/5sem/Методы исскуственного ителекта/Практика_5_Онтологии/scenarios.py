"""Три сценария диагностики + визуализация графа знаний.

Запуск:  .venv/bin/python Практика_5_Онтологии/scenarios.py
"""
from __future__ import annotations

from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import networkx as nx

from ontology import KnowledgeGraph, describe

OUT = Path(__file__).parent / "outputs"
OUT.mkdir(exist_ok=True)

COLORS = {
    "Server": "#4C72B0",
    "CPU": "#55A868",
    "RAM": "#55A868",
    "PSU": "#55A868",
    "Disk": "#55A868",
    "Symptom": "#DD8452",
    "Fault": "#C44E52",
    "Action": "#8172B3",
    "Specialist": "#937860",
}
COLUMN = {
    "Server": 0,
    "CPU": 1,
    "RAM": 1,
    "PSU": 1,
    "Disk": 1,
    "Symptom": 2,
    "Fault": 3,
    "Action": 4,
    "Specialist": 5,
}


def scenario_overheat() -> KnowledgeGraph:
    """S1: перегрев CPU — срабатывают R1 и R4 (действие + специалист)."""
    kg = KnowledgeGraph()
    kg.add_entity("Server_Web-01", "Server")
    kg.add_entity("CPU_Intel_Xeon", "CPU", temperature=95)
    kg.add_entity("RAM_DDR4_16GB", "RAM", error_count=2)
    kg.add_entity("Disk_SSD_512", "Disk", error_count=1)
    for comp in ("CPU_Intel_Xeon", "RAM_DDR4_16GB", "Disk_SSD_512"):
        kg.add_relation("Server_Web-01", "hasComponent", comp)
    return kg


def scenario_ram() -> KnowledgeGraph:
    """S2: ошибки памяти — срабатывают R2 и R4."""
    kg = KnowledgeGraph()
    kg.add_entity("Server_DB-01", "Server")
    kg.add_entity("CPU_AMD_EPYC", "CPU", temperature=62)
    kg.add_entity("RAM_ECC_64GB", "RAM", error_count=14)
    kg.add_entity("Disk_NVMe_1TB", "Disk", error_count=2)
    for comp in ("CPU_AMD_EPYC", "RAM_ECC_64GB", "Disk_NVMe_1TB"):
        kg.add_relation("Server_DB-01", "hasComponent", comp)
    return kg


def scenario_normal() -> KnowledgeGraph:
    """S3: всё в норме — ни одно правило не срабатывает (отрицательный тест)."""
    kg = KnowledgeGraph()
    kg.add_entity("Server_File-01", "Server")
    kg.add_entity("CPU_Intel_i5", "CPU", temperature=55)
    kg.add_entity("RAM_DDR4_8GB", "RAM", error_count=0)
    kg.add_entity("Disk_HDD_2TB", "Disk", error_count=0)
    for comp in ("CPU_Intel_i5", "RAM_DDR4_8GB", "Disk_HDD_2TB"):
        kg.add_relation("Server_File-01", "hasComponent", comp)
    return kg


def scenario_two_faults() -> KnowledgeGraph:
    """S4: две неисправности сразу — дополнительно срабатывает R5 (эскалация)."""
    kg = KnowledgeGraph()
    kg.add_entity("Server_App-01", "Server")
    kg.add_entity("CPU_Intel_Xeon_2", "CPU", temperature=91)
    kg.add_entity("RAM_DDR4_32GB", "RAM", error_count=12)
    for comp in ("CPU_Intel_Xeon_2", "RAM_DDR4_32GB"):
        kg.add_relation("Server_App-01", "hasComponent", comp)
    return kg


SCENARIOS = {
    "S1. Перегрев CPU": (scenario_overheat, "Server_Web-01"),
    "S2. Ошибки памяти": (scenario_ram, "Server_DB-01"),
    "S3. Норма": (scenario_normal, "Server_File-01"),
    "S4. Две неисправности": (scenario_two_faults, "Server_App-01"),
}


def short_label(kg: KnowledgeGraph, node: str) -> str:
    """Короткая подпись узла: без префикса класса, с ключевыми данными."""
    cls = kg.types.get(node, "")
    base = node.split("_", 1)[1].replace("_", " ") if "_" in node else node
    values = kg.data.get(node, {})
    if cls == "CPU" and "temperature" in values:
        return f"{base}\n{values['temperature']} °C"
    if cls == "RAM" and "error_count" in values:
        return f"{base}\nошибок: {values['error_count']}"
    if cls == "Disk" and "error_count" in values:
        return f"{base}\nошибок: {values['error_count']}"
    if cls == "Symptom":
        return f"Симптом:\n{base}"
    if cls == "Fault":
        return f"Неисправность:\n{base}"
    if cls == "Action":
        return f"Действие:\n{base}"
    if cls == "Specialist":
        return f"Специалист:\n{base}"
    return base


def draw(kg: KnowledgeGraph, path: Path, title: str) -> None:
    """Рисует граф знаний: пружинная раскладка, короткие подписи, без подписей рёбер."""
    graph = nx.DiGraph()
    for src, rel, dst in kg.relations:
        graph.add_edge(src, dst)

    pos = nx.spring_layout(graph, k=2.2, iterations=200, seed=7)
    labels = {n: short_label(kg, n) for n in graph.nodes}
    colors = [COLORS.get(kg.types.get(n, ""), "#cccccc") for n in graph.nodes]
    sizes = [2600 if kg.types.get(n) == "Server" else 1900 for n in graph.nodes]

    plt.figure(figsize=(13, 7.5))
    nx.draw_networkx_nodes(graph, pos, node_color=colors, node_size=sizes,
                           alpha=0.92, edgecolors="white", linewidths=1.2)
    nx.draw_networkx_edges(graph, pos, arrows=True, arrowsize=16, width=1.2,
                           alpha=0.55, connectionstyle="arc3,rad=0.08")
    nx.draw_networkx_labels(graph, pos, labels=labels, font_size=8.5,
                            font_family="DejaVu Sans")
    plt.title(title, fontsize=12)
    plt.axis("off")
    plt.tight_layout()
    plt.savefig(path, dpi=160)
    plt.close()


def main() -> None:
    for name, (builder, server) in SCENARIOS.items():
        kg = builder()
        kg.infer()
        info = describe(kg, server)
        print("=" * 72)
        print(name)
        print("-" * 72)
        print(f"  компоненты:   {', '.join(info['components'])}")
        print(f"  симптомы:     {', '.join(info['symptoms']) or '—'}")
        print(f"  неисправности:{(' ' + ', '.join(info['faults'])) if info['faults'] else ' —'}")
        print(f"  действия:     {', '.join(info['actions']) or '—'}")
        print(f"  специалист:   {', '.join(info['specialists']) or '—'}")

    first = scenario_overheat()
    first.infer()
    draw(first, OUT / "graph_s1.png", "S1. Перегрев CPU — граф знаний и вывод")

    all_kg = KnowledgeGraph()
    for builder, _ in SCENARIOS.values():
        kg = builder()
        all_kg.types.update(kg.types)
        all_kg.data.update(kg.data)
        all_kg.relations |= kg.relations
    all_kg.infer()
    draw(all_kg, OUT / "graph_all.png", "Онтология «Диагностика серверов»: все сценарии")
    print("=" * 72)
    print(f"Графы сохранены: {OUT}/graph_s1.png, {OUT}/graph_all.png")


if __name__ == "__main__":
    main()
