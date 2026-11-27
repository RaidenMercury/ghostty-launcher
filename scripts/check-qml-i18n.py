#!/usr/bin/env python3
"""Guardia de paridad y cero literales i18n para QML de GhosttyLauncher."""

import pathlib
import re
import sys

QML_ROOT = pathlib.Path(__file__).resolve().parent.parent / "crates" / "ghostty-qt" / "qml"
I18N_FILE = QML_ROOT / "I18n.qml"

SKIP_FILES = {"I18n.qml", "Theme.qml", "Icon.qml", "SkinViewer3D.qml", "SoftGlow.qml", "MinecraftParticlesCanvas.qml", "HeroMovingCanvas.qml"}

ALLOWED_EXACT = {
    "", " ", "×", "✓", "✗", "★", "☆", "+", "-", "•", "...", "*", "/", "|", "·",
    "GHOSTTY", "LAUNCHER", "Ghostty Launcher", "Ghostty v0.1.2",
    "Minecraft", "Java", "Horizon", "Horizon Rust", "Horizon (Rust)", "Discord RPC",
    "Modrinth", "CurseForge", "FTB", "Ely.by", "Offline", "Vanilla", "Fabric", "NeoForge", "Forge", "Quilt",
    "JDK", "JRE", "EA", "LTS", "STS", "GA", "REC", "JIT", "GB", "MB", "KB", "px",
    "Monospace", "Sans Serif", "FIJADO",
    "00:42:18", "1024", "4096", "1920", "1080", "854", "480", "1.21.4", "1.21.1", "1.20.1",
    "/home/...", "/usr/bin/java", "/usr/lib/jvm/java-25-temurin/bin/java",
    "GhostPlayer", "https://...", "http://...", "RELEASE",
}

ALLOWED_PATTERNS = [
    re.compile(r"^[0-9.:×x/%+\- ]+(MB|GB|KB|px|%)?$"),
    re.compile(r"^JDK \d+ LTS$"),
    re.compile(r"^[A-Za-z0-9._/\-]+\.(png|jpg|jar|zip|mrpack|sh|json|frag|qsb)$"),
    re.compile(r"^-[A-Z][A-Za-z0-9:+=\-]+"),
    re.compile(r"^[A-Z0-9_]{2,}$"),  # short pure technical codes/acronyms without spaces
]

PROP_RE = re.compile(
    r'(?:^|[{;\s,])(?:text|title|subtitle|placeholderText|tooltipText|acceptLabel|caption|label|desc)\s*[:=]\s*"([^"\n]+)"'
)
OPT_LABEL_RE = re.compile(r'(?:label|desc)\s*:\s*"([^"\n]+)"')
CONFIRM_RE = re.compile(r'open(?:Confirm|Prompt)\(\s*"([^"\n]+)"')


def extract_i18n_keys(text: str):
    def block_keys(marker: str):
        idx = text.find(marker)
        if idx < 0:
            raise RuntimeError(f"Missing block {marker} in I18n.qml")
        start = text.find("({", idx)
        end = text.find("})", start)
        body = text[start:end]
        return re.findall(r'^\s*([a-zA-Z0-9_]+)\s*:', body, re.MULTILINE)

    es_keys = block_keys("_es:")
    en_keys = block_keys("_en:")

    es_dups = {k for k in es_keys if es_keys.count(k) > 1}
    en_dups = {k for k in en_keys if en_keys.count(k) > 1}
    es_set, en_set = set(es_keys), set(en_keys)

    errors = []
    if es_dups:
        errors.append(f"Duplicate keys in _es: {sorted(es_dups)}")
    if en_dups:
        errors.append(f"Duplicate keys in _en: {sorted(en_dups)}")
    if es_set - en_set:
        errors.append(f"Keys missing from _en: {sorted(es_set - en_set)}")
    if en_set - es_set:
        errors.append(f"Keys missing from _es: {sorted(en_set - es_set)}")
    return errors, es_set


def is_allowed(literal: str) -> bool:
    s = literal.strip()
    if s in ALLOWED_EXACT:
        return True
    if not any(ch.isalpha() for ch in s):
        return True
    if s.startswith("ej. ") or s.startswith("e.g. "):
        return False
    # Single technical token with no spaces that looks like id/path/url
    if " " not in s and (s.startswith("/") or "://" in s or s.startswith(".")):
        return True
    for pat in ALLOWED_PATTERNS:
        if pat.match(s):
            return True
    return False


def strip_tr_fallbacks(line: str) -> str:
    # Remove fallback string inside expressions like `theme ? theme.tr("k") : "Fallback"`
    return re.sub(
        r'theme\.tr(?:Fmt)?\([^)]*\)\s*:\s*"[^"]*"',
        'theme.tr("...")',
        line,
    )


def main() -> int:
    i18n_text = I18N_FILE.read_text(encoding="utf-8")
    errors, valid_keys = extract_i18n_keys(i18n_text)

    literal_violations = []
    unknown_keys = []
    tr_key_re = re.compile(r'\btr(?:Fmt)?\(\s*"([a-zA-Z0-9_]+)"')

    for path in sorted(QML_ROOT.rglob("*.qml")):
        if path.name in SKIP_FILES:
            continue
        rel = path.relative_to(QML_ROOT.parent.parent.parent)
        lines = path.read_text(encoding="utf-8").splitlines()
        for lineno, raw_line in enumerate(lines, 1):
            stripped = raw_line.strip()
            if stripped.startswith("//"):
                continue

            for m in tr_key_re.finditer(raw_line):
                k = m.group(1)
                if k not in valid_keys:
                    unknown_keys.append(f"{rel}:{lineno}: unknown i18n key '{k}'")

            cleaned = strip_tr_fallbacks(raw_line)
            for rx in (PROP_RE, OPT_LABEL_RE, CONFIRM_RE):
                for m in rx.finditer(cleaned):
                    val = m.group(1)
                    if not is_allowed(val):
                        literal_violations.append(f"{rel}:{lineno}: untranslated literal \"{val}\"")

    if errors or unknown_keys or literal_violations:
        for e in errors:
            print(f"[I18N ERROR] {e}")
        for u in unknown_keys:
            print(f"[I18N KEY ERROR] {u}")
        for v in literal_violations:
            print(f"[LITERAL ERROR] {v}")
        print(f"Total issues: {len(errors) + len(unknown_keys) + len(literal_violations)}")
        return 1

    print(f"OK: i18n parity verified ({len(valid_keys)} keys ES/EN) and 0 untranslated QML literals.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
