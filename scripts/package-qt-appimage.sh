#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_VERSION="${APP_VERSION:-$(awk -F'"' '/^version *= *"/ {print $2; exit}' "$ROOT_DIR/crates/ghostty-qt/Cargo.toml")}"
if [[ -z "$APP_VERSION" ]]; then
  echo "[error] No se pudo leer APP_VERSION desde crates/ghostty-qt/Cargo.toml" >&2
  exit 1
fi
APPDIR="$ROOT_DIR/target/release/bundle/appimage/GhosttyLauncher-Qt.AppDir"
OUT_DIR="$ROOT_DIR/target/release/bundle/appimage"
OUT_APPIMAGE="$OUT_DIR/GhosttyLauncher-Qt_${APP_VERSION}_amd64.AppImage"
BIN_SRC="$ROOT_DIR/target/release/ghostty-qt"

LINUXDEPLOY="${LINUXDEPLOY_BIN:-$HOME/.cache/tauri/linuxdeploy-07333c6-x86_64.AppImage}"
APPIMAGE_PLUGIN="${APPIMAGE_PLUGIN_BIN:-$HOME/.cache/tauri/linuxdeploy-plugin-appimage.AppImage}"

if [[ ! -x "$BIN_SRC" ]]; then
  echo "[error] Binario no encontrado en $BIN_SRC. Ejecuta primero: cargo build -p ghostty-qt --release" >&2
  exit 1
fi
if [[ ! -x "$LINUXDEPLOY" ]] || [[ ! -x "$APPIMAGE_PLUGIN" ]]; then
  echo "[error] Faltan herramientas linuxdeploy en ~/.cache/tauri/" >&2
  exit 1
fi

QMAKE_BIN="$(command -v qmake6 || command -v qmake)"
QT_LIBS="$("$QMAKE_BIN" -query QT_INSTALL_LIBS)"
QT_PLUGINS="$("$QMAKE_BIN" -query QT_INSTALL_PLUGINS)"
QT_QML="$("$QMAKE_BIN" -query QT_INSTALL_QML)"

rm -rf "$APPDIR"
mkdir -p "$APPDIR/usr/bin" "$APPDIR/usr/lib" "$APPDIR/usr/plugins" "$APPDIR/usr/qml" "$OUT_DIR"

cp "$BIN_SRC" "$APPDIR/usr/bin/ghostty-qt"
chmod +x "$APPDIR/usr/bin/ghostty-qt"

# qt.conf garantiza que Qt6 resuelva únicamente los plugins y QML del AppImage (aislado de Qt del host en Fedora/Arch)
cat > "$APPDIR/usr/bin/qt.conf" <<'EOF'
[Paths]
Prefix = ..
Plugins = plugins
QmlImports = qml
EOF

# Plugins Qt6 esenciales (Wayland + X11 + offscreen + formatos de imagen + TLS + IME)
for subdir in \
  platforms \
  wayland-shell-integration \
  wayland-graphics-integration-client \
  wayland-decoration-client \
  xcbglintegrations \
  imageformats \
  iconengines \
  tls \
  platforminputcontexts
do
  if [[ -d "$QT_PLUGINS/$subdir" ]]; then
    cp -r "$QT_PLUGINS/$subdir" "$APPDIR/usr/plugins/"
  fi
done

# Soporte WebP para iconos de Modrinth
EXTRA_WEBP_DIR="$ROOT_DIR/target/qt6-extra-plugins/usr/lib/x86_64-linux-gnu/qt6/plugins/imageformats"
if [[ -f "$EXTRA_WEBP_DIR/libqwebp.so" ]]; then
  cp -f "$EXTRA_WEBP_DIR/libqwebp.so" "$APPDIR/usr/plugins/imageformats/"
fi

# Recortar backends de plataforma innecesarios dentro de platforms/ manteniendo Wayland, X11, offscreen y minimal
find "$APPDIR/usr/plugins/platforms" -type f -name '*.so' \
  ! -name 'libqwayland-generic.so' \
  ! -name 'libqwayland-egl.so' \
  ! -name 'libqxcb.so' \
  ! -name 'libqoffscreen.so' \
  ! -name 'libqminimal.so' \
  -delete

# Módulos QML usados por Ghostty Launcher
for qmlmod in QtQml QtQuick QtCore; do
  if [[ -d "$QT_QML/$qmlmod" ]]; then
    mkdir -p "$APPDIR/usr/qml/$(dirname "$qmlmod")"
    cp -r "$QT_QML/$qmlmod" "$APPDIR/usr/qml/$(dirname "$qmlmod")/"
  fi
done
rm -rf "$APPDIR/usr/qml/QtQuick/tooling" "$APPDIR/usr/qml/QtQuick/Particles" "$APPDIR/usr/qml/QtQuick/Scene2D" "$APPDIR/usr/qml/QtQuick/Scene3D"

DESKTOP_FILE="$OUT_DIR/ghostty-launcher-qt.desktop"
cat > "$DESKTOP_FILE" <<'EOF'
[Desktop Entry]
Type=Application
Name=Ghostty Launcher (Qt6)
Comment=Native Qt6 QML Minecraft & Horizon Launcher
Exec=ghostty-qt
Icon=ghostty-launcher-qt
Categories=Game;
Terminal=false
EOF

APPRUN_CUSTOM="$OUT_DIR/AppRun.qt"
cat > "$APPRUN_CUSTOM" <<'EOF'
#!/usr/bin/env sh
set -eu
HERE="$(dirname "$(readlink -f "$0")")"
export LD_LIBRARY_PATH="$HERE/usr/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export QT_PLUGIN_PATH="$HERE/usr/plugins"
export QML2_IMPORT_PATH="$HERE/usr/qml"
export QML_IMPORT_PATH="$HERE/usr/qml"
export QT_QPA_PLATFORM="${QT_QPA_PLATFORM:-wayland;xcb}"
exec "$HERE/usr/bin/ghostty-qt" "$@"
EOF
chmod +x "$APPRUN_CUSTOM"

# Desplegar dependencias transitivas de TODOS los plugins y módulos QML recursivamente
DEPLOY_ARGS=()
while IFS= read -r -d '' so; do
  DEPLOY_ARGS+=(--deploy-deps-only="$so")
done < <(find "$APPDIR/usr/plugins" "$APPDIR/usr/qml" -type f -name '*.so' -print0)

LD_LIBRARY_PATH="${QT_LIBS}:/usr/lib/x86_64-linux-gnu:/lib/x86_64-linux-gnu" \
"$LINUXDEPLOY" --appimage-extract-and-run \
  --appdir "$APPDIR" \
  -e "$APPDIR/usr/bin/ghostty-qt" \
  -d "$DESKTOP_FILE" \
  -i "$ROOT_DIR/crates/ghostty-qt/assets/icons/appimage.png" \
  --icon-filename="ghostty-launcher-qt" \
  "${DEPLOY_ARGS[@]}" \
  --custom-apprun="$APPRUN_CUSTOM"

rm -f "$DESKTOP_FILE" "$APPRUN_CUSTOM"

ARCH=x86_64 "$APPIMAGE_PLUGIN" --appimage-extract-and-run --appdir "$APPDIR"
GENERATED="$(ls -t "$ROOT_DIR"/*.AppImage "$OUT_DIR"/*.AppImage 2>/dev/null | head -n 1 || true)"
if [[ -n "$GENERATED" ]] && [[ "$GENERATED" != "$OUT_APPIMAGE" ]]; then
  mv -f "$GENERATED" "$OUT_APPIMAGE"
fi

chmod +x "$OUT_APPIMAGE"
ls -lh "$OUT_APPIMAGE"
