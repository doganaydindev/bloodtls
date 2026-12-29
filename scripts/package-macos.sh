#!/usr/bin/env bash
# Creates a macOS bloodtls.app bundle from gui/bloodtls-gui and assets/icons/bloodtls.icns.
# Usage: scripts/package-macos.sh [OUT_APP] [VERSION]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT_APP="${1:-$ROOT/dist/bloodtls.app}"
VERSION="${2:-0.1.0}"

if [ ! -x "$ROOT/gui/bloodtls-gui" ]; then
  echo "gui/bloodtls-gui not found; build it first with: blood build bloodtls_gui.main --release --opt z --lto full -o gui/bloodtls-gui" >&2
  exit 1
fi

rm -rf "$OUT_APP"
mkdir -p "$OUT_APP/Contents/MacOS" "$OUT_APP/Contents/Resources"
cp "$ROOT/gui/bloodtls-gui" "$OUT_APP/Contents/MacOS/bloodtls-gui"
chmod 755 "$OUT_APP/Contents/MacOS/bloodtls-gui"
cp "$ROOT/assets/icons/bloodtls.icns" "$OUT_APP/Contents/Resources/bloodtls.icns"

cat > "$OUT_APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key>
  <string>bloodtls</string>
  <key>CFBundleDisplayName</key>
  <string>bloodtls</string>
  <key>CFBundleIdentifier</key>
  <string>dev.doganaydin.bloodtls</string>
  <key>CFBundleVersion</key>
  <string>${VERSION}</string>
  <key>CFBundleShortVersionString</key>
  <string>${VERSION}</string>
  <key>CFBundleExecutable</key>
  <string>bloodtls-gui</string>
  <key>CFBundleIconFile</key>
  <string>bloodtls</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
EOF

echo "Packaged $OUT_APP"

