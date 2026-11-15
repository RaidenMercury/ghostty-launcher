import React, { useEffect } from 'react';
import { createPortal } from 'react-dom';
import { motion, AnimatePresence } from 'framer-motion';
import {
  Play,
  Square,
  Plus,
  Upload,
  Package,
  Compass,
  Sliders,
  FolderOpen,
  UserCheck,
  Terminal,
  Palette,
  Settings,
  Star,
  StarOff,
  FolderPlus,
  Trash2,
  Copy,
  Image,
  ArrowUpCircle,
  Pin,
  PinOff,
  Power,
} from 'lucide-react';
import { Instance, ModFileInfo } from '../types';
import { THEME_PRESETS, ThemePresetId } from '../utils/theme';
import { useI18n } from '../utils/i18n';
import { useMotionEngine, WORKBENCH_EASE } from '../motion/MotionEngine';

export interface ContextMenuState {
  isOpen: boolean;
  x: number;
  y: number;
}

export interface ContentContextTarget {
  mod: ModFileInfo;
  cleanName: string;
  kindLabel: string;
  updateVersion?: string;
  isPinned: boolean;
  isUpdating: boolean;
  updatingAll: boolean;
  canToggleEnabled: boolean;
  onUpdateSingle: () => void;
  onTogglePin: () => void;
  onToggleEnabled: () => void;
  onOpenFolder: () => void;
  onCopyName: () => void;
  onDelete: () => void;
}

interface ContextMenuProps {
  menu: ContextMenuState;
  onClose: () => void;
  context?: 'instance' | 'group' | 'empty' | 'content';
  activeInstance?: Instance | null;
  isPlaying?: boolean;
  currentThemePreset?: ThemePresetId;
  contextGroup?: string | null;
  contentTarget?: ContentContextTarget | null;
  onLaunch?: () => void;
  onStopGame?: () => void;
  onOpenCreate?: () => void;
  onTriggerImportFile?: () => void;
  onOpenMods?: () => void;
  onOpenDiscover?: () => void;
  onOpenInstanceSettings?: () => void;
  onOpenInstanceFolder?: () => void;
  onOpenAccountsAndSkins?: () => void;
  onOpenLogs?: () => void;
  onCycleTheme?: () => void;
  onOpenGlobalSettings?: () => void;
  onToggleFavorite?: () => void;
  onAddToGroup?: () => void;
  onDeleteInstance?: () => void;
  onDuplicateInstance?: () => void;
  onChangeIcon?: () => void;
  onRenameGroup?: () => void;
  onDeleteGroup?: () => void;
}

interface MenuItemProps {
  onClick: () => void;
  disabled?: boolean;
  tone?: 'default' | 'danger' | 'accent';
  shortcut?: string;
  badge?: string;
  icon: React.ReactNode;
  label: string;
}

const ContextMenuItem: React.FC<MenuItemProps> = ({
  onClick,
  disabled,
  tone = 'default',
  shortcut,
  badge,
  icon,
  label,
}) => {
  const toneClass =
    tone === 'danger'
      ? 'text-spectral-rose hover:bg-spectral-rose hover:text-white'
      : tone === 'accent'
      ? 'bg-[var(--accent-soft)] text-[var(--accent)] hover:bg-[var(--accent)] hover:text-[var(--accent-fg)] font-medium'
      : 'text-ghost-100 hover:bg-[var(--accent)] hover:text-[var(--accent-fg)]';

  return (
    <button
      type="button"
      disabled={disabled}
      onClick={onClick}
      className={`w-full px-2.5 py-1.5 rounded-[8px] flex items-center justify-between gap-2 text-left transition-colors disabled:opacity-40 ${toneClass}`}
    >
      <span className="flex items-center gap-2.5 min-w-0">
        <span className="shrink-0 opacity-85">{icon}</span>
        <span className="truncate">{label}</span>
      </span>
      {shortcut && <span className="text-[10px] opacity-60 shrink-0">{shortcut}</span>}
      {badge && <span className="text-[10px] opacity-80 shrink-0">{badge}</span>}
    </button>
  );
};

export const ContextMenu: React.FC<ContextMenuProps> = ({
  menu,
  onClose,
  context = 'instance',
  activeInstance = null,
  isPlaying = false,
  currentThemePreset = 'obsidian',
  contextGroup,
  contentTarget,
  onLaunch,
  onStopGame,
  onOpenCreate,
  onTriggerImportFile,
  onOpenMods,
  onOpenDiscover,
  onOpenInstanceSettings,
  onOpenInstanceFolder,
  onOpenAccountsAndSkins,
  onOpenLogs,
  onCycleTheme,
  onOpenGlobalSettings,
  onToggleFavorite,
  onAddToGroup,
  onDeleteInstance,
  onDuplicateInstance,
  onChangeIcon,
  onRenameGroup,
  onDeleteGroup,
}) => {
  const { t } = useI18n();
  const { reduced } = useMotionEngine();

  useEffect(() => {
    if (!menu.isOpen) return;
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
    };
    const handleScrollOrResize = () => onClose();
    window.addEventListener('keydown', handleKeyDown);
    window.addEventListener('resize', handleScrollOrResize);
    return () => {
      window.removeEventListener('keydown', handleKeyDown);
      window.removeEventListener('resize', handleScrollOrResize);
    };
  }, [menu.isOpen, onClose]);

  const menuWidth = 264;
  const estimatedHeight =
    context === 'empty'
      ? 110
      : context === 'group'
      ? 160
      : context === 'content'
      ? contentTarget?.updateVersion
        ? 290
        : 245
      : 410;

  const safeX =
    typeof window !== 'undefined'
      ? Math.min(Math.max(8, menu.x), window.innerWidth - menuWidth - 12)
      : menu.x;

  let safeY = menu.y;
  if (typeof window !== 'undefined') {
    safeY =
      menu.y + estimatedHeight > window.innerHeight - 12
        ? Math.max(12, window.innerHeight - estimatedHeight - 12)
        : Math.max(12, menu.y);
  }

  const runAction = (fn?: () => void) => {
    onClose();
    fn?.();
  };

  if (typeof document === 'undefined') return null;

  const renderSurfaceBody = () => {
    if (context === 'content' && contentTarget) {
      return (
        <>
          <div className="px-2.5 py-1.5 text-[10px]">
            <div className="font-semibold text-ghost-50 truncate">{contentTarget.cleanName}</div>
            <div className="text-ghost-400">
              {contentTarget.kindLabel} · {(contentTarget.mod.size / (1024 * 1024)).toFixed(2)} MB
            </div>
          </div>
          <div className="my-1 border-t glass-divider" />

          {contentTarget.updateVersion && (
            <ContextMenuItem
              disabled={contentTarget.isUpdating || contentTarget.updatingAll}
              onClick={() => runAction(contentTarget.onUpdateSingle)}
              tone="accent"
              icon={<ArrowUpCircle className="w-3.5 h-3.5" />}
              label="Actualizar solo este archivo"
              badge={contentTarget.updateVersion}
            />
          )}

          <ContextMenuItem
            onClick={() => runAction(contentTarget.onTogglePin)}
            icon={
              contentTarget.isPinned ? (
                <PinOff className="w-3.5 h-3.5 text-amber-300" />
              ) : (
                <Pin className="w-3.5 h-3.5 text-amber-300" />
              )
            }
            label={contentTarget.isPinned ? 'Desfijar versión (desbloquear)' : 'Fijar versión (Pin Lock)'}
          />

          {contentTarget.canToggleEnabled && (
            <ContextMenuItem
              onClick={() => runAction(contentTarget.onToggleEnabled)}
              icon={
                <Power
                  className={`w-3.5 h-3.5 ${
                    contentTarget.mod.enabled ? 'accent-text' : 'text-ghost-400'
                  }`}
                />
              }
              label={
                contentTarget.mod.enabled
                  ? 'Desactivar en esta instancia'
                  : 'Activar en esta instancia'
              }
            />
          )}

          <ContextMenuItem
            onClick={() => runAction(contentTarget.onOpenFolder)}
            icon={<FolderOpen className="w-3.5 h-3.5" />}
            label="Abrir carpeta contenedora"
          />

          <ContextMenuItem
            onClick={() => runAction(contentTarget.onCopyName)}
            icon={<Copy className="w-3.5 h-3.5" />}
            label="Copiar nombre de archivo"
          />

          <div className="my-1 border-t glass-divider" />

          <ContextMenuItem
            disabled={contentTarget.isUpdating}
            onClick={() => runAction(contentTarget.onDelete)}
            tone="danger"
            icon={<Trash2 className="w-3.5 h-3.5" />}
            label="Eliminar archivo"
          />
        </>
      );
    }

    if (context === 'group') {
      return (
        <>
          <div className="px-2.5 py-1 text-[10px] text-ghost-400 truncate">
            Grupo: {contextGroup}
          </div>
          <div className="my-1 border-t glass-divider" />
          <ContextMenuItem
            onClick={() => runAction(onOpenCreate)}
            icon={<Plus className="w-3.5 h-3.5" />}
            label={t.ctx_new_instance}
          />
          <ContextMenuItem
            onClick={() => runAction(onRenameGroup)}
            icon={<Sliders className="w-3.5 h-3.5" />}
            label={t.ctx_rename_group}
          />
          <ContextMenuItem
            onClick={() => runAction(onDeleteGroup)}
            tone="danger"
            icon={<Trash2 className="w-3.5 h-3.5" />}
            label={t.ctx_delete_group}
          />
        </>
      );
    }

    if (context === 'empty') {
      return (
        <>
          <div className="px-2.5 py-1 text-[10px] text-ghost-400 truncate">
            GhosttyLauncher
          </div>
          <div className="my-1 border-t glass-divider" />
          <ContextMenuItem
            onClick={() => runAction(onOpenCreate)}
            icon={<Plus className="w-3.5 h-3.5" />}
            label={t.ctx_new_instance}
          />
          <ContextMenuItem
            onClick={() => runAction(onTriggerImportFile)}
            icon={<Upload className="w-3.5 h-3.5" />}
            label={t.ctx_import_modpack}
          />
        </>
      );
    }

    return (
      <>
        <div className="px-2.5 py-1 text-[10px] text-ghost-400 flex items-center justify-between truncate">
          <span className="truncate">{activeInstance ? activeInstance.name : 'GhosttyLauncher'}</span>
          {activeInstance && (
            <span className="uppercase opacity-75 ml-2 shrink-0">
              {activeInstance.loader} {activeInstance.mc_version}
            </span>
          )}
        </div>
        <div className="my-1 border-t glass-divider" />

        {isPlaying ? (
          <ContextMenuItem
            onClick={() => runAction(onStopGame)}
            tone="danger"
            icon={<Square className="w-3.5 h-3.5 fill-current" />}
            label="Detener Instancia en Juego"
          />
        ) : (
          <ContextMenuItem
            disabled={!activeInstance}
            onClick={() => runAction(onLaunch)}
            icon={<Play className="w-3.5 h-3.5 fill-current accent-text" />}
            label={`Jugar ${activeInstance ? activeInstance.name : 'Ahora'}`}
            shortcut="↵"
          />
        )}

        <ContextMenuItem
          onClick={() => runAction(onOpenCreate)}
          icon={<Plus className="w-3.5 h-3.5" />}
          label={t.ctx_new_instance}
          shortcut="⌥N"
        />
        <ContextMenuItem
          onClick={() => runAction(onTriggerImportFile)}
          icon={<Upload className="w-3.5 h-3.5" />}
          label={t.ctx_import_modpack}
          shortcut="⌥I"
        />

        <div className="my-1 border-t glass-divider" />

        <ContextMenuItem
          disabled={!activeInstance}
          onClick={() => runAction(onToggleFavorite)}
          icon={
            activeInstance?.favorite ? (
              <StarOff className="w-3.5 h-3.5" />
            ) : (
              <Star className="w-3.5 h-3.5" />
            )
          }
          label={activeInstance?.favorite ? t.ctx_favorite_remove : t.ctx_favorite_add}
        />
        <ContextMenuItem
          disabled={!activeInstance}
          onClick={() => runAction(onAddToGroup)}
          icon={<FolderPlus className="w-3.5 h-3.5" />}
          label="Añadir a grupo..."
        />
        <ContextMenuItem
          disabled={!activeInstance}
          onClick={() => runAction(onChangeIcon)}
          icon={<Image className="w-3.5 h-3.5" />}
          label={t.ctx_change_icon}
        />
        <ContextMenuItem
          disabled={!activeInstance}
          onClick={() => runAction(onDuplicateInstance)}
          icon={<Copy className="w-3.5 h-3.5" />}
          label={t.ctx_duplicate}
        />
        <ContextMenuItem
          disabled={!activeInstance}
          onClick={() => runAction(onDeleteInstance)}
          tone="danger"
          icon={<Trash2 className="w-3.5 h-3.5" />}
          label={t.ctx_delete_instance}
        />

        <div className="my-1 border-t glass-divider" />

        <ContextMenuItem
          onClick={() => runAction(onOpenMods)}
          icon={<Package className="w-3.5 h-3.5" />}
          label="Gestor de Mods"
          shortcut="⌥3"
        />
        <ContextMenuItem
          onClick={() => runAction(onOpenDiscover)}
          icon={<Compass className="w-3.5 h-3.5" />}
          label="Explorar Modrinth"
          shortcut="⌥2"
        />
        <ContextMenuItem
          disabled={!activeInstance}
          onClick={() => runAction(onOpenInstanceSettings)}
          icon={<Sliders className="w-3.5 h-3.5" />}
          label="Ajustes de la Instancia"
        />
        <ContextMenuItem
          disabled={!activeInstance}
          onClick={() => runAction(onOpenInstanceFolder)}
          icon={<FolderOpen className="w-3.5 h-3.5" />}
          label="Abrir Carpeta de Archivos"
        />

        <div className="my-1 border-t glass-divider" />

        <ContextMenuItem
          onClick={() => runAction(onOpenAccountsAndSkins)}
          icon={<UserCheck className="w-3.5 h-3.5" />}
          label="Cuentas y Estudio de Skin..."
        />
        <ContextMenuItem
          onClick={() => runAction(onOpenLogs)}
          icon={<Terminal className="w-3.5 h-3.5" />}
          label="Consola de Logs JVM"
        />
        <ContextMenuItem
          onClick={() => runAction(onCycleTheme)}
          icon={<Palette className="w-3.5 h-3.5" />}
          label="Cambiar Tema"
          badge={THEME_PRESETS[currentThemePreset]?.label}
        />
        <ContextMenuItem
          onClick={() => runAction(onOpenGlobalSettings)}
          icon={<Settings className="w-3.5 h-3.5" />}
          label="Configuración Global..."
          shortcut="⌥4"
        />
      </>
    );
  };

  return createPortal(
    <AnimatePresence>
      {menu.isOpen && (
        <div
          className="fixed inset-0 z-[140]"
          onClick={onClose}
          onContextMenu={(e) => {
            e.preventDefault();
            onClose();
          }}
        >
          <motion.div
            initial={reduced ? { opacity: 0 } : { opacity: 0, scale: 0.95, y: -4 }}
            animate={{ opacity: 1, scale: 1, y: 0 }}
            exit={reduced ? { opacity: 0 } : { opacity: 0, scale: 0.96, y: -2 }}
            transition={{ duration: reduced ? 0.06 : 0.14, ease: WORKBENCH_EASE }}
            style={{
              left: safeX,
              top: safeY,
              width: menuWidth,
              transformOrigin: 'top left',
            }}
            onClick={(e) => e.stopPropagation()}
            className="fixed sequoia-context-menu p-1.5 select-none text-xs"
          >
            {renderSurfaceBody()}
          </motion.div>
        </div>
      )}
    </AnimatePresence>,
    document.body
  );
};
