#!/usr/bin/env bash
# Installs Ubuntu/Debian system dependencies required to link Blood's native
# Linux desktop UI (pkg/ui: Wayland/X11 + wgpu-native v29 Vulkan + HarfBuzz/FreeType)
# and ffmpeg for optional screen recording.
set -euo pipefail

echo "==> Installing system clang, Wayland/X11, text rendering headers, and ffmpeg..."
sudo apt-get update
sudo apt-get install -y \
  clang \
  libwayland-dev \
  libfreetype-dev \
  libharfbuzz-dev \
  libfontconfig-dev \
  libxkbcommon-dev \
  libxcb1-dev \
  libxcb-randr0-dev \
  libdbus-1-dev \
  mesa-vulkan-drivers \
  ffmpeg \
  curl unzip

WGPU_VER="v29.0.1.0"
WGPU_URL="https://github.com/gfx-rs/wgpu-native/releases/download/${WGPU_VER}/wgpu-linux-x86_64-release.zip"
if [ ! -f /usr/local/lib/libwgpu_native.so ] || [ ! -f /usr/local/include/webgpu/wgpu.h ]; then
  echo "==> Downloading wgpu-native ${WGPU_VER} into /usr/local..."
  TMP=$(mktemp -d)
  trap "rm -rf $TMP" EXIT
  curl -fL "${WGPU_URL}" -o "$TMP/wgpu.zip"
  unzip -q "$TMP/wgpu.zip" -d "$TMP/wgpu"
  sudo mkdir -p /usr/local/include/webgpu /usr/local/lib
  sudo cp -r "$TMP/wgpu/include/webgpu/"* /usr/local/include/webgpu/
  sudo cp "$TMP/wgpu/lib/libwgpu_native.so" /usr/local/lib/
  sudo ldconfig
fi

echo "==> Done! Build and launch the native GUI with:"
echo "    cd gui && blood build --release -o bloodtls-gui && ./bloodtls-gui"
