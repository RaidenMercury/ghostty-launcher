import React, { useState } from 'react';
import { AnimatePresence } from 'framer-motion';
import { X, Terminal, Copy, Trash2, Square, Stethoscope, Wrench, CheckCircle2, Loader2, Info } from 'lucide-react';
import { useI18n } from '../utils/i18n';
import { OverlayLayer } from './OverlayLayer';
import { api } from '../services/api';
import { CrashAnalysisResult, CrashDiagnosis } from '../types';

interface GameLogsModalProps {
  isOpen: boolean;
  instanceId?: string;
  instanceName: string;
  instanceLoader?: string;
  logs: string[];
  isRunning: boolean;
  onClose: () => void;
  onClearLogs: () => void;
  onStopGame: () => void;
  onApplyCrashAction?: (diagnosis: CrashDiagnosis) => Promise<void>;
}

export const GameLogsModal: React.FC<GameLogsModalProps> = ({
  isOpen,
  instanceId,
  instanceName,
  instanceLoader,
  logs,
  isRunning,
  onClose,
  onClearLogs,
  onStopGame,
  onApplyCrashAction,
}) => {
  const { t, language } = useI18n();
  const [diagnosing, setDiagnosing] = useState(false);
  const [analysis, setAnalysis] = useState<CrashAnalysisResult | null>(null);
  const [diagError, setDiagError] = useState<string | null>(null);
  const [applyingId, setApplyingId] = useState<string | null>(null);

  const handleCopy = () => {
    navigator.clipboard?.writeText(logs.join('\n'));
  };

  const handleDiagnose = async () => {
    if (!instanceId) return;
    setDiagnosing(true);
    setDiagError(null);
    try {
      const res = await api.analyzeInstanceCrash(instanceId);
      setAnalysis(res);
    } catch (e: any) {
      setDiagError(e?.message || String(e));
    } finally {
      setDiagnosing(false);
    }
  };

  const handleApplyFix = async (diag: CrashDiagnosis) => {
    if (!onApplyCrashAction) return;
    setApplyingId(diag.id);
    try {
      await onApplyCrashAction(diag);
    } finally {
      setApplyingId(null);
    }
  };

  const isHorizon = instanceLoader?.toLowerCase() === 'horizon';

  return (
    <AnimatePresence>
      {isOpen && (
        <OverlayLayer
          onClose={onClose}
          tier="modal"
          maxWidthClass="max-w-3xl"
          ariaLabel={`${t.logs_modal_title} ${instanceName}`}
          className="max-h-[84vh] flex flex-col text-ghost-100 overflow-hidden"
        >
          <div className="flex flex-wrap items-center justify-between gap-3 px-5 py-4 border-b border-white/[0.08]">
            <div className="flex items-center gap-2.5 min-w-0">
              <Terminal className="w-4 h-4 text-[var(--accent)] shrink-0" />
              <div className="min-w-0">
                <h3 className="heading-display text-base font-bold text-ghost-50 truncate">
                  {t.logs_modal_title} · {instanceName}
                </h3>
                <p className="text-[11px] text-ghost-400">
                  {isRunning
                    ? language === 'es'
                      ? 'Proceso activo en ejecución'
                      : 'Process running'
                    : language === 'es'
                    ? 'Proceso finalizado'
                    : 'Process terminated'}
                </p>
              </div>
            </div>

            <div className="flex items-center gap-2 flex-wrap">
              {instanceId && !isHorizon && (
                <button
                  onClick={handleDiagnose}
                  disabled={diagnosing}
                  className="px-2.5 py-1.5 btn-ghost text-xs font-medium flex items-center gap-1.5 text-ghost-100 border-[var(--accent-border)]"
                >
                  {diagnosing ? (
                    <Loader2 className="w-3.5 h-3.5 animate-spin text-[var(--accent)]" />
                  ) : (
                    <Stethoscope className="w-3.5 h-3.5 text-[var(--accent)]" />
                  )}
                  <span>{language === 'es' ? 'Diagnosticar' : 'Crash Doctor'}</span>
                </button>
              )}
              <button
                onClick={handleCopy}
                className="px-2.5 py-1.5 btn-ghost text-xs font-medium flex items-center gap-1.5"
              >
                <Copy className="w-3.5 h-3.5" />
                <span>{t.acc_copy}</span>
              </button>
              <button
                onClick={() => {
                  onClearLogs();
                  setAnalysis(null);
                }}
                className="px-2.5 py-1.5 btn-ghost text-xs font-medium flex items-center gap-1.5"
              >
                <Trash2 className="w-3.5 h-3.5" />
                <span>{language === 'es' ? 'Limpiar' : 'Clear'}</span>
              </button>
              {isRunning && (
                <button
                  onClick={onStopGame}
                  className="px-3 py-1.5 rounded-control bg-red-500/20 hover:bg-red-500/30 border border-red-500/40 text-red-300 text-xs font-semibold flex items-center gap-1.5"
                >
                  <Square className="w-3 h-3 fill-current" />
                  <span>{language === 'es' ? 'Detener' : 'Stop'}</span>
                </button>
              )}
              <button
                onClick={onClose}
                className="p-1.5 btn-ghost text-ghost-300 hover:text-ghost-50"
              >
                <X className="w-4 h-4" />
              </button>
            </div>
          </div>

          {isHorizon && (
            <div className="px-5 py-2.5 bg-white/[0.02] border-b border-white/[0.08] flex items-center gap-2 text-xs text-ghost-300">
              <Info className="w-3.5 h-3.5 text-[var(--accent)] shrink-0" />
              <span>
                Instancia Horizon (Rust nativo): aquí se muestran stdout/stderr del binario sin analizador de JVM.
              </span>
            </div>
          )}

          {diagError && (
            <div className="px-5 py-2.5 bg-red-500/10 border-b border-red-500/25 text-xs text-red-300">
              {diagError}
            </div>
          )}

          {analysis && (
            <div className="px-5 py-3.5 bg-black/25 border-b border-white/[0.08] space-y-2.5 max-h-56 overflow-y-auto">
              <div className="flex items-center justify-between text-xs">
                <span className="font-semibold text-ghost-100">
                  Diagnóstico local {analysis.source_file ? `(${analysis.source_file})` : ''}
                </span>
                <button
                  onClick={() => setAnalysis(null)}
                  className="text-[11px] text-ghost-400 hover:text-ghost-200"
                >
                  Ocultar
                </button>
              </div>
              {!analysis.supported ? (
                <p className="text-xs text-ghost-300">{analysis.reason_if_unsupported}</p>
              ) : analysis.diagnoses.length === 0 ? (
                <div className="flex items-center gap-2 text-xs text-emerald-300">
                  <CheckCircle2 className="w-4 h-4 shrink-0" />
                  <span>No se encontraron firmas de crash conocidas en el último registro.</span>
                </div>
              ) : (
                analysis.diagnoses.map((d) => (
                  <div
                    key={d.id}
                    className="p-3 workbench-surface border-white/10 space-y-1.5"
                  >
                    <div className="flex items-center justify-between gap-2">
                      <span className="text-xs font-semibold text-ghost-50">{d.title}</span>
                      <span className="text-[10px] px-2 py-0.5 rounded bg-white/5 text-ghost-300 tabular-nums">
                        Confianza {d.score}%
                      </span>
                    </div>
                    <p className="text-[11px] text-ghost-300 leading-relaxed">{d.summary}</p>
                    {d.evidence && (
                      <div className="p-2 rounded bg-black/40 border border-white/[0.06] font-mono text-[10px] text-amber-200/90 break-all">
                        {d.evidence}
                      </div>
                    )}
                    {d.action_kind !== 'none' && d.action_label && onApplyCrashAction && (
                      <div className="pt-1">
                        <button
                          onClick={() => handleApplyFix(d)}
                          disabled={applyingId === d.id}
                          className="px-3 py-1.5 glass-button-primary text-[11px] font-semibold inline-flex items-center gap-1.5"
                        >
                          {applyingId === d.id ? (
                            <Loader2 className="w-3 h-3 animate-spin" />
                          ) : (
                            <Wrench className="w-3 h-3" />
                          )}
                          <span>{d.action_label}</span>
                        </button>
                      </div>
                    )}
                  </div>
                ))
              )}
            </div>
          )}

          <div className="flex-1 overflow-y-auto p-5 font-mono text-[11px] space-y-1.5 bg-[#090b0e] select-text">
            {logs.length === 0 ? (
              <p className="text-ghost-400 italic">{t.logs_empty}</p>
            ) : (
              logs.map((line, idx) => (
                <div
                  key={idx}
                  className={`leading-relaxed break-all ${
                    line.includes('[WARN]')
                      ? 'text-amber-300'
                      : line.includes('[ERROR]')
                      ? 'text-red-400'
                      : line.includes('[SUCCESS]')
                      ? 'text-emerald-400'
                      : 'text-ghost-200'
                  }`}
                >
                  {line}
                </div>
              ))
            )}
          </div>
        </OverlayLayer>
      )}
    </AnimatePresence>
  );
};
