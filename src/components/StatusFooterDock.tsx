import React, { useState, useEffect } from 'react';
import { CircleDot, Cpu, HardDrive, RefreshCw, ShieldCheck } from 'lucide-react';
import { Account, Instance } from '../types';
import { useI18n } from '../utils/i18n';

interface StatusFooterDockProps {
  activeInstance: Instance | null;
  activeAccount: Account | null;
  isGameRunning: boolean;
  onOpenAccountModal: () => void;
  onRefreshSession?: () => Promise<void>;
  onOpenLogs: () => void;
}

export const StatusFooterDock: React.FC<StatusFooterDockProps> = ({
  activeInstance,
  activeAccount,
  isGameRunning,
  onOpenAccountModal,
  onRefreshSession,
  onOpenLogs,
}) => {
  const { language } = useI18n();
  const [pulseState, setPulseState] = useState<'ok' | 'idle' | 'warn'>('idle');
  const [refreshing, setRefreshing] = useState(false);

  useEffect(() => {
    if (isGameRunning) {
      setPulseState('ok');
    } else if (activeAccount) {
      setPulseState('idle');
    } else {
      setPulseState('warn');
    }
  }, [isGameRunning, activeAccount]);

  const isHorizon = activeInstance?.loader?.toLowerCase() === 'horizon';

  return (
    <footer className="relative z-30 w-full px-6 py-2 bg-[var(--bg-surface)] border-t border-white/[0.08] flex items-center justify-between text-xs text-ghost-400 select-none">
      <div className="flex items-center gap-4 min-w-0">
        <button
          onClick={onOpenLogs}
          className="flex items-center gap-2 hover:text-ghost-100 transition-colors shrink-0"
        >
          <span
            className={`w-2 h-2 rounded-full ${
              pulseState === 'ok'
                ? 'bg-emerald-400'
                : pulseState === 'warn'
                ? 'bg-amber-400'
                : 'bg-[var(--accent)]'
            }`}
          />
          <span className="font-medium">
            {isGameRunning
              ? language === 'es'
                ? 'Sesión en ejecución'
                : 'Running session'
              : activeInstance
              ? `${activeInstance.name} · ${activeInstance.mc_version}`
              : language === 'es'
              ? 'Sin instancia activa'
              : 'No active instance'}
          </span>
        </button>

        {activeInstance && (
          <div className="hidden sm:flex items-center gap-3 text-ghost-400 border-l border-white/[0.08] pl-4 tabular-nums">
            <span className="flex items-center gap-1 capitalize">
              <Cpu className="w-3 h-3 text-[var(--accent)]" />
              {isHorizon ? 'Horizon (Rust)' : activeInstance.loader}
            </span>
            {!isHorizon && (
              <span className="flex items-center gap-1">
                <HardDrive className="w-3 h-3" />
                {Math.round(activeInstance.memory_max_mb / 1024)} GB RAM
              </span>
            )}
          </div>
        )}
      </div>

      <div className="flex items-center gap-3 shrink-0">
        {onRefreshSession && (
          <button
            type="button"
            disabled={refreshing}
            onClick={async () => {
              if (refreshing) return;
              setRefreshing(true);
              try {
                await onRefreshSession();
              } finally {
                setRefreshing(false);
              }
            }}
            className="btn-tactile flex items-center gap-1 px-2 py-0.5 rounded-full bg-white/[0.05] hover:bg-white/[0.11] text-[11px] text-ghost-300 hover:text-[var(--accent)] disabled:opacity-50"
            title={
              language === 'es'
                ? 'Recargar sesión manualmente (renueva el token sin reiniciar el launcher)'
                : 'Reload session manually'
            }
          >
            <RefreshCw className={`w-3 h-3 ${refreshing ? 'animate-spin text-[var(--accent)]' : ''}`} />
            <span className="hidden sm:inline">
              {refreshing ? 'Recargando' : 'Recargar sesión'}
            </span>
          </button>
        )}

        <button
          onClick={onOpenAccountModal}
          className="flex items-center gap-1.5 hover:text-ghost-100 transition-colors"
        >
          {activeAccount?.account_type === 'Microsoft' ? (
            <ShieldCheck className="w-3.5 h-3.5 text-emerald-400" />
          ) : (
            <CircleDot className="w-3.5 h-3.5 text-[var(--accent)]" />
          )}
          <span className="text-ghost-200 font-medium">
            {activeAccount
              ? activeAccount.username
              : language === 'es'
              ? 'Sin cuenta activa'
              : 'No active account'}
          </span>
          {activeAccount && (
            <span className="text-[10px] px-1.5 py-0.5 rounded bg-white/[0.06] text-ghost-400">
              {activeAccount.account_type}
            </span>
          )}
        </button>

        <span className="text-ghost-400 hidden md:inline tabular-nums">
          Ghostty {language === 'es' ? 'v0.1.2' : '0.1.2'}
        </span>
      </div>
    </footer>
  );
};
