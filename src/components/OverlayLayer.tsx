import React, { useEffect, useRef } from 'react';
import { createPortal } from 'react-dom';
import { motion } from 'framer-motion';
import { getOverlayTransition, useMotionEngine } from '../motion/MotionEngine';

export type OverlayTier = 'drawer' | 'modal' | 'critical';

let overlaySeq = 0;
const activeOverlayStack: number[] = [];

interface OverlayLayerProps {
  onClose?: () => void;
  tier?: OverlayTier;
  maxWidthClass?: string;
  align?: 'center' | 'top';
  ariaLabel?: string;
  closeOnBackdrop?: boolean;
  className?: string;
  children: React.ReactNode;
}

const TIER_Z_CLASS: Record<OverlayTier, string> = {
  drawer: 'z-[75]',
  modal: 'z-[85]',
  critical: 'z-[110]',
};

/**
 * Capa única de superposición y desenfoque controlado para todo el launcher.
 * - Unifica WebKitGTK (CPU raster -> modo translúcido por defecto) vs WKWebView / WebView2 (blur compositado).
 * - Nunca anima `backdrop-filter` junto con `opacity` en el mismo ciclo para evitar parpadeos y picos de frame.
 * - Aísla repintados con `contain: layout paint`.
 */
export const OverlayLayer: React.FC<OverlayLayerProps> = ({
  onClose,
  tier = 'modal',
  maxWidthClass = 'max-w-lg',
  align = 'center',
  ariaLabel,
  closeOnBackdrop = true,
  className = '',
  children,
}) => {
  const { reduced } = useMotionEngine();
  const panelRef = useRef<HTMLDivElement>(null);
  const overlayIdRef = useRef<number | null>(null);
  if (overlayIdRef.current === null) {
    overlaySeq += 1;
    overlayIdRef.current = overlaySeq;
  }

  useEffect(() => {
    const id = overlayIdRef.current!;
    activeOverlayStack.push(id);

    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key !== 'Escape' || e.defaultPrevented || e.isComposing || e.repeat) return;
      if (activeOverlayStack[activeOverlayStack.length - 1] !== id) return;
      if (tier === 'critical' && !closeOnBackdrop) return;
      if (onClose) {
        e.stopPropagation();
        onClose();
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => {
      const idx = activeOverlayStack.lastIndexOf(id);
      if (idx !== -1) activeOverlayStack.splice(idx, 1);
      window.removeEventListener('keydown', onKeyDown);
    };
  }, [onClose, tier, closeOnBackdrop]);

  useEffect(() => {
    const prev = document.activeElement as HTMLElement | null;
    panelRef.current?.focus({ preventScroll: true });
    return () => {
      prev?.focus?.({ preventScroll: true });
    };
  }, []);

  const alignClass =
    align === 'top'
      ? 'items-start justify-center pt-16 px-4 pb-6'
      : 'items-center justify-center p-4 sm:p-6';

  return createPortal(
    <div
      className={`fixed inset-0 ${TIER_Z_CLASS[tier]} flex ${alignClass} overflow-y-auto overlay-scrim`}
      onClick={(e) => {
        if (closeOnBackdrop && e.target === e.currentTarget && onClose) {
          onClose();
        }
      }}
    >
      <motion.div
        ref={panelRef}
        tabIndex={-1}
        role="dialog"
        aria-modal="true"
        aria-label={ariaLabel}
        initial={reduced ? { opacity: 0 } : { opacity: 0, y: 6, scale: 0.99 }}
        animate={{ opacity: 1, y: 0, scale: 1 }}
        exit={reduced ? { opacity: 0 } : { opacity: 0, y: 4, scale: 0.99 }}
        transition={getOverlayTransition(reduced)}
        onClick={(e) => e.stopPropagation()}
        style={{ contain: 'layout style' }}
        className={`w-full ${maxWidthClass} workbench-panel outline-none ${className}`}
      >
        {children}
      </motion.div>
    </div>,
    document.body
  );
};
