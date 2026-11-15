import React, { useEffect, useRef, useState } from 'react';
import { AnimatePresence } from 'framer-motion';
import { AlertTriangle, Trash2, X } from 'lucide-react';
import { useI18n } from '../utils/i18n';
import { OverlayLayer } from './OverlayLayer';

export interface ConfirmModalProps {
  isOpen: boolean;
  title: string;
  description: string;
  confirmLabel?: string;
  cancelLabel?: string;
  variant?: 'danger' | 'warning' | 'default';
  icon?: React.ReactNode;
  inputConfig?: {
    label?: string;
    placeholder?: string;
    defaultValue?: string;
  };
  onConfirm: (inputValue?: string) => void;
  onClose: () => void;
}

export const ConfirmModal: React.FC<ConfirmModalProps> = ({
  isOpen,
  title,
  description,
  confirmLabel,
  cancelLabel,
  variant = 'default',
  icon,
  inputConfig,
  onConfirm,
  onClose,
}) => {
  const { t, language } = useI18n();
  const effectiveConfirmLabel = confirmLabel || (language === 'es' ? 'Confirmar' : 'Confirm');
  const effectiveCancelLabel = cancelLabel || t.acc_cancel;
  const [val, setVal] = useState(inputConfig?.defaultValue || '');
  const inputRef = useRef<HTMLInputElement>(null);

  useEffect(() => {
    if (isOpen) {
      setVal(inputConfig?.defaultValue || '');
      if (inputConfig) {
        setTimeout(() => {
          inputRef.current?.focus();
          inputRef.current?.select();
        }, 40);
      }
    }
  }, [isOpen, inputConfig]);

  useEffect(() => {
    if (!isOpen) return;
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Enter' && !e.shiftKey) {
        if (inputConfig && !val.trim()) return;
        e.preventDefault();
        onConfirm(inputConfig ? val.trim() : undefined);
      }
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [isOpen, val, inputConfig, onConfirm]);

  const isDanger = variant === 'danger';

  return (
    <AnimatePresence>
      {isOpen && (
        <OverlayLayer
          onClose={onClose}
          tier="critical"
          maxWidthClass="max-w-md"
          ariaLabel={title}
          className={`p-6 text-ghost-100 ${isDanger ? 'border-red-500/35' : ''}`}
        >
          <div className="relative flex items-start gap-4">
            <div
              className={`w-10 h-10 rounded-control shrink-0 flex items-center justify-center border ${
                isDanger
                  ? 'bg-red-500/15 border-red-500/30 text-red-400'
                  : 'bg-white/[0.04] border-white/10 text-ghost-200'
              }`}
            >
              {icon ? icon : isDanger ? <Trash2 className="w-5 h-5" /> : <AlertTriangle className="w-5 h-5 text-amber-400" />}
            </div>

            <div className="flex-1 min-w-0 pr-7">
              <h3 className="heading-display text-lg font-bold text-ghost-50 tracking-tight">
                {title}
              </h3>
              <p className="mt-1 text-xs text-ghost-300 leading-relaxed">{description}</p>

              {inputConfig && (
                <div className="mt-4">
                  {inputConfig.label && (
                    <label className="block text-xs font-medium text-ghost-300 mb-1.5">
                      {inputConfig.label}
                    </label>
                  )}
                  <input
                    ref={inputRef}
                    type="text"
                    value={val}
                    onChange={(e) => setVal(e.target.value)}
                    placeholder={inputConfig.placeholder}
                    className="w-full px-3 py-2 input-ghost text-xs text-ghost-100"
                  />
                </div>
              )}
            </div>

            <button
              onClick={onClose}
              className="p-1.5 btn-ghost text-ghost-400 hover:text-ghost-100 absolute top-0 right-0"
              title="Cerrar"
            >
              <X className="w-4 h-4" />
            </button>
          </div>

          <div className="mt-6 flex items-center justify-end gap-2">
            <button onClick={onClose} className="px-4 py-2 btn-ghost text-xs font-medium">
              {effectiveCancelLabel}
            </button>
            <button
              onClick={() => onConfirm(inputConfig ? val.trim() : undefined)}
              disabled={inputConfig ? !val.trim() : false}
              className={`px-4 py-2 text-xs font-semibold rounded-control flex items-center gap-1.5 disabled:opacity-50 disabled:cursor-not-allowed transition-colors ${
                isDanger
                  ? 'bg-red-500/20 hover:bg-red-500/30 border border-red-500/40 text-red-300'
                  : 'glass-button-primary'
              }`}
            >
              {effectiveConfirmLabel}
            </button>
          </div>
        </OverlayLayer>
      )}
    </AnimatePresence>
  );
};
