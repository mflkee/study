#!/usr/bin/env bash
# Воспроизведение проверок metroLog «как в CI» — для защиты РКСП.
# Запуск: bash defense-checks.sh
set -euo pipefail

REPO="${METROLOG_REPO:-$HOME/projects/metroLog}"

if [ ! -d "$REPO/backend" ]; then
  echo "Не найден репозиторий: $REPO" >&2
  echo "Задай путь: METROLOG_REPO=/path/to/metroLog bash defense-checks.sh" >&2
  exit 1
fi

echo "== Репозиторий: $REPO =="

cd "$REPO/backend"
echo
echo "== 1/6. Backend: pytest =="
uv run pytest -q

echo
echo "== 2/6. Backend: coverage =="
uv run pytest -q --cov=app --cov-report=term-missing:skip-covered

echo
echo "== 3/6. Backend: ruff =="
uv run ruff check .

cd "$REPO/frontend"
echo
echo "== 4/6. Frontend: install (если нужно) =="
if [ ! -d node_modules ]; then
  npm ci
else
  echo "node_modules уже есть — пропускаем npm ci"
fi

echo
echo "== 5/6. Frontend: eslint =="
npm run lint

echo
echo "== 6/6. Frontend: vitest + UI guard =="
npm run test -- --run
npm run check:ui

echo
echo "Готово: все проверки прошли."
