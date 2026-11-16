#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

echo "[1/5] Compilando ghostty-qt en modo release..."
cargo build -p ghostty-qt --release

APPDIR="$ROOT_DIR/target/release/bundle/qt-appdir/GhosttyLauncher-Qt.AppDir"
OUT_DIR="$ROOT_DIR/target/release/bundle/appimage"
OUT_APPIMAGE="$OUT_DIR/GhosttyLauncher-Qt_0.1.2_amd64.AppImage"

rm -rf "$APPDIR"
mkdir -p "$APPDIR/usr/bin" "$APPDIR/usr/lib" "$APPDIR/usr/plugins" "$APPDIR/usr/qml" "$APPDIR/usr/share/applications" "$APPDIR/usr/share/icons/hicolor/256x256/apps" "$OUT_DIR"

cp "$ROOT_DIR/target/release/ghostty-qt" "$APPDIR/usr/bin/ghostty-qt"
strip --strip-unneeded "$APPDIR/usr/bin/ghostty-qt" || true

cp "$ROOT_DIR/src-tauri/icons/128x128@2x.png" "$APPDIR/ghostty-qt.png"
cp "$ROOT_DIR/src-tauri/icons/128x128@2x.png" "$APPDIR/usr/share/icons/hicolor/256x256/apps/ghostty-qt.png"

cat > "$APPDIR/ghostty-qt.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Ghostty Launcher (Qt6)
Comment=Native Rust + Qt6 QML Minecraft Launcher
Exec=ghostty-qt
Icon=ghostty-qt
Categories=Game;
Terminal=false
EOF
cp "$APPDIR/ghostty-qt.desktop" "$APPDIR/usr/share/applications/ghostty-qt.desktop"

echo "[2/5] Copiando plugins Qt6 (Wayland, XCB, EGL, TLS, ImageFormats incl. WebP) y módulos QML..."
QT_PLUGINS_SRC="/usr/lib/x86_64-linux-gnu/qt6/plugins"
QT_QML_SRC="/usr/lib/x86_64-linux-gnu/qt6/qml"

for pdir in platforms wayland-decoration-client wayland-graphics-integration-client wayland-shell-integration xcbglintegrations imageformats iconengines egldeviceintegrations tls; do
    if [ -d "$QT_PLUGINS_SRC/$pdir" ]; then
        cp -r "$QT_PLUGINS_SRC/$pdir" "$APPDIR/usr/plugins/"
    fi
done

EXTRA_WEBP_DIR="$ROOT_DIR/target/qt6-extra-plugins/usr/lib/x86_64-linux-gnu/qt6/plugins/imageformats"
if [ ! -f "$EXTRA_WEBP_DIR/libqwebp.so" ]; then
    mkdir -p "$ROOT_DIR/target/qt6-extra-plugins"
    (
        cd "$ROOT_DIR/target/qt6-extra-plugins"
        apt-get download qt6-image-formats-plugins >/dev/null 2>&1 || true
        for deb in qt6-image-formats-plugins*.deb; do
            [ -f "$deb" ] && dpkg-deb -x "$deb" .
        done
    )
fi
if [ -f "$EXTRA_WEBP_DIR/libqwebp.so" ]; then
    mkdir -p "$APPDIR/usr/plugins/imageformats"
    cp -f "$EXTRA_WEBP_DIR/libqwebp.so" "$APPDIR/usr/plugins/imageformats/"
fi

for qml_mod in QtQuick QtQml QtCore; do
    if [ -d "$QT_QML_SRC/$qml_mod" ]; then
        cp -r "$QT_QML_SRC/$qml_mod" "$APPDIR/usr/qml/"
    fi
done

LINUXDEPLOY_BIN="$(ls "$HOME/.cache/tauri/linuxdeploy-"*x86_64.AppImage | head -n 1)"
LINUXDEPLOY_APPIMAGE_PLUGIN="$HOME/.cache/tauri/linuxdeploy-plugin-appimage.AppImage"

echo "[3/5] Empaquetando librerías compartidas con linuxdeploy (binario + todos los plugins Wayland/XCB + QML)..."
DEPLOY_ARGS=()
while IFS= read -r -d '' sofile; do
    DEPLOY_ARGS+=(--deploy-deps-only="$sofile")
done < <(find "$APPDIR/usr/plugins" "$APPDIR/usr/qml" -name "*.so" -type f -print0)

ARCH=x86_64 "$LINUXDEPLOY_BIN" --appimage-extract-and-run \
    --appdir="$APPDIR" \
    --executable="$APPDIR/usr/bin/ghostty-qt" \
    --desktop-file="$APPDIR/usr/share/applications/ghostty-qt.desktop" \
    --icon-file="$APPDIR/usr/share/icons/hicolor/256x256/apps/ghostty-qt.png" \
    "${DEPLOY_ARGS[@]}"

for extra_lib in \
    /usr/lib/x86_64-linux-gnu/libxcb-cursor.so.0* \
    /usr/lib/x86_64-linux-gnu/libxcb-icccm.so.4* \
    /usr/lib/x86_64-linux-gnu/libxcb-image.so.0* \
    /usr/lib/x86_64-linux-gnu/libxcb-keysyms.so.1* \
    /usr/lib/x86_64-linux-gnu/libxcb-randr.so.0* \
    /usr/lib/x86_64-linux-gnu/libxcb-render-util.so.0* \
    /usr/lib/x86_64-linux-gnu/libxcb-shape.so.0* \
    /usr/lib/x86_64-linux-gnu/libxcb-sync.so.1* \
    /usr/lib/x86_64-linux-gnu/libxcb-xfixes.so.0* \
    /usr/lib/x86_64-linux-gnu/libxcb-xinerama.so.0* \
    /usr/lib/x86_64-linux-gnu/libxcb-xkb.so.1* \
    /usr/lib/x86_64-linux-gnu/libxkbcommon-x11.so.0* \
    /usr/lib/x86_64-linux-gnu/libxkbcommon.so.0* \
    /usr/lib/x86_64-linux-gnu/libwayland-client.so.0* \
    /usr/lib/x86_64-linux-gnu/libwayland-cursor.so.0* \
    /usr/lib/x86_64-linux-gnu/libwayland-egl.so.1*; do
    if [ -e "$extra_lib" ]; then
        cp -P "$extra_lib" "$APPDIR/usr/lib/"
    fi
done

# Nunca empaquetar drivers GL/EGL/GBM/DRM/Vulkan del host para evitar conflictos con Mesa en Fedora
rm -f "$APPDIR/usr/lib/libGL.so"* \
      "$APPDIR/usr/lib/libEGL.so"* \
      "$APPDIR/usr/lib/libGLX.so"* \
      "$APPDIR/usr/lib/libGLdispatch.so"* \
      "$APPDIR/usr/lib/libgbm.so"* \
      "$APPDIR/usr/lib/libdrm.so"* \
      "$APPDIR/usr/lib/libvulkan.so"* || true

echo "[4/5] Configurando qt.conf y AppRun portable (Wayland + X11 fallback para Fedora/Debian)..."
cat > "$APPDIR/usr/bin/qt.conf" <<'EOF'
[Paths]
Prefix = ..
Plugins = plugins
Imports = qml
Qml2Imports = qml
EOF

rm -f "$APPDIR/AppRun"
cat > "$APPDIR/AppRun" <<'EOF'
#!/usr/bin/env bash
HERE="$(dirname "$(readlink -f "${0}")")"
export LD_LIBRARY_PATH="$HERE/usr/lib:${LD_LIBRARY_PATH:-}"
export QT_PLUGIN_PATH="$HERE/usr/plugins"
export QML_IMPORT_PATH="$HERE/usr/qml"
export QML2_IMPORT_PATH="$HERE/usr/qml"
export QT_QPA_PLATFORM="${QT_QPA_PLATFORM:-wayland;xcb}"
export QSG_RHI_BACKEND="${QSG_RHI_BACKEND:-opengl}"
exec "$HERE/usr/bin/ghostty-qt" "$@"
EOF
chmod +x "$APPDIR/AppRun"

echo "[5/5] Generando archivo .AppImage final..."
rm -f "$OUT_APPIMAGE"
ARCH=x86_64 LDAI_OUTPUT="$OUT_APPIMAGE" "$LINUXDEPLOY_APPIMAGE_PLUGIN" --appimage-extract-and-run --appdir="$APPDIR"
chmod +x "$OUT_APPIMAGE"
ls -lh "$OUT_APPIMAGE"
