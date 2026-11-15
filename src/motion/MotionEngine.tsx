import React, { createContext, useContext, useEffect, useMemo, useState } from 'react';
import { MotionConfig } from 'framer-motion';

export type MotionPreference = 'auto' | 'fluid' | 'minimal';
export type EffectiveMotionMode = 'fluid' | 'minimal';

export const WORKBENCH_EASE: [number, number, number, number] = [0.16, 1, 0.3, 1];

export const MOTION_DURATIONS = {
  micro: 0.12,
  panel: 0.18,
  overlay: 0.15,
} as const;

interface MotionContextValue {
  preference: MotionPreference;
  effectiveMode: EffectiveMotionMode;
  reduced: boolean;
}

const MotionContext = createContext<MotionContextValue>({
  preference: 'auto',
  effectiveMode: 'fluid',
  reduced: false,
});

export function useMotionEngine(): MotionContextValue {
  return useContext(MotionContext);
}

interface MotionProviderProps {
  preference: MotionPreference;
  children: React.ReactNode;
}

/**
 * Motor de animaciones unificado del launcher.
 * Respeta precedencia explícita:
 * - `'fluid'` / `'minimal'` fijan el modo elegido por el usuario.
 * - `'auto'` sigue la preferencia `prefers-reduced-motion` del sistema operativo.
 */
export const MotionProvider: React.FC<MotionProviderProps> = ({ preference, children }) => {
  const [osReduced, setOsReduced] = useState<boolean>(() => {
    if (typeof window === 'undefined' || !window.matchMedia) return false;
    return window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  });

  useEffect(() => {
    if (typeof window === 'undefined' || !window.matchMedia) return;
    const mq = window.matchMedia('(prefers-reduced-motion: reduce)');
    const onChange = (e: MediaQueryListEvent) => setOsReduced(e.matches);
    setOsReduced(mq.matches);
    mq.addEventListener('change', onChange);
    return () => mq.removeEventListener('change', onChange);
  }, []);

  const effectiveMode: EffectiveMotionMode =
    preference === 'minimal' ? 'minimal' : preference === 'fluid' ? 'fluid' : osReduced ? 'minimal' : 'fluid';
  const reduced = effectiveMode === 'minimal';

  useEffect(() => {
    document.documentElement.dataset.motion = effectiveMode;
  }, [effectiveMode]);

  const value = useMemo<MotionContextValue>(
    () => ({ preference, effectiveMode, reduced }),
    [preference, effectiveMode, reduced]
  );

  return (
    <MotionContext.Provider value={value}>
      <MotionConfig
        reducedMotion={reduced ? 'always' : 'never'}
        transition={
          reduced
            ? { duration: 0.08, ease: 'linear' }
            : { duration: MOTION_DURATIONS.panel, ease: WORKBENCH_EASE }
        }
      >
        {children}
      </MotionConfig>
    </MotionContext.Provider>
  );
};

export function getOverlayTransition(reduced: boolean) {
  return reduced
    ? { duration: 0.08, ease: 'linear' as const }
    : { duration: MOTION_DURATIONS.overlay, ease: WORKBENCH_EASE };
}
