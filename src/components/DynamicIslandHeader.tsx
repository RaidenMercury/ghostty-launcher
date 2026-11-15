import React, { useEffect, useRef, useState } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import {
  Gamepad2,
  Compass,
  Package,
  Settings,
  Plus,
  X,
  Square,
  Terminal,
  Download,
  ChevronDown,
  Check,
  Users,
} from 'lucide-react';
import { Instance, Account } from '../types';
import { GhosttyMascot, MascotMood } from './GhosttyMascot';
import { InstanceIcon } from './InstanceIcon';
import { PlayerHead, getAccountAvatarUrl } from './PlayerHead';
import { useI18n } from '../utils/i18n';
import { getOverlayTransition, useMotionEngine, WORKBENCH_EASE } from '../motion/MotionEngine';

export { getAccountAvatarUrl };
export type MainTabId = 'instances' | 'discover' | 'mods' | 'settings';

export interface LiveActivityInfo {
  mode: 'idle' | 'downloading' | 'playing';
  title: string;
  subtitle?: string;
  progress?: number;
  elapsedSeconds?: number;
}

interface DynamicIslandHeaderProps {
  currentTab: MainTabId;
  onTabChange: (tab: MainTabId) => void;
  activeInstance: Instance | null;
  activeAccount: Account | null;
  accounts: Account[];
  onSelectAccount: (accountId: string) => void;
  onOpenAccounts: () => void;
  onOpenCreateInstance: () => void;
  isIslandExpanded: boolean;
  setIsIslandExpanded: (val: boolean) => void;
  liveActivity: LiveActivityInfo;
  onStopGame: () => void;
  onOpenLogs: () => void;
  mascotMood: MascotMood;
  onTriggerMascotReaction: () => void;
}

function formatElapsed(secs: number = 0): string {
  const m = Math.floor(secs / 60);
  const s = secs % 60;
  return `${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`;
}

export const DynamicIslandHeader: React.FC<DynamicIslandHeaderProps> = ({
  currentTab,
  onTabChange,
  activeInstance,
  activeAccount,
  accounts,
  onSelectAccount,
  onOpenAccounts,
  onOpenCreateInstance,
  isIslandExpanded,
  setIsIslandExpanded,
  liveActivity,
  onStopGame,
  onOpenLogs,
  mascotMood,
  onTriggerMascotReaction,
}) => {
  const { t } = useI18n();
  const { reduced } = useMotionEngine();
  const [hoveredTab, setHoveredTab] = useState<MainTabId | null>(null);
  const [accountMenuOpen, setAccountMenuOpen] = useState(false);
  const accountMenuRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (!accountMenuOpen) return;
    const onPointerDown = (e: MouseEvent) => {
      if (accountMenuRef.current && !accountMenuRef.current.contains(e.target as Node)) {
        setAccountMenuOpen(false);
      }
    };
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') setAccountMenuOpen(false);
    };
    window.addEventListener('mousedown', onPointerDown);
    window.addEventListener('keydown', onKeyDown);
    return () => {
      window.removeEventListener('mousedown', onPointerDown);
      window.removeEventListener('keydown', onKeyDown);
    };
  }, [accountMenuOpen]);

  const tabs = [
    { id: 'instances', label: t.nav_instances, icon: Gamepad2 },
    { id: 'discover', label: t.nav_discover, icon: Compass },
    { id: 'mods', label: t.nav_content, icon: Package },
    { id: 'settings', label: t.nav_settings, icon: Settings },
  ] as const;

  const showCloseBtn = isIslandExpanded && currentTab !== 'instances';
  const showLiveActivity = liveActivity.mode !== 'idle';

  const handleTabClick = (tabId: MainTabId) => {
    if (tabId === 'instances') {
      onTabChange('instances');
      setIsIslandExpanded(false);
    } else if (currentTab === tabId && isIslandExpanded) {
      onTabChange('instances');
      setIsIslandExpanded(false);
    } else {
      onTabChange(tabId);
      setIsIslandExpanded(true);
    }
  };

  return (
    <header className="relative z-40 w-full pt-3.5 pb-2 px-5 sm:px-7 flex items-center justify-between gap-4 shrink-0 pointer-events-none">
      {/* Marca limpia sin recuadro */}
      <div className="flex items-center gap-3.5 shrink-0 pointer-events-auto">
        <GhosttyMascot mood={mascotMood} size="sm" onClick={onTriggerMascotReaction} />
        <div className="hidden md:flex items-center">
          <h1 className="heading-display font-extrabold text-lg sm:text-xl tracking-tight text-ghost-50 leading-none">
            GHOSTTY <span className="text-[var(--accent)]">LAUNCHER</span>
          </h1>
        </div>
      </div>

      {/* Isla Dinámica ampliada: solo iconos + transición spring por pestaña + etiqueta flotante en hover */}
      <nav
        aria-label="Navegación principal"
        className="pointer-events-auto relative flex items-center h-14 px-3 rounded-full bg-[var(--bg-surface)]/95 border border-white/[0.09] shadow-[0_8px_20px_-6px_rgba(0,0,0,0.75)]"
      >
        <div className="flex items-center gap-1.5 shrink-0">
          {tabs.map((tab) => {
            const Icon = tab.icon;
            const isActive =
              currentTab === tab.id && (tab.id === 'instances' || isIslandExpanded);
            const isHovered = hoveredTab === tab.id;

            return (
              <div
                key={tab.id}
                className="relative flex items-center justify-center"
                onMouseEnter={() => setHoveredTab(tab.id)}
                onMouseLeave={() => setHoveredTab((prev) => (prev === tab.id ? null : prev))}
              >
                <motion.button
                  type="button"
                  onClick={() => handleTabClick(tab.id)}
                  onFocus={() => setHoveredTab(tab.id)}
                  onBlur={() => setHoveredTab((prev) => (prev === tab.id ? null : prev))}
                  aria-label={tab.label}
                  whileHover={reduced ? undefined : { scale: 1.07 }}
                  whileTap={reduced ? undefined : { scale: 0.94 }}
                  className={`relative z-10 w-12 h-10 rounded-full flex items-center justify-center transition-colors ${
                    isActive
                      ? 'text-[var(--accent-fg)]'
                      : 'text-ghost-300 hover:text-ghost-50'
                  }`}
                >
                  {isActive && (
                    <motion.span
                      layoutId="dynamic-island-active-pill"
                      transition={
                        reduced
                          ? { duration: 0.08 }
                          : { type: 'spring', stiffness: 460, damping: 32 }
                      }
                      className="absolute inset-0 rounded-full bg-[var(--accent)] shadow-[0_6px_18px_-4px_var(--accent-glow)] -z-10"
                    />
                  )}
                  <Icon className="w-[19px] h-[19px] shrink-0" />
                </motion.button>

                <AnimatePresence>
                  {isHovered && (
                    <div className="pointer-events-none absolute top-[calc(100%+10px)] left-1/2 -translate-x-1/2 z-50">
                      <motion.div
                        initial={reduced ? { opacity: 0 } : { opacity: 0, y: -4, scale: 0.92 }}
                        animate={{ opacity: 1, y: 0, scale: 1 }}
                        exit={reduced ? { opacity: 0 } : { opacity: 0, y: -3, scale: 0.94 }}
                        transition={{ duration: reduced ? 0.06 : 0.16, ease: WORKBENCH_EASE }}
                        className="px-3 py-1 rounded-full bg-[var(--bg-elevated)] border border-white/[0.12] shadow-md text-xs font-semibold text-ghost-50 whitespace-nowrap"
                      >
                        {tab.label}
                      </motion.div>
                    </div>
                  )}
                </AnimatePresence>
              </div>
            );
          })}
        </div>

        <AnimatePresence initial={false}>
          {showLiveActivity && (
            <motion.div
              key="live-activity"
              initial={reduced ? { opacity: 0, width: 0, marginLeft: 0 } : { opacity: 0, width: 0, marginLeft: 0, x: -6 }}
              animate={{ opacity: 1, width: 'auto', marginLeft: 6, x: 0 }}
              exit={reduced ? { opacity: 0, width: 0, marginLeft: 0 } : { opacity: 0, width: 0, marginLeft: 0, x: -6 }}
              transition={{ duration: reduced ? 0.08 : 0.24, ease: WORKBENCH_EASE }}
              className="flex items-center gap-3 pl-3.5 pr-1 border-l border-white/[0.08] whitespace-nowrap overflow-hidden shrink-0"
            >
              {liveActivity.mode === 'downloading' ? (
                <>
                  <Download className="w-4 h-4 text-[var(--accent)] shrink-0 animate-pulse" />
                  <div className="w-[156px]">
                    <div className="flex items-center justify-between text-[11px] leading-tight">
                      <span className="text-ghost-100 truncate max-w-[114px]">
                        {liveActivity.title}
                      </span>
                      <span className="text-[var(--accent)] font-semibold tabular-nums">
                        {liveActivity.progress ?? 0}%
                      </span>
                    </div>
                    <div className="w-full h-1.5 rounded-full bg-white/10 overflow-hidden mt-1.5">
                      <div
                        style={{
                          width: `${Math.max(4, Math.min(100, liveActivity.progress ?? 0))}%`,
                          transition: 'width 160ms ease-out',
                        }}
                        className="h-full bg-[var(--accent)] rounded-full"
                      />
                    </div>
                  </div>
                </>
              ) : (
                <>
                  <div className="w-6 h-6 rounded-full overflow-hidden shrink-0">
                    <InstanceIcon icon={activeInstance?.icon} />
                  </div>
                  <div className="text-left leading-tight">
                    <div className="flex items-center gap-1.5">
                      <span className="w-2 h-2 rounded-full bg-emerald-400 shrink-0" />
                      <span className="text-xs font-semibold text-ghost-50 truncate max-w-[110px]">
                        {liveActivity.title}
                      </span>
                    </div>
                    <span className="text-[10px] text-ghost-400 tabular-nums block">
                      {t.in_game} · {formatElapsed(liveActivity.elapsedSeconds)}
                    </span>
                  </div>
                  <div className="flex items-center gap-1 ml-1 shrink-0">
                    <button
                      type="button"
                      onClick={onOpenLogs}
                      className="h-7 px-2.5 rounded-full bg-white/[0.06] hover:bg-white/[0.12] text-ghost-100 text-[11px] flex items-center gap-1 transition-colors"
                      title={t.btn_console_logs}
                    >
                      <Terminal className="w-3 h-3" />
                      <span className="hidden lg:inline">Logs</span>
                    </button>
                    <button
                      type="button"
                      onClick={onStopGame}
                      className="h-7 px-2.5 rounded-full bg-red-500/20 hover:bg-red-500/35 text-red-200 text-[11px] font-semibold flex items-center gap-1 transition-colors"
                      title={t.ctx_stop_instance}
                    >
                      <Square className="w-2.5 h-2.5 fill-current" />
                      <span>{t.nav_instances === 'Instances' ? 'Stop' : 'Detener'}</span>
                    </button>
                  </div>
                </>
              )}
            </motion.div>
          )}
        </AnimatePresence>

        <AnimatePresence initial={false}>
          {showCloseBtn && (
            <motion.button
              key="island-close-btn"
              type="button"
              initial={
                reduced
                  ? { opacity: 0, width: 0, marginLeft: 0 }
                  : { opacity: 0, scale: 0.65, width: 0, marginLeft: 0 }
              }
              animate={{ opacity: 1, scale: 1, width: 32, marginLeft: 6 }}
              exit={
                reduced
                  ? { opacity: 0, width: 0, marginLeft: 0 }
                  : { opacity: 0, scale: 0.65, width: 0, marginLeft: 0 }
              }
              transition={{ duration: reduced ? 0.08 : 0.24, ease: WORKBENCH_EASE }}
              onClick={() => {
                setIsIslandExpanded(false);
                onTabChange('instances');
              }}
              className="h-8 rounded-full bg-white/[0.06] hover:bg-white/[0.14] text-ghost-300 hover:text-ghost-50 flex items-center justify-center shrink-0 overflow-hidden transition-colors"
              title="Cerrar panel (Esc)"
            >
              <X className="w-4 h-4 shrink-0" />
            </motion.button>
          )}
        </AnimatePresence>
      </nav>

      {/* Acciones rápidas derecha desplazadas ligeramente a la izquierda + selector rápido de cuentas */}
      <div className="flex items-center gap-2.5 mr-2 sm:mr-5 shrink-0 pointer-events-auto">
        <button
          type="button"
          onClick={onOpenCreateInstance}
          className="btn-tactile h-10 px-4 rounded-full bg-[var(--bg-surface)]/90 border border-white/[0.08] hover:border-white/[0.16] flex items-center gap-2 text-xs font-medium text-ghost-100 shadow-lg"
          title="Crear una nueva instancia de Minecraft"
        >
          <Plus className="w-3.5 h-3.5 text-[var(--accent)] shrink-0" />
          <span className="hidden sm:inline whitespace-nowrap">{t.nav_new_instance}</span>
        </button>

        <div ref={accountMenuRef} className="relative">
          <div
            className={`h-10 rounded-full bg-[var(--bg-surface)]/90 border flex items-center text-xs font-medium text-ghost-100 min-w-0 shadow-lg transition-colors overflow-hidden ${
              accountMenuOpen
                ? 'border-[var(--accent)] ring-2 ring-[var(--accent)]/35'
                : 'border-white/[0.08] hover:border-white/[0.16]'
            }`}
          >
            <button
              type="button"
              onClick={() => {
                setAccountMenuOpen(false);
                onOpenAccounts();
              }}
              className="h-full pl-3.5 pr-2 flex items-center gap-2 hover:bg-white/[0.06] transition-colors min-w-0 cursor-pointer"
              title="Abrir gestor de cuentas, skins y recarga de sesión"
            >
              <span className="max-w-[125px] truncate whitespace-nowrap">
                {activeAccount ? activeAccount.username : 'Sin Cuenta'}
              </span>
              <div className="w-7 h-7 rounded-full overflow-hidden bg-black/30 flex items-center justify-center shrink-0">
                <PlayerHead account={activeAccount} size={28} />
              </div>
            </button>

            <button
              type="button"
              onClick={() => setAccountMenuOpen((prev) => !prev)}
              className="h-full pl-2 pr-3 border-l border-white/[0.08] flex items-center justify-center text-ghost-300 hover:text-ghost-50 hover:bg-white/[0.08] transition-colors shrink-0 cursor-pointer"
              title="Cambio rápido de cuenta"
              aria-label="Cambio rápido de cuenta"
              aria-expanded={accountMenuOpen}
              aria-haspopup="menu"
            >
              <ChevronDown
                className={`w-3.5 h-3.5 shrink-0 transition-transform duration-150 ${
                  accountMenuOpen ? 'rotate-180 text-[var(--accent)]' : ''
                }`}
              />
            </button>
          </div>

          <AnimatePresence>
            {accountMenuOpen && (
              <motion.div
                role="menu"
                initial={reduced ? { opacity: 0 } : { opacity: 0, y: 4, scale: 0.98 }}
                animate={{ opacity: 1, y: 0, scale: 1 }}
                exit={{ opacity: 0, y: 2, scale: 0.98 }}
                transition={getOverlayTransition(reduced)}
                className="absolute right-0 top-full mt-2 w-64 p-1.5 workbench-panel shadow-lg z-50 select-none"
              >
                <div className="px-2.5 py-1.5 text-[10px] uppercase tracking-wider font-semibold text-ghost-400 border-b glass-divider mb-1 flex items-center justify-between">
                  <span>{t.nav_instances === 'Instances' ? 'Quick account switch' : 'Cambio rápido de cuenta'}</span>
                  <span className="text-[10px] text-ghost-400 tabular-nums">{accounts.length}</span>
                </div>

                <div className="max-h-56 overflow-y-auto space-y-0.5 pr-0.5">
                  {accounts.length === 0 ? (
                    <div className="px-2.5 py-2 text-xs text-ghost-400 text-center">
                      {t.nav_instances === 'Instances' ? 'No accounts added' : 'No hay cuentas añadidas'}
                    </div>
                  ) : (
                    accounts.map((acc) => {
                      const isCurrent = acc.id === activeAccount?.id;
                      const providerLabel =
                        acc.account_type === 'Microsoft'
                          ? 'Microsoft'
                          : acc.account_type === 'ElyBy'
                            ? 'Ely.by'
                            : 'Offline';
                      return (
                        <button
                          key={acc.id}
                          type="button"
                          role="menuitem"
                          onClick={() => {
                            if (!isCurrent) onSelectAccount(acc.id);
                            setAccountMenuOpen(false);
                          }}
                          className={`w-full px-2.5 py-1.5 rounded-lg text-xs flex items-center justify-between gap-2 transition-colors text-left ${
                            isCurrent
                              ? 'bg-[var(--accent-soft)] border border-[var(--accent-border)] text-ghost-50 font-semibold'
                              : 'hover:bg-white/[0.07] text-ghost-200 hover:text-ghost-50 border border-transparent'
                          }`}
                        >
                          <div className="flex items-center gap-2.5 min-w-0">
                            <div className="w-6 h-6 rounded-md overflow-hidden bg-black/30 shrink-0 flex items-center justify-center">
                              <PlayerHead account={acc} size={24} />
                            </div>
                            <div className="min-w-0">
                              <div className="truncate">{acc.username}</div>
                              <div className="text-[10px] text-ghost-400 font-normal leading-tight">
                                {providerLabel}
                              </div>
                            </div>
                          </div>
                          {isCurrent && <Check className="w-3.5 h-3.5 text-[var(--accent)] shrink-0" />}
                        </button>
                      );
                    })
                  )}
                </div>

                <div className="pt-1 mt-1 border-t glass-divider">
                  <button
                    type="button"
                    onClick={() => {
                      setAccountMenuOpen(false);
                      onOpenAccounts();
                    }}
                    className="w-full px-2.5 py-1.5 rounded-lg text-xs text-ghost-200 hover:text-ghost-50 hover:bg-white/[0.07] flex items-center gap-2 transition-colors"
                  >
                    <Users className="w-3.5 h-3.5 text-[var(--accent)] shrink-0" />
                    <span>
                      {t.nav_instances === 'Instances'
                        ? 'Manage accounts & skins...'
                        : 'Gestionar cuentas y skins...'}
                    </span>
                  </button>
                </div>
              </motion.div>
            )}
          </AnimatePresence>
        </div>
      </div>
    </header>
  );
};
