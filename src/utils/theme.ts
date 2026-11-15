import type { MotionPreference } from '../motion/MotionEngine';

export type ThemePresetId = 'obsidian' | 'cobalt' | 'ember' | 'crimson' | 'teal';
export type UiFontId = 'sans' | 'minecraft' | 'silkscreen' | 'system' | 'custom';
export type BackdropMode = 'auto' | 'translucent' | 'blur';
export type EffectiveBackdropMode = 'translucent' | 'blur';
export type ParticlePackId = 'cherry' | 'crit' | 'potion' | 'enchant' | 'items' | 'all';
export type ParticleDensity = 'subtle' | 'normal' | 'vivid';

export interface ThemeSettings {
  preset: ThemePresetId;
  accentColor: string;
  uiFont: UiFontId;
  customFontFamily: string;
  backdropMode: BackdropMode;
  motionMode: MotionPreference;
  ambientArtworkEnabled: boolean;
  particlesEnabled: boolean;
  particlesIdleEnabled: boolean;
  particlePack: ParticlePackId;
  particleDensity: ParticleDensity;
  launchBurstEnabled: boolean;
  uiScale: number;
}

const STORAGE_KEY = 'ghostty_theme_settings';

export const ACCENT_SWATCHES = [
  { id: 'emerald', label: 'Esmeralda', hex: '#10b981' },
  { id: 'cobalt', label: 'Cobalto', hex: '#3b82f6' },
  { id: 'amber', label: 'Ámbar', hex: '#f59e0b' },
  { id: 'crimson', label: 'Carmesí', hex: '#ef4444' },
  { id: 'teal', label: 'Turquesa', hex: '#14b8a6' },
  { id: 'zinc', label: 'Grafito', hex: '#e4e4e7' },
] as const;

export const UI_FONT_OPTIONS: Array<{
  id: UiFontId;
  label: string;
  description: string;
  stack: string;
}> = [
  {
    id: 'sans',
    label: 'Inter Workbench (Por defecto)',
    description: 'Legibilidad precisa y densa para gestión de mods e instancias',
    stack: '"Inter", system-ui, -apple-system, sans-serif',
  },
  {
    id: 'minecraft',
    label: 'Minecraft Original (OFL)',
    description: 'Fuente fiel pixel-por-pixel al estilo clásico de Minecraft Java (IdreesInc OFL-1.1)',
    stack: '"Minecraft", "Silkscreen", "Inter", system-ui, sans-serif',
  },
  {
    id: 'silkscreen',
    label: 'Arcade Crisp (Silkscreen OFL)',
    description: 'Bloque pixel clásico de alta nitidez para estética retro',
    stack: '"Silkscreen", "Minecraft", "Inter", sans-serif',
  },
  {
    id: 'system',
    label: 'Sistema operativo',
    description: 'Fuente nativa del escritorio (Segoe UI / San Francisco / Noto Sans)',
    stack: 'system-ui, -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif',
  },
  {
    id: 'custom',
    label: 'Personalizada',
    description: 'Usa cualquier familia tipográfica instalada en tu sistema',
    stack: '"Inter", system-ui, sans-serif',
  },
];

export interface ThemePreset {
  id: ThemePresetId;
  label: string;
  accent: string;
  bgVoid: string;
  bgSurface: string;
  bgCard: string;
  bgElevated: string;
}

export const THEME_PRESETS: Record<ThemePresetId, ThemePreset> = {
  obsidian: {
    id: 'obsidian',
    label: 'Obsidian Emerald',
    accent: '#10b981',
    bgVoid: '#0c0e12',
    bgSurface: '#12151b',
    bgCard: '#171b23',
    bgElevated: '#1d222c',
  },
  cobalt: {
    id: 'cobalt',
    label: 'Graphite Cobalt',
    accent: '#3b82f6',
    bgVoid: '#0b0f14',
    bgSurface: '#11161f',
    bgCard: '#161c28',
    bgElevated: '#1d2534',
  },
  ember: {
    id: 'ember',
    label: 'Charcoal Amber',
    accent: '#f59e0b',
    bgVoid: '#110f0d',
    bgSurface: '#171411',
    bgCard: '#1e1a16',
    bgElevated: '#26211c',
  },
  crimson: {
    id: 'crimson',
    label: 'Smoked Crimson',
    accent: '#ef4444',
    bgVoid: '#110d0f',
    bgSurface: '#181215',
    bgCard: '#1f171b',
    bgElevated: '#271e23',
  },
  teal: {
    id: 'teal',
    label: 'Abyssal Teal',
    accent: '#14b8a6',
    bgVoid: '#0a1011',
    bgSurface: '#0f1719',
    bgCard: '#141e21',
    bgElevated: '#1a272b',
  },
};

export const DEFAULT_THEME: ThemeSettings = {
  preset: 'obsidian',
  accentColor: '#10b981',
  uiFont: 'sans',
  customFontFamily: '',
  backdropMode: 'auto',
  motionMode: 'fluid',
  ambientArtworkEnabled: true,
  particlesEnabled: true,
  particlesIdleEnabled: true,
  particlePack: 'cherry',
  particleDensity: 'vivid',
  launchBurstEnabled: true,
  uiScale: 1,
};

export function resolveEffectiveBackdrop(
  mode: BackdropMode,
  linuxRenderMode?: 'gpu_full' | 'dmabuf_balanced' | 'zero_vram'
): EffectiveBackdropMode {
  const isLinux =
    typeof navigator !== 'undefined' && /Linux/i.test(navigator.userAgent);
  // En Linux con modos CPU/bajo VRAM, backdrop-filter: blur() fuerza Gaussian blur por CPU a <10 FPS.
  if (isLinux && linuxRenderMode && linuxRenderMode !== 'gpu_full') {
    return 'translucent';
  }
  if (mode === 'translucent' || mode === 'blur') return mode;
  if (isLinux) {
    // WebKitGTK en Linux fuerza raster CPU en varios compositores; translúcido evita tirones.
    return 'translucent';
  }
  return 'blur';
}

export function loadThemeSettings(): ThemeSettings {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (!raw) return DEFAULT_THEME;
    const parsed = JSON.parse(raw);

    const legacyPresetMap: Record<string, ThemePresetId> = {
      amethyst: 'obsidian',
      emerald: 'obsidian',
      crimson: 'crimson',
      amber: 'ember',
      abyssal: 'teal',
      obsidian: 'obsidian',
      cobalt: 'cobalt',
      ember: 'ember',
      teal: 'teal',
    };
    const legacyKey = parsed.preset || parsed.presetId;
    const preset: ThemePresetId = legacyPresetMap[legacyKey] || DEFAULT_THEME.preset;

    // Migración limpia si venía del morado por defecto anterior
    const rawAccent = typeof parsed.accentColor === 'string' ? parsed.accentColor : '';
    const isOldDefaultPurple =
      rawAccent.toLowerCase() === '#a855f7' && legacyKey !== 'crimson' && legacyKey !== 'cobalt';
    const accentColor =
      /^#[0-9a-fA-F]{6}$/.test(rawAccent) && !isOldDefaultPurple
        ? rawAccent
        : THEME_PRESETS[preset].accent;

    const validFonts: UiFontId[] = ['sans', 'minecraft', 'silkscreen', 'system', 'custom'];
    const uiFont: UiFontId = validFonts.includes(parsed.uiFont) ? parsed.uiFont : 'sans';

    const validBackdrops: BackdropMode[] = ['auto', 'translucent', 'blur'];
    const backdropMode: BackdropMode = validBackdrops.includes(parsed.backdropMode)
      ? parsed.backdropMode
      : 'auto';

    const validMotions: MotionPreference[] = ['auto', 'fluid', 'minimal'];
    const motionMode: MotionPreference = validMotions.includes(parsed.motionMode)
      ? parsed.motionMode
      : DEFAULT_THEME.motionMode;

    const legacyPackMap: Record<string, ParticlePackId> = {
      combat: 'crit',
      gems: 'items',
      blocks: 'items',
      orbs: 'potion',
    };
    const validPacks: ParticlePackId[] = ['cherry', 'crit', 'potion', 'enchant', 'items', 'all'];
    const rawPack = typeof parsed.particlePack === 'string' ? parsed.particlePack : '';
    const particlePack: ParticlePackId = validPacks.includes(rawPack as ParticlePackId)
      ? (rawPack as ParticlePackId)
      : legacyPackMap[rawPack] || 'cherry';

    const validDensities: ParticleDensity[] = ['subtle', 'normal', 'vivid'];
    const particleDensity: ParticleDensity = validDensities.includes(parsed.particleDensity)
      ? parsed.particleDensity
      : DEFAULT_THEME.particleDensity;

    return {
      preset,
      accentColor,
      uiFont,
      customFontFamily: typeof parsed.customFontFamily === 'string' ? parsed.customFontFamily : '',
      backdropMode,
      motionMode,
      ambientArtworkEnabled:
        typeof parsed.ambientArtworkEnabled === 'boolean' ? parsed.ambientArtworkEnabled : true,
      particlesEnabled:
        typeof parsed.particlesEnabled === 'boolean' ? parsed.particlesEnabled : true,
      particlesIdleEnabled:
        typeof parsed.particlesIdleEnabled === 'boolean' ? parsed.particlesIdleEnabled : true,
      particlePack,
      particleDensity,
      launchBurstEnabled:
        typeof parsed.launchBurstEnabled === 'boolean' ? parsed.launchBurstEnabled : true,
      uiScale: [0.9, 1, 1.08, 1.15].includes(parsed.uiScale) ? parsed.uiScale : 1,
    };
  } catch {
    return DEFAULT_THEME;
  }
}

export function saveThemeSettings(settings: ThemeSettings): void {
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(settings));
  } catch {}
}

function hexToRgbTuple(hex: string): { r: number; g: number; b: number } {
  const clean = hex.replace('#', '');
  if (clean.length !== 6) return { r: 16, g: 185, b: 129 };
  const n = parseInt(clean, 16);
  if (Number.isNaN(n)) return { r: 16, g: 185, b: 129 };
  return { r: (n >> 16) & 255, g: (n >> 8) & 255, b: n & 255 };
}

function resolveFontStack(settings: ThemeSettings): string {
  if (settings.uiFont === 'custom' && settings.customFontFamily.trim()) {
    const safeName = settings.customFontFamily
      .replace(/[^a-zA-Z0-9 _.-]/g, '')
      .trim()
      .slice(0, 64);
    if (safeName) {
      return `"${safeName}", "Inter", system-ui, sans-serif`;
    }
  }
  const found = UI_FONT_OPTIONS.find((f) => f.id === settings.uiFont);
  return found ? found.stack : UI_FONT_OPTIONS[0].stack;
}

export function applyThemeToDocument(
  settings: ThemeSettings,
  linuxRenderMode?: 'gpu_full' | 'dmabuf_balanced' | 'zero_vram'
): void {
  const root = document.documentElement;
  const preset = THEME_PRESETS[settings.preset] || THEME_PRESETS.obsidian;
  const { r, g, b } = hexToRgbTuple(settings.accentColor || preset.accent);
  const voidRgb = hexToRgbTuple(preset.bgVoid);
  const surfaceRgb = hexToRgbTuple(preset.bgSurface);
  const cardRgb = hexToRgbTuple(preset.bgCard);
  const elevatedRgb = hexToRgbTuple(preset.bgElevated);

  const luma = (0.299 * r + 0.587 * g + 0.114 * b) / 255;
  const accentFg = luma > 0.62 ? '#0b0e12' : '#ffffff';

  root.style.setProperty('--bg-void', preset.bgVoid);
  root.style.setProperty('--bg-surface', preset.bgSurface);
  root.style.setProperty('--bg-card', preset.bgCard);
  root.style.setProperty('--bg-elevated', preset.bgElevated);
  root.style.setProperty('--bg-void-rgb', `${voidRgb.r}, ${voidRgb.g}, ${voidRgb.b}`);
  root.style.setProperty('--bg-surface-rgb', `${surfaceRgb.r}, ${surfaceRgb.g}, ${surfaceRgb.b}`);
  root.style.setProperty('--bg-card-rgb', `${cardRgb.r}, ${cardRgb.g}, ${cardRgb.b}`);
  root.style.setProperty('--bg-elevated-rgb', `${elevatedRgb.r}, ${elevatedRgb.g}, ${elevatedRgb.b}`);
  root.style.setProperty('--accent', settings.accentColor || preset.accent);
  root.style.setProperty('--accent-rgb', `${r}, ${g}, ${b}`);
  root.style.setProperty('--accent-fg', accentFg);
  root.style.setProperty('--accent-soft', `rgba(${r}, ${g}, ${b}, 0.14)`);
  root.style.setProperty('--accent-border', `rgba(${r}, ${g}, ${b}, 0.40)`);
  root.style.setProperty('--accent-glow', `rgba(${r}, ${g}, ${b}, 0.20)`);

  const fontStack = resolveFontStack(settings);
  root.style.setProperty('--font-ui', fontStack);
  root.dataset.uiFont = settings.uiFont;

  const effectiveBackdrop = resolveEffectiveBackdrop(settings.backdropMode, linuxRenderMode);
  root.dataset.backdrop = effectiveBackdrop;

  root.style.fontSize = `${16 * settings.uiScale}px`;
}
