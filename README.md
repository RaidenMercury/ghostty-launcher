<p align="center">
  <img src="assets/logo.png" alt="Ghostty Launcher Logo" width="128" height="128" />
</p>

<h1 align="center">Ghostty Launcher</h1>

<p align="center">
  <strong>El launcher de Minecraft rápido, nativo y visualmente deslumbrante.</strong>
</p>

<p align="center">
  Diseñado desde cero con <strong>Rust + Qt 6 QML (cxx-qt)</strong> y una estética <strong>visionOS Dark Glass</strong>.<br />
  Sin el peso muerto de Electron ni WebKit, sin interfaces anticuadas y con control absoluto sobre tus mods, runtimes y perfiles.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Rust-2021-orange?style=flat-square&logo=rust" alt="Rust" />
  <img src="https://img.shields.io/badge/Qt-6.8_QML-41CD52?style=flat-square&logo=qt" alt="Qt 6.8 QML" />
  <img src="https://img.shields.io/badge/Linux-AppImage_%7C_DEB_%7C_RPM_%7C_Flatpak-FCC624?style=flat-square&logo=linux" alt="Linux" />
  <img src="https://img.shields.io/badge/Windows-.exe-0078D6?style=flat-square&logo=windows" alt="Windows" />
  <img src="https://img.shields.io/badge/macOS-.dmg-000000?style=flat-square&logo=apple" alt="macOS" />
  <img src="https://img.shields.io/badge/Licencia-GPL--3.0-blue?style=flat-square" alt="Licencia GPL-3.0" />
</p>

---

<p align="center"><img src="assets/test.gif" alt="Ghostty Launcher Preview" width="100%" /></p>

---

## ¿Por qué Ghostty Launcher?

Durante años, los jugadores han tenido que elegir entre dos extremos: launchers rápidos pero con interfaces de hace más de una década, o alternativas modernas sobrecargadas con gigabytes de RAM y VRAM consumidos por navegadores embebidos.

**Ghostty Launcher destruye esa falsa dicotomía.** Combina la velocidad instantánea y seguridad de memoria de **Rust** con una interfaz **100 % nativa en Qt 6 QML** acelerada por hardware que se siente viva en cada click, scroll y transición, con una huella mínima de memoria.

---

## Características Destacadas

### Rendimiento Nativo en Rust + Qt 6
- **Consumo mínimo de recursos:** Motor desacoplado (`ghostty-core`) y puente nativo `cxx-qt` sin motores web embebidos, liberando RAM y VRAM para tu sesión de juego.
- **Descargas concurrentes verificadas:** Cliente HTTP compartido para bajar librerías de Mojang, assets indexados y mods a máxima velocidad con verificación criptográfica SHA-1 / SHA-256 / SHA-512.
- **Diseño adaptable y bilingüe:** Escala fluida de interfaz (**90 % – 115 %**), soporte completo **Español / Inglés**, compatibilidad nativa en **Wayland** (Hyprland, GNOME, KDE), **X11**, **Windows** y **macOS**.

---

### Galería Visual

<table>
  <tr>
    <td width="50%">
      <h4 align="center">Gestor de Estancias & Canvas Hero</h4>
      <img src="assets/instances.png" alt="Instancias" />
      <p align="center"><em>Filtros por grupos, favoritos, reordenamiento nativo con drag & drop y canvas en movimiento con efectos de partículas.</em></p>
    </td>
    <td width="50%">
      <h4 align="center">Explorador Modrinth, CurseForge y FTB</h4>
      <img src="assets/discover.png" alt="Descubrir Mods y Packs" />
      <p align="center"><em>Búsqueda directa e instalación en un click de mods (Sodium, Iris, Fabric API), modpacks, shaders y resource packs listos de fábrica.</em></p>
    </td>
  </tr>
  <tr>
    <td width="50%">
      <h4 align="center">Estudio de Skins & Capas</h4>
      <img src="assets/accounts.png" alt="Cuentas y Skins" />
      <p align="center"><em>Previsualización interactiva con modelo clásico/slim, capas oficiales Mojang y soporte Microsoft, Ely.by (con 2FA) y Offline.</em></p>
    </td>
    <td width="50%">
      <h4 align="center">Catálogo de Java Runtimes</h4>
      <img src="assets/java-catalog.png" alt="Catálogo Java" />
      <p align="center"><em>Descarga e instalación automatizada de runtimes: Foojay Disco, Eclipse Temurin (Adoptium) y Azul Zulu con selección inteligente por versión.</em></p>
    </td>
  </tr>
  <tr>
    <td colspan="2">
      <h4 align="center">Ajustes del Entorno, Consola de Diagnóstico & Temas Glass</h4>
      <img src="assets/settings.png" alt="Ajustes y Dropdowns" />
      <p align="center"><em>Detección automática de JVMs, memoria RAM, consola con análisis automático de crashes, temas personalizables y hooks del sistema.</em></p>
    </td>
  </tr>
</table>

---

### Soporte Integral de Mod Loaders y Runtimes
- **Fabric & Quilt:** Soporte nativo de primera clase para perfiles ligeros y modding modular.
- **Forge & NeoForge:** Pipeline completo de resolución de librerías, compatibilidad con Minecraft moderno (incluyendo Java 21 para 1.20.5+ y Java 25 para 25.x/26.x) y parcheo dinámico de JPMS.
- **Horizon (Cliente Rust):** Preparación automática de recursos, verificación `SHA256SUMS` y lanzamiento integrado.
- **Importación y Exportación de Modpacks:** Soporte directo para `.mrpack`, `.zip` de CurseForge y perfiles Prism Launcher.

### Autenticación Oficial y Seguridad
- **Microsoft OAuth 2.0 (Device Code):** Inicia sesión directamente en `microsoft.com/link`. Tus credenciales nunca tocan el launcher y los tokens se almacenan de forma atómica con permisos estrictos (`0600`).
- **Soporte Multi-Proveedor:** Alterna sin esfuerzo entre cuentas Oficiales Microsoft, cuentas comunitarias **Ely.by** (con soporte TOTP/2FA) o perfiles **Offline** para pruebas locales.

---

## Descarga e Instalación

Descarga el paquete correspondiente a tu sistema desde la sección de **Releases** de este repositorio:

- **Linux:** `.AppImage` (portable universal), `.deb` (Ubuntu/Debian), `.rpm` (Fedora/openSUSE) o `.flatpak`.
- **Windows:** Instalador `.exe` (`x64-setup.exe`) o versión portable `.zip`.
- **macOS:** Imagen de disco `.dmg` (Apple Silicon).

### Ejemplo rápido en Linux (AppImage)

```bash
chmod +x GhosttyLauncher-Qt_*_amd64.AppImage
./GhosttyLauncher-Qt_*_amd64.AppImage
```

---

## Compilación desde el Código Fuente

### Requisitos Previos
- **Rust Toolchain:** Versión estable (`cargo`, `rustc`, `rustfmt`, `clippy`).
- **Qt 6.8+** con módulos `qtdeclarative`, `qtimageformats` (y `qtwayland` en Linux).
- **Dependencias de sistema (Linux):**
  - Fedora: `sudo dnf install qt6-qtbase-devel qt6-qtdeclarative-devel qt6-qtwayland-devel qt6-qtimageformats mesa-libGL-devel patchelf`
  - Ubuntu/Debian: `sudo apt install qt6-base-dev qt6-declarative-dev qt6-wayland libgl1-mesa-dev libegl1-mesa-dev libxkbcommon-dev patchelf`
  - Arch Linux: `sudo pacman -S qt6-base qt6-declarative qt6-wayland qt6-imageformats patchelf`

### Pasos de Construcción

```bash
# 1. Clonar el repositorio
git clone git@github.com:RaidenMercury/ghostty-launcher.git
cd ghostty-launcher

# 2. Compilar el binario nativo en modo release
cargo build -p ghostty-qt --release

# 3. (Opcional en Linux) Empaquetar como AppImage portable
APPIMAGE_EXTRACT_AND_RUN=1 bash scripts/package-qt-appimage.sh
```

El binario compilado se genera en `target/release/ghostty-qt` y el AppImage en:
```text
target/release/bundle/appimage/GhosttyLauncher-Qt_0.1.2_amd64.AppImage
```

---

## Estructura de Directorios

Ghostty Launcher respeta los estándares del sistema de archivos (XDG Base Directory Specification en Linux):

```text
~/.local/share/GhosttyLauncher/
├── instances/           # Archivos, mundos y mods de cada perfil
├── runtimes/            # Java JREs/JDKs descargados (Adoptium, Azul Zulu, etc.)
├── libraries/           # Librerías de Mojang y mod loaders cacheadas
├── assets/              # Texturas, sonidos y recursos del juego base
├── versions/            # Metadatos JSON y jars de clientes
├── caches/              # Descargas temporales e índices de mods
├── accounts.json        # Perfiles de jugador registrados
├── tokens.json          # Tokens de sesión protegidos (permisos 0600)
└── config.json          # Preferencias globales del launcher
```

---

## Licencia

Distribuido bajo la licencia **GNU General Public License v3.0 (GPL-3.0)**. Consulta [LICENSE](LICENSE) y [THIRD_PARTY_NOTICES](THIRD_PARTY_NOTICES) para más detalles.

- El backend incluye una adaptación en Rust de [minecraft-launcher-core-node](https://github.com/Voxelum/minecraft-launcher-core-node) (MIT, © 2023 CI010).
- Iconos de interfaz por [game-icons.net](https://game-icons.net) (CC BY 3.0) y [Lucide Icons](https://lucide.dev).

---

## Aviso Legal / Disclaimer

**NOT AN OFFICIAL MINECRAFT PRODUCT. NOT APPROVED BY OR ASSOCIATED WITH MOJANG OR MICROSOFT.**

*NO ES UN PRODUCTO OFICIAL DE MINECRAFT. NO ESTÁ APROBADO POR NI ASOCIADO CON MOJANG O MICROSOFT.*

Minecraft y el logotipo de Minecraft son marcas comerciales o marcas registradas de Mojang Studios / Microsoft Corporation. Ghostty Launcher es un proyecto de software libre e independiente creado por fans para la comunidad de jugadores, en estricto cumplimiento de las [Directrices Oficiales de Uso y Marca de Minecraft](https://www.minecraft.net/es-es/usage-guidelines).
