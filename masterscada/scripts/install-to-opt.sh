#!/usr/bin/env bash
# Установка/обновление MasterSCADA 4D DT 2.0 в /opt из .deb (Debian-пакет на Arch ставим вручную).
# Запускать от root (нужен доступ к /opt, /usr/share):
#
#   sudo scripts/install-to-opt.sh ~/Downloads/MS4D_DT_2.0_astralin-x64_2.0.4.39215.deb
#
# Каталог установки определяется по самому пакету:
#   2.0.3      → /opt/MasterSCADA 4D 2.0
#   2.0.4+     → /opt/MasterSCADA 4D DT 2.0
#
# После установки запуск: scripts/run-masterscada.sh
set -euo pipefail

DEB="${1:-}"
if [[ -z "$DEB" || ! -f "$DEB" ]]; then
  echo "Использование: sudo $0 /path/MasterSCADA4D_2.0.X_Install.deb" >&2
  exit 1
fi
if [[ $EUID -ne 0 ]]; then
  echo "Нужны права root. Запусти через sudo." >&2
  exit 1
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo ">> распаковка $DEB"
ar p "$DEB" data.tar.xz | tar -xJ -C "$TMP"

# В 2.0.4 вендор переименовал каталог: "MasterSCADA 4D DT 2.0" (в 2.0.3 было "MasterSCADA 4D 2.0").
SRC="$(find "$TMP/opt" -mindepth 1 -maxdepth 1 -type d -name 'MasterSCADA*' -print -quit)"
if [[ -z "$SRC" || ! -x "$SRC/MasterSCADA4D_2.0" ]]; then
  echo "В пакете не найден каталог opt/MasterSCADA*/MasterSCADA4D_2.0" >&2
  exit 1
fi
DEST="/opt/$(basename "$SRC")"

if pgrep -f -- "$DEST/MasterSCADA4D_2.0" >/dev/null 2>&1; then
  echo "Среда разработки запущена из $DEST — закрой её и повтори установку." >&2
  exit 1
fi

echo ">> установка в $DEST"
rm -rf "$DEST"
mkdir -p "$DEST"
cp -a "$SRC/." "$DEST/"

echo ">> .desktop и иконка"
# Свой .desktop: в пакетном Exec нет --no-sandbox (на Arch chrome-sandbox может быть не setuid),
# а --ozone-platform-hint=auto не ставим: в нативном Wayland ломается контекстное меню (см. run-masterscada.sh).
# По умолчанию — X11 через XWayland, как и в скрипте запуска.
cat > /usr/share/applications/MasterSCADA4D_2.0.desktop <<EOF
[Desktop Entry]
Type=Application
Version=1.0
Name=MasterSCADA 4D DT 2.0
GenericName=SCADA Development Environment
GenericName[ru]=Среда разработки АСУ ТП
Comment=MasterSCADA 4D DT 2.0 — среда разработки (Electron/.NET)
Comment[ru]=Среда разработки АСУ ТП MasterSCADA 4D DT 2.0
Exec="$DEST/MasterSCADA4D_2.0" --no-sandbox %U
Icon=MasterSCADA4D_2.0
Terminal=false
Categories=Development;Engineering;IDE;
Keywords=SCADA;АСУ ТП;MasterSCADA;ПЛК;HMI;OPC;
StartupWMClass=MasterSCADA 4D DT 2.0
StartupNotify=true
EOF
if [[ -f "$DEST/icon.png" ]]; then
  install -Dm644 "$DEST/icon.png" /usr/share/icons/hicolor/256x256/apps/MasterSCADA4D_2.0.png
  install -Dm644 "$DEST/icon.png" /usr/share/pixmaps/MasterSCADA4D_2.0.png
  gtk-update-icon-cache -f -t /usr/share/icons/hicolor 2>/dev/null || true
fi
update-desktop-database /usr/share/applications 2>/dev/null || true

# Песочница Chromium: либо setuid-root, либо запуск с --no-sandbox (наш .desktop и скрипт уже с флагом).
chown root:root "$DEST/chrome-sandbox" 2>/dev/null || true
chmod 4755 "$DEST/chrome-sandbox" 2>/dev/null || true

# Пустой каталог от старых запусков скрипта с путём 2.0.3 (не трогаем, если там что-то есть).
if [[ -d "/opt/MasterSCADA 4D 2.0" && -z "$(ls -A "/opt/MasterSCADA 4D 2.0" 2>/dev/null)" ]]; then
  rmdir "/opt/MasterSCADA 4D 2.0" 2>/dev/null || true
fi

echo ">> готово. Запуск:  $DEST/MasterSCADA4D_2.0 --no-sandbox"
echo ">> или скрипт:      $(cd "$(dirname "$0")" && pwd)/run-masterscada.sh"
echo ">> версия:         grep 'Start application' ~/.config/MPSSoft/MasterSCADA4D_DT_2.0/sys_log/\$(date +%Y_%m_%d).log | tail -1"
