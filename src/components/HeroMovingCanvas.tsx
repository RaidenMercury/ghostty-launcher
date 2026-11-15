import React, { useEffect, useRef } from 'react';
import { useMotionEngine } from '../motion/MotionEngine';

interface HeroMovingCanvasProps {
  icon?: string | null;
  isGameRunning?: boolean;
  renderMode?: 'gpu_full' | 'dmabuf_balanced' | 'zero_vram';
  paused?: boolean;
  className?: string;
}

interface DriftOrb {
  x: number;
  y: number;
  vx: number;
  vy: number;
  size: number;
  alpha: number;
  phase: number;
  rot: number;
  vRot: number;
}

function readAccentRgb(): string {
  if (typeof window === 'undefined') return '16, 185, 129';
  const val = getComputedStyle(document.documentElement)
    .getPropertyValue('--accent-rgb')
    .trim();
  return val || '16, 185, 129';
}

export const HeroMovingCanvas: React.FC<HeroMovingCanvasProps> = ({
  icon,
  isGameRunning = false,
  renderMode = 'dmabuf_balanced',
  paused = false,
  className = '',
}) => {
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const { reduced } = useMotionEngine();

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext('2d', { alpha: true });
    if (!ctx) return;

    let isDisposed = false;
    let rafId = 0;
    let timerId = 0;
    let runningLoop = false;
    let width = Math.max(320, canvas.clientWidth || 720);
    let height = Math.max(180, canvas.clientHeight || 240);

    // Cacheamos gradientes radiales en sprites offscreen para dibujar fluido a 240 Hz sin crear gradientes por frame
    let cachedRgb = readAccentRgb();
    const glowSprite = document.createElement('canvas');
    glowSprite.width = 256;
    glowSprite.height = 256;
    const orbSprite = document.createElement('canvas');
    orbSprite.width = 64;
    orbSprite.height = 64;

    const rebuildGlowSprites = (rgb: string) => {
      const gCtx = glowSprite.getContext('2d');
      if (gCtx) {
        gCtx.clearRect(0, 0, 256, 256);
        const grad = gCtx.createRadialGradient(128, 128, 8, 128, 128, 128);
        grad.addColorStop(0, `rgba(${rgb}, 0.28)`);
        grad.addColorStop(0.5, `rgba(${rgb}, 0.09)`);
        grad.addColorStop(1, 'rgba(0, 0, 0, 0)');
        gCtx.fillStyle = grad;
        gCtx.fillRect(0, 0, 256, 256);
      }

      const oCtx = orbSprite.getContext('2d');
      if (oCtx) {
        oCtx.clearRect(0, 0, 64, 64);
        const grad = oCtx.createRadialGradient(32, 32, 0, 32, 32, 32);
        grad.addColorStop(0, `rgba(${rgb}, 0.28)`);
        grad.addColorStop(1, 'rgba(0, 0, 0, 0)');
        oCtx.fillStyle = grad;
        oCtx.fillRect(0, 0, 64, 64);
      }
    };
    rebuildGlowSprites(cachedRgb);

    let iconImg: HTMLImageElement | null = null;
    let iconLoaded = false;

    const orbs: DriftOrb[] = Array.from({ length: 6 }, (_, i) => ({
      x: ((i + 0.5) / 6) * width,
      y: ((i * 0.23 + 0.18) % 0.78) * height,
      vx: (i % 2 === 0 ? 1 : -1) * (0.28 + (i % 3) * 0.14),
      vy: (i % 3 === 0 ? -1 : 1) * (0.14 + (i % 2) * 0.12),
      size: 62 + (i % 3) * 34,
      alpha: 0.08 + (i % 3) * 0.035,
      phase: i * 1.15,
      rot: (i % 2 === 0 ? 1 : -1) * 0.18 * (i + 1),
      vRot: (i % 2 === 0 ? 1 : -1) * (0.002 + (i % 3) * 0.0012),
    }));

    let lastTime = performance.now();
    let simTime = 0;

    const isPaused = () =>
      reduced ||
      isGameRunning ||
      paused ||
      renderMode === 'zero_vram' ||
      document.hidden ||
      !document.hasFocus();

    const drawHeroArtwork = (stepScale: number) => {
      if (isDisposed) return;
      ctx.clearRect(0, 0, width, height);

      if (reduced) {
        const radius = Math.max(width, height) * 0.8;
        ctx.drawImage(
          glowSprite,
          width * 0.18 - radius,
          height * 0.25 - radius,
          radius * 2,
          radius * 2
        );
        return;
      }

      simTime += 0.014 * stepScale;

      const primaryX = width * (0.24 + Math.sin(simTime * 0.7) * 0.06);
      const primaryY = height * (0.3 + Math.cos(simTime * 0.5) * 0.08);
      const primaryR = Math.max(width, height) * 0.72;
      ctx.globalAlpha = 0.88;
      ctx.drawImage(
        glowSprite,
        primaryX - primaryR,
        primaryY - primaryR,
        primaryR * 2,
        primaryR * 2
      );

      const secX = width * (0.78 + Math.cos(simTime * 0.6) * 0.05);
      const secY = height * (0.68 + Math.sin(simTime * 0.8) * 0.07);
      const secR = height * 0.85;
      ctx.globalAlpha = 0.62;
      ctx.drawImage(
        glowSprite,
        secX - secR,
        secY - secR,
        secR * 2,
        secR * 2
      );
      ctx.globalAlpha = 1;

      orbs.forEach((orb) => {
        if (stepScale > 0) {
          orb.x += (orb.vx + Math.sin(simTime + orb.phase) * 0.22) * stepScale;
          orb.y += (orb.vy + Math.cos(simTime * 0.8 + orb.phase) * 0.18) * stepScale;
          orb.rot += orb.vRot * stepScale;

          if (orb.x < -orb.size) orb.x = width + orb.size;
          if (orb.x > width + orb.size) orb.x = -orb.size;
          if (orb.y < -orb.size) orb.y = height + orb.size;
          if (orb.y > height + orb.size) orb.y = -orb.size;
        }

        ctx.save();
        ctx.translate(orb.x, orb.y);
        ctx.rotate(orb.rot);

        if (iconLoaded && iconImg) {
          ctx.globalAlpha = Math.max(0.04, Math.min(orb.alpha, 0.14));
          ctx.drawImage(iconImg, -orb.size / 2, -orb.size / 2, orb.size, orb.size);
        } else {
          ctx.globalAlpha = Math.min(0.85, Math.max(0.15, orb.alpha * 4.2));
          const r = orb.size * 0.6;
          ctx.drawImage(orbSprite, -r, -r, r * 2, r * 2);
        }
        ctx.restore();
      });

      if (iconLoaded && iconImg) {
        ctx.save();
        const heroW = Math.min(280, Math.max(190, height * 1.05));
        const bobY = Math.sin(simTime * 1.1) * 6;
        ctx.translate(width * 0.82, height * 0.48 + bobY);
        ctx.rotate(Math.sin(simTime * 0.7) * 0.04);
        ctx.globalAlpha = 0.13;
        ctx.drawImage(iconImg, -heroW / 2, -heroW / 2, heroW, heroW);
        ctx.restore();
      }

      ctx.strokeStyle = `rgba(${cachedRgb}, 0.10)`;
      ctx.lineWidth = 1;
      ctx.beginPath();
      for (let x = 0; x <= width; x += 28) {
        const wy =
          height * 0.72 +
          Math.sin(x * 0.012 + simTime * 1.5) * 10 +
          Math.cos(x * 0.006 - simTime) * 6;
        if (x === 0) ctx.moveTo(x, wy);
        else ctx.lineTo(x, wy);
      }
      ctx.stroke();
    };

    const stopLoop = () => {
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

    // En GPU Completo corre a VSync nativo (hasta 240 Hz); en Balanceado usa buffer 0.5x y ~30 FPS fuera de rAF para minimizar CPU y VRAM sin activar DisplayLink throttling.
    const minFrameMs = renderMode === 'dmabuf_balanced' ? 34 : 0;
    const bufferScale = renderMode === 'dmabuf_balanced' ? 0.5 : 1;

    const scheduleNext = () => {
      if (isDisposed || !runningLoop || isPaused()) {
        runningLoop = false;
        return;
      }
      if (minFrameMs <= 0) {
        rafId = requestAnimationFrame(tick);
      } else {
        timerId = window.setTimeout(() => {
          timerId = 0;
          if (!isDisposed && runningLoop && !isPaused()) {
            rafId = requestAnimationFrame(tick);
          }
        }, minFrameMs);
      }
    };

    const tick = (now: number) => {
      rafId = 0;
      if (isDisposed || isPaused()) {
        runningLoop = false;
        return;
      }
      const elapsed = now - lastTime;
      const dtMs = Math.min(64, Math.max(1, elapsed));
      lastTime = now;
      drawHeroArtwork(dtMs / 16.67);
      scheduleNext();
    };

    const startLoop = () => {
      if (runningLoop || isDisposed || isPaused()) return;
      runningLoop = true;
      lastTime = performance.now();
      rafId = requestAnimationFrame(tick);
    };

    const handleActivityChange = () => {
      if (isPaused()) {
        stopLoop();
        drawHeroArtwork(0);
      } else {
        startLoop();
      }
    };

    const syncSize = () => {
      if (!canvas) return;
      const rect = canvas.getBoundingClientRect();
      width = Math.max(320, Math.round(rect.width) || 720);
      height = Math.max(180, Math.round(rect.height) || 240);
      canvas.width = Math.max(160, Math.round(width * bufferScale));
      canvas.height = Math.max(90, Math.round(height * bufferScale));
      ctx.setTransform(bufferScale, 0, 0, bufferScale, 0, 0);
      drawHeroArtwork(0);
    };

    if (
      icon &&
      (icon.startsWith('http') ||
        icon.startsWith('data:image') ||
        icon.startsWith('/') ||
        icon.endsWith('.png') ||
        icon.endsWith('.webp') ||
        icon.endsWith('.svg'))
    ) {
      iconImg = new Image();
      iconImg.crossOrigin = 'anonymous';
      iconImg.onload = () => {
        iconLoaded = true;
        drawHeroArtwork(0);
      };
      iconImg.src = icon;
    }

    syncSize();
    if (!isPaused()) {
      startLoop();
    }

    const observer =
      typeof ResizeObserver !== 'undefined'
        ? new ResizeObserver(() => syncSize())
        : null;
    observer?.observe(canvas);
    window.addEventListener('resize', syncSize);
    window.addEventListener('blur', handleActivityChange);
    window.addEventListener('focus', handleActivityChange);
    document.addEventListener('visibilitychange', handleActivityChange);

    const syncAccentFromDom = () => {
      const next = readAccentRgb();
      if (next !== cachedRgb) {
        cachedRgb = next;
        rebuildGlowSprites(cachedRgb);
        drawHeroArtwork(0);
      }
    };
    const themeObserver =
      typeof MutationObserver !== 'undefined'
        ? new MutationObserver(syncAccentFromDom)
        : null;
    themeObserver?.observe(document.documentElement, {
      attributes: true,
      attributeFilter: ['style'],
    });

    return () => {
      isDisposed = true;
      stopLoop();
      themeObserver?.disconnect();
      observer?.disconnect();
      window.removeEventListener('resize', syncSize);
      window.removeEventListener('blur', handleActivityChange);
      window.removeEventListener('focus', handleActivityChange);
      document.removeEventListener('visibilitychange', handleActivityChange);
    };
  }, [icon, isGameRunning, reduced, renderMode, paused]);

  return (
    <canvas
      ref={canvasRef}
      aria-hidden="true"
      style={{ contain: 'strict' }}
      className={`absolute inset-0 w-full h-full pointer-events-none select-none ${className}`}
    />
  );
};
