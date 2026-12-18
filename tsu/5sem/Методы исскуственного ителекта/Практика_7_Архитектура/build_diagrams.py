#!/usr/bin/env python3
"""Сборка архитектурной диаграммы (Graphviz) для практики 7."""
from __future__ import annotations

import shutil
import subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent
DOT = HERE / "architecture.dot"
PNG = HERE / "architecture.png"

DOT_SOURCE = r'''digraph architecture {
  graph [rankdir=TB, fontname="DejaVu Sans", fontsize=10, pad=0.25, nodesep=0.25,
         ranksep=0.32, bgcolor="white", compound=true];
  node [shape=box, style="rounded,filled", fontname="DejaVu Sans", fontsize=8.5,
        color="#3b3b3b", fillcolor="#ffffff", margin="0.10,0.07"];
  edge [fontname="DejaVu Sans", fontsize=8, color="#555555", arrowsize=0.65,
        penwidth=1.1];

  subgraph cluster_data {
    label="1. DATA LAYER: источники, ETL, хранилище";
    fontname="DejaVu Sans"; fontsize=10; fontcolor="#1f4e79";
    color="#4C78A8"; style="rounded,filled"; fillcolor="#EEF4FB";
    crm  [label="1С:CRM\nконтракты, отрасль, сегмент,\nметка оттока (REST/OData, раз в час)"];
    bill [label="Биллинг\nплатежи, долг, баланс,\nтариф (Kafka + CSV, раз в сутки)"];
    help [label="Helpdesk\nобращения, темы, время\nрешения (REST, раз в час)"];
    tele [label="Телеметрия ЛК/API\nлогины, активность,\nвызовы API (Kafka, real-time)"];
    etl  [label="ETL: Apache Airflow\nвалидация: Great Expectations\nпсевдонимизация client_id", fillcolor="#fff2cc"];
    dwh  [label="DWH: Postgres Pro 16\nвитрина признаков и скоров\nаудит и история", fillcolor="#fff2cc"];
    minio [label="MinIO\nсырые выгрузки,\nартефакты моделей", fillcolor="#fff2cc"];
    {rank=same; crm; bill; help; tele;}
    {rank=same; etl; minio;}
    {rank=same; dwh;}
    crm -> etl; bill -> etl; help -> etl; tele -> etl;
    etl -> dwh [label="clean data"];
    etl -> minio [style=dashed, label="raw files"];
  }

  subgraph cluster_model {
    label="2. MODEL LAYER: обучение, реестр, инференс";
    fontname="DejaVu Sans"; fontsize=10; fontcolor="#2e6b2e";
    color="#59A14F"; style="rounded,filled"; fillcolor="#F0F7EE";
    train [label="Обучение CatBoost\nPython 3.12, scikit-learn, pandas\nSHAP, подбор порога", fillcolor="#d9ead3"];
    mlflow [label="MLflow\nэксперименты, метрики,\nреестр версий моделей", fillcolor="#d9ead3"];
    scoring [label="Инференс FastAPI\nbatch-скоринг ночью +\nonline-скоринг по запросу", fillcolor="#d9ead3"];
    drift [label="Evidently AI + Prometheus\nдрейф признаков, качество,\nалерты", fillcolor="#d9ead3"];
    {rank=same; train; mlflow;}
    {rank=same; scoring; drift;}
    train -> mlflow [label="model artifact"];
    mlflow -> scoring [label="versioned model"];
    scoring -> drift [style=dashed, label="scores / metrics"];
  }

  subgraph cluster_integration {
    label="3. INTEGRATION LAYER: API, события, CRM";
    fontname="DejaVu Sans"; fontsize=10; fontcolor="#7a4a00";
    color="#F28E2B"; style="rounded,filled"; fillcolor="#FDF4E8";
    api [label="REST API\nPOST /score, GET /health\nJWT / mTLS, аудит", fillcolor="#fce5cd"];
    kafka [label="Apache Kafka\nсобытия биллинга\nи телеметрии", fillcolor="#fce5cd"];
    adapter [label="Адаптер 1С:CRM\nREST / OData\nзапись скора в карточку", fillcolor="#fce5cd"];
    {rank=same; api; kafka; adapter;}
    api -> adapter [label="score"];
    kafka -> scoring [style=dashed, label="events"];
  }

  subgraph cluster_presentation {
    label="4. PRESENTATION LAYER: интерфейсы пользователей";
    fontname="DejaVu Sans"; fontsize=10; fontcolor="#7a2e5a";
    color="#B07AA1"; style="rounded,filled"; fillcolor="#F8EFF5";
    crm_card [label="Карточка клиента в 1С:CRM\nскор, топ-факторы SHAP,\nрекомендованное действие", fillcolor="#e9d5e6"];
    worklist [label="Рабочий список удержания\nклиенты группы риска\nдля менеджера", fillcolor="#e9d5e6"];
    dashboard [label="Дашборд Grafana\nкачество модели, дрейф,\nохват и эффект удержания", fillcolor="#e9d5e6"];
    {rank=same; crm_card; worklist; dashboard;}
    adapter -> crm_card;
    adapter -> worklist;
    drift -> dashboard [style=dashed, label="drift / quality"];
  }

  dwh -> train [label="features (monthly)", ltail=cluster_data, lhead=cluster_model];
  dwh -> scoring [label="online features", ltail=cluster_data, lhead=cluster_model, style=dashed];
  scoring -> api [label="score", ltail=cluster_model, lhead=cluster_integration];
}
'''


def main() -> None:
    DOT.write_text(DOT_SOURCE, encoding="utf-8")
    dot = shutil.which("dot")
    if not dot:
        raise SystemExit("graphviz dot не найден")
    subprocess.run([dot, "-Tpng", "-Gdpi=170", str(DOT), "-o", str(PNG)], check=True)
    print(f"dot: {DOT}")
    print(f"png: {PNG}")


if __name__ == "__main__":
    main()
