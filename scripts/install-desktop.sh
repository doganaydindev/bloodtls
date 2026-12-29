#!/usr/bin/env bash
# Installs the bloodtls desktop UI for the current user on Linux:
#   binary  -> ~/.local/bin/bloodtls-gui
#   icons   -> ~/.local/share/icons/hicolor/{48,64,128,256,512}x.../apps/bloodtls.png (+ scalable SVG)
#   launcher-> ~/.local/share/applications/bloodtls.desktop
# Usage: scripts/install-desktop.sh [--uninstall]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BIN_DIR="${XDG_BIN_HOME:-$HOME/.local/bin}"
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
APPS_DIR="$DATA_DIR/applications"
ICON_ROOT="$DATA_DIR/icons/hicolor"
SIZES="48 64 128 256 512"

if [ "$(uname -s)" != "Linux" ]; then
  echo "install-desktop.sh is for Linux desktop integration. On macOS use scripts/package-macos.sh." >&2
  exit 1
fi

if [ "${1:-}" = "--uninstall" ]; then
  rm -f "$BIN_DIR/bloodtls-gui" "$APPS_DIR/bloodtls.desktop" "$ICON_ROOT/scalable/apps/bloodtls.svg"
  for s in $SIZES; do rm -f "$ICON_ROOT/${s}x${s}/apps/bloodtls.png"; done
  command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$APPS_DIR" || true
  command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q -t "$ICON_ROOT" || true
  echo "bloodtls desktop integration removed."
  exit 0
fi

if [ ! -x "$ROOT/gui/bloodtls-gui" ]; then
  echo "gui/bloodtls-gui not found; building release binary..."
  (cd "$ROOT" && "${BLOOD:-$HOME/.blood/bin/blood}" build bloodtls_gui.main --release --opt z --lto full -o gui/bloodtls-gui && strip --strip-all gui/bloodtls-gui || true)
fi

mkdir -p "$BIN_DIR" "$APPS_DIR" "$ICON_ROOT/scalable/apps"
install -m 755 "$ROOT/gui/bloodtls-gui" "$BIN_DIR/bloodtls-gui"
for s in $SIZES; do
  mkdir -p "$ICON_ROOT/${s}x${s}/apps"
  install -m 644 "$ROOT/assets/icons/bloodtls-${s}.png" "$ICON_ROOT/${s}x${s}/apps/bloodtls.png"
done
install -m 644 "$ROOT/assets/icons/bloodtls.svg" "$ICON_ROOT/scalable/apps/bloodtls.svg"
install -m 644 "$ROOT/assets/linux/bloodtls.desktop" "$APPS_DIR/bloodtls.desktop"

command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$APPS_DIR" || true
command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q -t "$ICON_ROOT" || true

echo "Installed bloodtls-gui to $BIN_DIR, icons to $ICON_ROOT, launcher to $APPS_DIR/bloodtls.desktop"
case ":$PATH:" in
  *":$BIN_DIR:"*) ;;
  *) echo "Note: $BIN_DIR is not on PATH; the app grid launcher still works." ;;
esac
