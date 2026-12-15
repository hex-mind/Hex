#!/bin/sh
# Install a HEX desktop shortcut. OpenCode starts in the background (no terminal).
#   curl -fsSL https://hex-mind.github.io/install-desktop.sh | sh
#   curl -fsSL http://localhost:5173/install-desktop.sh | HEX_ORIGIN=http://localhost:5173 sh
set -eu

HEX_ASSETS="${HEX_ASSETS:-}"
DESKTOP="${HEX_DESKTOP:-${HOME}/Desktop}"

reachable() {
  curl -fsSL --connect-timeout 2 --max-time 5 -o /dev/null "$1"
}

resolve_origin() {
  if [ -n "${HEX_ORIGIN:-}" ]; then
    HEX_ORIGIN="${HEX_ORIGIN%/}"
    return
  fi
  for candidate in https://hex-mind.github.io http://localhost:5173 http://127.0.0.1:5173; do
    if reachable "${candidate}/favicon.png"; then
      HEX_ORIGIN=$candidate
      return
    fi
  done
  echo "Could not reach HEX. If Vite is running, use:" >&2
  echo "  curl -fsSL http://localhost:5173/install-desktop.sh | HEX_ORIGIN=http://localhost:5173 sh" >&2
  exit 1
}

resolve_origin
CORS_ORIGIN="$HEX_ORIGIN"
HEX_URL="${HEX_ORIGIN}/?server=http://localhost:4096"
OPENCODE_ARGS="serve --hostname 127.0.0.1 --port 4096 --cors ${CORS_ORIGIN}"
echo "Using HEX at ${HEX_ORIGIN}"

fetch() {
  dest=$1
  name=$2
  if [ -n "$HEX_ASSETS" ]; then
    cp "${HEX_ASSETS}/${name}" "$dest"
    return
  fi
  curl -fsSL "${HEX_ORIGIN}/${name}" -o "$dest"
}

port_ready() {
  python3 -c 'import socket; s=socket.create_connection(("127.0.0.1",4096),1); s.close()' 2>/dev/null
}

write_launch_script() {
  path=$1
  cat >"$path" <<EOF
#!/bin/sh
set -eu
if ! python3 -c 'import socket; s=socket.create_connection(("127.0.0.1",4096),1); s.close()' 2>/dev/null; then
  if ! command -v opencode >/dev/null 2>&1; then
    echo "OpenCode was not found. Install it and put opencode on PATH." >&2
    exit 1
  fi
  nohup opencode ${OPENCODE_ARGS} >/tmp/hex-opencode.log 2>&1 &
  i=0
  while [ "\$i" -lt 30 ]; do
    python3 -c 'import socket; s=socket.create_connection(("127.0.0.1",4096),1); s.close()' 2>/dev/null && break
    i=\$((i + 1))
    sleep 1
  done
fi
if command -v open >/dev/null 2>&1; then
  open "${HEX_URL}"
elif command -v xdg-open >/dev/null 2>&1; then
  xdg-open "${HEX_URL}"
fi
EOF
  chmod +x "$path"
}

install_macos() {
  if ! command -v swiftc >/dev/null 2>&1; then
    echo "HEX desktop app needs the Apple Command Line Tools to compile." >&2
    echo "  xcode-select --install" >&2
    exit 1
  fi
  mkdir -p "$DESKTOP"
  app="${DESKTOP}/HEX.app"
  rm -rf "$app"
  mkdir -p "${app}/Contents/MacOS" "${app}/Contents/Resources"

  tmp=$(mktemp -d)
  fetch "${tmp}/HEX.swift" HEX.swift
  fetch "${tmp}/favicon.png" favicon.png
  swiftc -O -o "${app}/Contents/MacOS/HEX" "${tmp}/HEX.swift" -framework Cocoa -framework WebKit

  iconset="${tmp}/hex.iconset"
  mkdir -p "$iconset"
  for size in 16 32 128 256 512; do
    sips -z "$size" "$size" "${tmp}/favicon.png" --out "${iconset}/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z "$double" "$double" "${tmp}/favicon.png" --out "${iconset}/icon_${size}x${size}@2x.png" >/dev/null
  done
  iconutil -c icns "$iconset" -o "${app}/Contents/Resources/AppIcon.icns"

  cat >"${app}/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key>
  <string>HEX</string>
  <key>CFBundleDisplayName</key>
  <string>HEX</string>
  <key>CFBundleIdentifier</key>
  <string>io.github.hex-mind</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>CFBundleExecutable</key>
  <string>HEX</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>LSMinimumSystemVersion</key>
  <string>12.0</string>
  <key>HEXURL</key>
  <string>${HEX_URL}</string>
  <key>HEXCORS</key>
  <string>${CORS_ORIGIN}</string>
  <key>NSAppTransportSecurity</key>
  <dict>
    <key>NSAllowsArbitraryLoads</key>
    <true/>
    <key>NSAllowsLocalNetworking</key>
    <true/>
  </dict>
</dict>
</plist>
PLIST

  if command -v codesign >/dev/null 2>&1; then
    codesign --force --deep --sign - "$app" >/dev/null 2>&1 || true
  fi
  touch "$app"
  rm -rf "$tmp"
  echo "Installed ${app}"
  echo "Double-click it for a native HEX window (OpenCode starts in the background)."
}

install_linux() {
  mkdir -p "$DESKTOP" "${HOME}/.local/share/hex" "${HOME}/.local/share/applications"
  fetch "${HOME}/.local/share/hex/favicon.png" favicon.png
  write_launch_script "${HOME}/.local/share/hex/hex-launch.sh"
  desktop="${DESKTOP}/HEX.desktop"
  cat >"$desktop" <<EOF
[Desktop Entry]
Type=Application
Name=HEX
Comment=HEX for OpenCode
Exec=${HOME}/.local/share/hex/hex-launch.sh
Icon=${HOME}/.local/share/hex/favicon.png
Terminal=false
Categories=Development;
EOF
  chmod +x "$desktop"
  cp "$desktop" "${HOME}/.local/share/applications/hex.desktop"
  echo "Installed ${desktop}"
}

os=$(uname -s)
case "$os" in
Darwin) install_macos ;;
Linux) install_linux ;;
*)
  echo "Use PowerShell on Windows: irm ${HEX_ORIGIN}/install-desktop.ps1 | iex" >&2
  exit 1
  ;;
esac
