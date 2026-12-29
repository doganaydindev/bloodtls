#!/bin/sh
# bloodtls one-line installer (Linux & macOS)
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/doganaydindev/bloodtls/main/install.sh | sh
#   curl -fsSL https://raw.githubusercontent.com/doganaydindev/bloodtls/main/install.sh | sh -s -- --uninstall
set -eu

REPO="${BLOODTLS_REPO:-doganaydindev/bloodtls}"
BIN_DIR="${BLOODTLS_BIN_DIR:-${XDG_BIN_HOME:-$HOME/.local/bin}}"
DATA_DIR="${BLOODTLS_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}}"
MAC_APPS_DIR="${BLOODTLS_APPS_DIR:-$HOME/Applications}"
UNINSTALL=0

for arg in "$@"; do
  case "$arg" in
    --uninstall|-u) UNINSTALL=1 ;;
    --help|-h)
      printf 'bloodtls installer\n\nUsage:\n  install.sh [--uninstall]\n\nEnv:\n  BLOODTLS_VERSION   Pin version (e.g. 0.1.0)\n  BLOODTLS_BIN_DIR   Binary directory (default: ~/.local/bin)\n  BLOODTLS_BASE_URL  Override release download base URL\n'
      exit 0
      ;;
  esac
done

if [ "${BLOODTLS_UNINSTALL:-0}" = "1" ]; then
  UNINSTALL=1
fi

say() { printf '%s\n' "$*"; }
err() { printf 'bloodtls: %s\n' "$*" >&2; exit 1; }

detect_os() {
  case "$(uname -s)" in
    Linux)  printf 'linux' ;;
    Darwin) printf 'darwin' ;;
    *)      err "Unsupported OS: $(uname -s). On Windows use install.ps1." ;;
  esac
}

detect_arch() {
  case "$(uname -m)" in
    x86_64|amd64)  printf 'x86_64' ;;
    aarch64|arm64) printf 'aarch64' ;;
    *)             err "Unsupported architecture: $(uname -m)" ;;
  esac
}

OS="$(detect_os)"
ARCH="$(detect_arch)"

if [ "$UNINSTALL" = "1" ]; then
  say "Removing bloodtls..."
  rm -f "$BIN_DIR/bloodtls" "$BIN_DIR/bloodtls-gui"
  if [ "$OS" = "linux" ]; then
    APPS_DIR="$DATA_DIR/applications"
    ICON_ROOT="$DATA_DIR/icons/hicolor"
    rm -f "$APPS_DIR/bloodtls.desktop" "$ICON_ROOT/scalable/apps/bloodtls.svg"
    for s in 48 64 128 256 512; do
      rm -f "$ICON_ROOT/${s}x${s}/apps/bloodtls.png"
    done
    command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$APPS_DIR" 2>/dev/null || true
    command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q -t "$ICON_ROOT" 2>/dev/null || true
  elif [ "$OS" = "darwin" ]; then
    rm -rf "$MAC_APPS_DIR/bloodtls.app"
  fi
  say "bloodtls removed."
  exit 0
fi

command -v curl >/dev/null 2>&1 || err "curl is required"
command -v tar >/dev/null 2>&1 || err "tar is required"

fetch_text() {
  curl -fsSL "$1"
}

fetch_file() {
  url="$1"
  out="$2"
  if [ -t 2 ]; then
    curl -fL --progress-bar "$url" -o "$out"
  else
    curl -fsSL "$url" -o "$out"
  fi
}

sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{print $1}'
  else
    err "sha256sum or shasum is required to verify download integrity"
  fi
}

VERSION="${BLOODTLS_VERSION:-}"
if [ -z "$VERSION" ]; then
  if [ -n "${BLOODTLS_BASE_URL:-}" ]; then
    VERSION="$(fetch_text "${BLOODTLS_BASE_URL%/}/latest.txt" 2>/dev/null | tr -d ' \r\n' || true)"
  fi
  if [ -z "$VERSION" ]; then
    API_URL="https://api.github.com/repos/$REPO/releases/latest"
    VERSION="$(fetch_text "$API_URL" | sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"v\{0,1\}\([^"]*\)".*/\1/p' | head -n 1)"
  fi
fi
VERSION="${VERSION#v}"
[ -n "$VERSION" ] || err "Could not determine latest bloodtls version. Set BLOODTLS_VERSION=0.1.0 and retry."

ASSET="bloodtls-v${VERSION}-${OS}-${ARCH}.tar.gz"
BASE_URL="${BLOODTLS_BASE_URL:-https://github.com/$REPO/releases/download/v${VERSION}}"
BASE_URL="${BASE_URL%/}"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

say "Getting bloodtls ${VERSION} (${OS}-${ARCH})..."
fetch_file "$BASE_URL/$ASSET" "$TMP_DIR/$ASSET"
fetch_file "$BASE_URL/checksums.txt" "$TMP_DIR/checksums.txt"

EXPECTED="$(awk -v f="$ASSET" '$2 == f || $2 == "*"f {print $1; exit}' "$TMP_DIR/checksums.txt")"
[ -n "$EXPECTED" ] || err "No checksum entry found for $ASSET in checksums.txt"
ACTUAL="$(sha256_file "$TMP_DIR/$ASSET")"
if [ "$ACTUAL" != "$EXPECTED" ]; then
  err "SHA-256 mismatch for $ASSET (expected $EXPECTED, got $ACTUAL)"
fi
say "Verified SHA-256."

mkdir -p "$TMP_DIR/extract"
tar -xzf "$TMP_DIR/$ASSET" -C "$TMP_DIR/extract"

ROOT="$TMP_DIR/extract"
if [ -d "$ROOT/bloodtls-v${VERSION}-${OS}-${ARCH}" ]; then
  ROOT="$ROOT/bloodtls-v${VERSION}-${OS}-${ARCH}"
fi

mkdir -p "$BIN_DIR"
[ -f "$ROOT/bloodtls" ] || err "Archive is missing bloodtls binary"
cp "$ROOT/bloodtls" "$BIN_DIR/bloodtls"
chmod 755 "$BIN_DIR/bloodtls"

HAS_GUI=0
if [ -f "$ROOT/bloodtls-gui" ]; then
  cp "$ROOT/bloodtls-gui" "$BIN_DIR/bloodtls-gui"
  chmod 755 "$BIN_DIR/bloodtls-gui"
  HAS_GUI=1
fi

if [ "$OS" = "linux" ] && [ "$HAS_GUI" = "1" ]; then
  APPS_DIR="$DATA_DIR/applications"
  ICON_ROOT="$DATA_DIR/icons/hicolor"
  mkdir -p "$APPS_DIR" "$ICON_ROOT/scalable/apps"
  for s in 48 64 128 256 512; do
    if [ -f "$ROOT/assets/icons/bloodtls-${s}.png" ]; then
      mkdir -p "$ICON_ROOT/${s}x${s}/apps"
      cp "$ROOT/assets/icons/bloodtls-${s}.png" "$ICON_ROOT/${s}x${s}/apps/bloodtls.png"
      chmod 644 "$ICON_ROOT/${s}x${s}/apps/bloodtls.png"
    fi
  done
  if [ -f "$ROOT/assets/icons/bloodtls.svg" ]; then
    cp "$ROOT/assets/icons/bloodtls.svg" "$ICON_ROOT/scalable/apps/bloodtls.svg"
    chmod 644 "$ICON_ROOT/scalable/apps/bloodtls.svg"
  fi
  if [ -f "$ROOT/assets/linux/bloodtls.desktop" ]; then
    cp "$ROOT/assets/linux/bloodtls.desktop" "$APPS_DIR/bloodtls.desktop"
    chmod 644 "$APPS_DIR/bloodtls.desktop"
  fi
  command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$APPS_DIR" 2>/dev/null || true
  command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q -t "$ICON_ROOT" 2>/dev/null || true
  say "bloodtls ${VERSION} is in the menu."
elif [ "$OS" = "darwin" ] && [ -d "$ROOT/bloodtls.app" ]; then
  mkdir -p "$MAC_APPS_DIR"
  rm -rf "$MAC_APPS_DIR/bloodtls.app"
  cp -R "$ROOT/bloodtls.app" "$MAC_APPS_DIR/bloodtls.app"
  say "bloodtls ${VERSION} is in ${MAC_APPS_DIR}."
else
  say "bloodtls ${VERSION} installed to ${BIN_DIR}."
fi

case ":${PATH:-}:" in
  *":$BIN_DIR:"*) ;;
  *)
    say ""
    say "Note: $BIN_DIR is not on your PATH. Add this to your shell profile:"
    say "  export PATH=\"$BIN_DIR:\$PATH\""
    ;;
esac

