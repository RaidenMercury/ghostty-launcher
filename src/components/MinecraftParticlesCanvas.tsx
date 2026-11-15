import React, { useEffect, useRef } from 'react';
import { useMotionEngine } from '../motion/MotionEngine';
import type { ParticleDensity, ParticlePackId } from '../utils/theme';

export const MINECRAFT_BURST_EVENT = 'ghostty:minecraft-burst';

export function triggerMinecraftBurst(kind: 'launch' | 'install' | 'preview' = 'launch') {
  window.dispatchEvent(new CustomEvent(MINECRAFT_BURST_EVENT, { detail: { kind } }));
}

interface MinecraftParticlesCanvasProps {
  enabled: boolean;
  idleEnabled?: boolean;
  pack: ParticlePackId;
  density: ParticleDensity;
  accentHex?: string;
  launchBurstEnabled?: boolean;
  isGameRunning: boolean;
  paused?: boolean;
  renderMode?: 'gpu_full' | 'dmabuf_balanced' | 'zero_vram';
  reducedMotion?: boolean;
}

const RAW_TEXTURE_MODULES = import.meta.glob('../assets/particles/*.png', {
  eager: true,
  import: 'default',
}) as Record<string, string>;

type SpriteMotion = 'cherry' | 'crit' | 'potion' | 'enchant' | 'float';

interface PreparedSprite {
  canvas: HTMLCanvasElement;
  motion: SpriteMotion;
}

interface ActiveParticle {
  sprite: HTMLCanvasElement;
  motion: SpriteMotion;
  x: number;
  y: number;
  vx: number;
  vy: number;
  size: number;
  rotation: number;
  vRot: number;
  alpha: number;
  phase: number;
  life: number;
  maxLife: number;
  isAmbient: boolean;
}

const SPRITE_META: Array<{
  pattern: RegExp;
  category: 'cherry' | 'crit' | 'potion' | 'enchant' | 'items';
  motion: SpriteMotion;
  tints: Array<string | null>;
}> = [
  {
    pattern: /cherry_\d+\.png$/,
    category: 'cherry',
    motion: 'cherry',
    tints: [null],
  },
  {
    pattern: /critical_hit\.png$/,
    category: 'crit',
    motion: 'crit',
    tints: ['#fde047', '#f59e0b'],
  },
  {
    pattern: /enchanted_hit\.png$/,
    category: 'crit',
    motion: 'crit',
    tints: ['#67e8f9', '#38bdf8'],
  },
  {
    pattern: /effect_\d+\.png$/,
    category: 'potion',
    motion: 'potion',
    tints: ['#c084fc', '#34d399', '#38bdf8', '#fb7185'],
  },
  {
    pattern: /sga_[a-z]+\.png$/,
    category: 'enchant',
    motion: 'enchant',
    tints: ['#7dd3fc', '#a5b4fc', '#e0f2fe'],
  },
  {
    pattern: /heart\.png$/,
    category: 'items',
    motion: 'float',
    tints: [null],
  },
  {
    pattern: /note\.png$/,
    category: 'items',
    motion: 'float',
    tints: ['#34d399', '#fbbf24', '#f472b6', '#38bdf8'],
  },
];

function createTintedStamp(img: HTMLImageElement, tint: string | null): HTMLCanvasElement {
  const w = Math.max(img.naturalWidth || 8, 4);
  const h = Math.max(img.naturalHeight || 8, 4);
  const scale = Math.max(2, Math.floor(24 / Math.max(w, h)));
  const out = document.createElement('canvas');
  out.width = w * scale;
  out.height = h * scale;
  const ctx = out.getContext('2d');
  if (!ctx) return out;

  ctx.imageSmoothingEnabled = false;
  ctx.drawImage(img, 0, 0, out.width, out.height);

  if (tint) {
    ctx.globalCompositeOperation = 'source-in';
    ctx.fillStyle = tint;
    ctx.fillRect(0, 0, out.width, out.height);

    ctx.globalCompositeOperation = 'multiply';
    ctx.drawImage(img, 0, 0, out.width, out.height);
    ctx.globalCompositeOperation = 'destination-in';
    ctx.drawImage(img, 0, 0, out.width, out.height);
  }
  return out;
}

const PACK_CATEGORIES: Record<ParticlePackId, string[]> = {
  cherry: ['cherry'],
  crit: ['crit'],
  potion: ['potion'],
  enchant: ['enchant'],
  items: ['items', 'cherry'],
  all: ['cherry', 'crit', 'potion', 'enchant', 'items'],
};

const DENSITY_IDLE_COUNT: Record<ParticleDensity, number> = {
  subtle: 12,
  normal: 18,
  vivid: 28,
};

const DENSITY_WAVE_COUNT: Record<ParticleDensity, number> = {
  subtle: 36,
  normal: 54,
  vivid: 76,
};

export const MinecraftParticlesCanvas: React.FC<MinecraftParticlesCanvasProps> = ({
  enabled,
  idleEnabled = true,
  pack,
  density,
  launchBurstEnabled = true,
  isGameRunning,
  paused = false,
  renderMode = 'gpu_full',
  reducedMotion,
}) => {
  const { reduced } = useMotionEngine();
  const isReduced = reducedMotion ?? reduced;
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const enabledRef = useRef(enabled);
  const runningRef = useRef(isGameRunning);
  const pausedRef = useRef(paused);
  const reducedRef = useRef(isReduced);
  const burstEnableRef = useRef(launchBurstEnabled);

  enabledRef.current = enabled;
  runningRef.current = isGameRunning;
  pausedRef.current = paused;
  reducedRef.current = isReduced;
  burstEnableRef.current = launchBurstEnabled;

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    if (!enabled || isReduced || isGameRunning || paused) {
      const ctx = canvas.getContext('2d');
      ctx?.clearRect(0, 0, canvas.width, canvas.height);
      return;
    }

    const ctx = canvas.getContext('2d');
    if (!ctx) return;

    let disposed = false;
    const BUFFER_SCALE =
      renderMode === 'zero_vram' ? 0.5 : renderMode === 'dmabuf_balanced' ? 0.65 : 1;
    let hasActiveBurst = false;
    const getFrameDelayMs = () =>
      renderMode === 'zero_vram'
        ? 45
        : renderMode === 'dmabuf_balanced'
        ? hasActiveBurst
          ? 20
          : 36
        : 0;
    let width = window.innerWidth;
    let height = window.innerHeight;

    const applyCanvasSize = () => {
      width = window.innerWidth;
      height = window.innerHeight;
      canvas.width = Math.max(160, Math.round(width * BUFFER_SCALE));
      canvas.height = Math.max(120, Math.round(height * BUFFER_SCALE));
      ctx.setTransform(BUFFER_SCALE, 0, 0, BUFFER_SCALE, 0, 0);
      ctx.imageSmoothingEnabled = false;
    };
    applyCanvasSize();

    const resize = () => {
      if (!canvas || disposed) return;
      applyCanvasSize();
    };
    window.addEventListener('resize', resize);

    const activeSet = PACK_CATEGORIES[pack] || PACK_CATEGORIES.cherry;
    const spriteBank: PreparedSprite[] = [];
    const particles: ActiveParticle[] = [];

    let rafId = 0;
    let timerId = 0;
    let runningLoop = false;
    let lastTime = performance.now();
    let simTime = 0;

    const loadSprites = async () => {
      const entries = Object.entries(RAW_TEXTURE_MODULES);
      await Promise.all(
        entries.map(
          ([path, url]) =>
            new Promise<void>((resolve) => {
              const meta = SPRITE_META.find((m) => m.pattern.test(path));
              if (!meta || !activeSet.includes(meta.category)) {
                resolve();
                return;
              }
              const img = new Image();
              img.onload = () => {
                if (!disposed) {
                  for (const tint of meta.tints) {
                    spriteBank.push({
                      canvas: createTintedStamp(img, tint),
                      motion: meta.motion,
                    });
                  }
                }
                resolve();
              };
              img.onerror = () => resolve();
              img.src = url;
            })
        )
      );
    };

    const pickSprite = (): PreparedSprite | null => {
      if (spriteBank.length === 0) return null;
      return spriteBank[Math.floor(Math.random() * spriteBank.length)];
    };

    // Corriente / ola ascendente suave en reposo (solo visible en áreas vacías detrás de la UI)
    const spawnAmbientUpward = (randomY: boolean) => {
      const picked = pickSprite();
      if (!picked) return;
      particles.push({
        sprite: picked.canvas,
        motion: picked.motion,
        x: Math.random() * width,
        y: randomY ? Math.random() * height : height + 16 + Math.random() * 48,
        vx: (Math.random() - 0.5) * 0.25,
        vy: -(0.55 + Math.random() * 0.72),
        size: 12 + Math.floor(Math.random() * 6),
        rotation: (Math.random() - 0.5) * 0.45,
        vRot: (Math.random() - 0.5) * 0.02,
        alpha: 0.42 + Math.random() * 0.18,
        phase: Math.random() * Math.PI * 2,
        life: 0,
        maxLife: 999999,
        isAmbient: true,
      });
    };

    // Corriente / ola ascendente energética al abrir, crear o instalar una instancia/mod
    const spawnRisingWaveStream = (count: number) => {
      if (spriteBank.length === 0) return;
      for (let i = 0; i < count; i++) {
        const picked = pickSprite();
        if (!picked) continue;
        const frac = i / Math.max(1, count - 1);
        // Forma una cresta sinusoidal desde el borde inferior avanzando hacia arriba
        const waveOffset = Math.sin(frac * Math.PI * 2) * 34;
        const staggerDepth = Math.floor(i / 14) * 28 + Math.random() * 24;
        particles.push({
          sprite: picked.canvas,
          motion: picked.motion,
          x: Math.max(12, Math.min(width - 12, frac * width + (Math.random() - 0.5) * 44)),
          y: height + 18 + staggerDepth + waveOffset,
          vx: (Math.random() - 0.5) * 0.75,
          vy: -(3.6 + Math.random() * 3.4),
          size: 13 + Math.floor(Math.random() * 9),
          rotation: (Math.random() - 0.5) * 0.6,
          vRot: (Math.random() - 0.5) * 0.055,
          alpha: 0.84,
          phase: frac * Math.PI * 3 + Math.random() * 0.6,
          life: 0,
          maxLife: 92 + Math.floor(Math.random() * 44), // ~3 a 4.5s de subida continua
          isAmbient: false,
        });
      }
    };

    const isWindowInactive = () =>
      document.hidden || !document.hasFocus() || runningRef.current || pausedRef.current;

    const cancelPendingFrame = () => {
      if (rafId) {
        cancelAnimationFrame(rafId);
        rafId = 0;
      }
      if (timerId) {
        window.clearTimeout(timerId);
        timerId = 0;
      }
      runningLoop = false;
    };

    const scheduleNext = () => {
      if (disposed || !runningLoop || isWindowInactive()) {
        runningLoop = false;
        return;
      }
      const delayMs = getFrameDelayMs();
      if (delayMs <= 0) {
        rafId = requestAnimationFrame(tick);
      } else {
        timerId = window.setTimeout(() => {
          timerId = 0;
          if (!disposed && runningLoop && !isWindowInactive()) {
            rafId = requestAnimationFrame(tick);
          }
        }, delayMs);
      }
    };

    const ensureLoopRunning = () => {
      if (runningLoop || disposed || isWindowInactive()) return;
      runningLoop = true;
      lastTime = performance.now();
      rafId = requestAnimationFrame(tick);
    };

    // Ejecuta al refresco nativo en GPU Completo; en modos CPU espera fuera de rAF para no activar DisplayLink throttling en WebKitGTK
    const tick = (now: number) => {
      rafId = 0;
      if (disposed || isWindowInactive()) {
        runningLoop = false;
        return;
      }

      if (particles.length === 0) {
        ctx.clearRect(0, 0, width + 4, height + 4);
        runningLoop = false;
        return;
      }

      const elapsed = now - lastTime;

      ctx.clearRect(0, 0, width + 4, height + 4);

      const dtMs = Math.min(64, Math.max(1, elapsed));
      lastTime = now;
      const stepScale = dtMs / 33.33;
      simTime += 0.05 * stepScale;

      ctx.imageSmoothingEnabled = false;
      let burstSeen = false;

      for (let i = particles.length - 1; i >= 0; i--) {
        const p = particles[i];
        p.life += stepScale;

        if (p.isAmbient) {
          const sway = Math.sin(simTime + p.phase) * 0.45;
          p.x += (p.vx + sway) * stepScale;
          p.y += p.vy * stepScale;
          p.rotation += p.vRot * stepScale;

          if (p.y < -32 || p.x < -40 || p.x > width + 40) {
            particles.splice(i, 1);
            if (idleEnabled) spawnAmbientUpward(false);
            continue;
          }
        } else {
          burstSeen = true;
          // Corriente ascendente con ondulación lateral suave
          const waveDrift = Math.sin(simTime * 1.6 + p.phase) * 0.9;
          p.x += (p.vx + waveDrift) * stepScale;
          p.y += p.vy * stepScale;
          p.vy *= Math.pow(0.992, stepScale);
          p.rotation += p.vRot * stepScale;

          if (p.life >= p.maxLife || p.y < -40) {
            particles.splice(i, 1);
            continue;
          }
        }

        const progress = p.isAmbient ? 0 : p.life / p.maxLife;
        const fadeOut = progress > 0.68 ? Math.max(0, 1 - (progress - 0.68) / 0.32) : 1;
        const twinkle =
          p.motion === 'crit' ? 0.68 + 0.32 * Math.abs(Math.sin(simTime * 2.2 + p.phase)) : 1;

        const ratio = p.sprite.height / Math.max(1, p.sprite.width);
        const w = p.size;
        const h = Math.max(4, Math.round(p.size * ratio));
        const alpha = p.alpha * fadeOut * twinkle;

        if (Math.abs(p.rotation) < 0.015) {
          ctx.globalAlpha = alpha;
          ctx.drawImage(p.sprite, Math.round(p.x - w / 2), Math.round(p.y - h / 2), w, h);
        } else {
          ctx.save();
          ctx.globalAlpha = alpha;
          ctx.translate(p.x, p.y);
          ctx.rotate(p.rotation);
          ctx.drawImage(p.sprite, -w / 2, -h / 2, w, h);
          ctx.restore();
        }
      }
      ctx.globalAlpha = 1;
      hasActiveBurst = burstSeen;

      scheduleNext();
    };

    const handleActivityChange = () => {
      if (isWindowInactive()) {
        cancelPendingFrame();
      } else if (
        particles.length > 0 ||
        (idleEnabled && renderMode !== 'zero_vram' && spriteBank.length > 0)
      ) {
        ensureLoopRunning();
      }
    };

    const onBurst = (ev: Event) => {
      if (!enabledRef.current || runningRef.current || pausedRef.current || reducedRef.current) return;
      const kind = (ev as CustomEvent<{ kind?: string }>).detail?.kind || 'launch';
      if (kind !== 'preview' && !burstEnableRef.current) return;
      spawnRisingWaveStream(DENSITY_WAVE_COUNT[density]);
      ensureLoopRunning();
    };

    window.addEventListener(MINECRAFT_BURST_EVENT, onBurst);
    window.addEventListener('blur', handleActivityChange);
    window.addEventListener('focus', handleActivityChange);
    document.addEventListener('visibilitychange', handleActivityChange);

    loadSprites().then(() => {
      if (disposed || spriteBank.length === 0) return;

      // En reposo, solo ola ascendente suave detrás de las interfaces (en zero_vram solo ráfagas bajo demanda)
      if (idleEnabled && renderMode !== 'zero_vram') {
        const targetIdle = DENSITY_IDLE_COUNT[density];
        for (let i = 0; i < targetIdle; i++) {
          spawnAmbientUpward(true);
        }
        ensureLoopRunning();
      }
    });

    return () => {
      disposed = true;
      cancelPendingFrame();
      ctx.clearRect(0, 0, width + 4, height + 4);
      window.removeEventListener('resize', resize);
      window.removeEventListener(MINECRAFT_BURST_EVENT, onBurst);
      window.removeEventListener('blur', handleActivityChange);
      window.removeEventListener('focus', handleActivityChange);
      document.removeEventListener('visibilitychange', handleActivityChange);
    };
  }, [enabled, idleEnabled, pack, density, isGameRunning, isReduced, paused, renderMode]);

  return (
    <canvas
      ref={canvasRef}
      aria-hidden="true"
      style={{ imageRendering: 'pixelated', contain: 'strict' }}
      className="fixed inset-0 w-full h-full pointer-events-none z-[1]"
    />
  );
};
