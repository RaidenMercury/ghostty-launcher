import { useState, useEffect, useRef, lazy, Suspense } from 'react';
import { PackageOpen, FolderInput } from 'lucide-react';
import { motion, AnimatePresence } from 'framer-motion';
import { MotionProvider, getOverlayTransition, WORKBENCH_EASE } from './motion/MotionEngine';
import { OverlayLayer } from './components/OverlayLayer';
import {
  MinecraftParticlesCanvas,
  triggerMinecraftBurst,
} from './components/MinecraftParticlesCanvas';
import {
  DynamicIslandHeader,
  MainTabId,
  LiveActivityInfo,
} from './components/DynamicIslandHeader';
import { StatusFooterDock } from './components/StatusFooterDock';
import { InstancesView } from './views/InstancesView';
import { ModalErrorBoundary } from './components/ModalErrorBoundary';
import { ConfirmModal } from './components/ConfirmModal';
import { ContextMenu, ContextMenuState } from './components/ContextMenu';
import { ToastContainer, ToastMessage } from './components/Toast';
import { MascotMood } from './components/GhosttyMascot';
import { Account, CrashDiagnosis, Instance, CreateInstancePayload, MojangManifest } from './types';
import { api } from './services/api';
import {
  ThemeSettings,
  ThemePresetId,
  loadThemeSettings,
  saveThemeSettings,
  applyThemeToDocument,
} from './utils/theme';

const DiscoverView = lazy(() =>
  import('./views/DiscoverView').then((m) => ({ default: m.DiscoverView }))
);
const ModsManagerView = lazy(() =>
  import('./views/ModsManagerView').then((m) => ({ default: m.ModsManagerView }))
);
const SettingsView = lazy(() =>
  import('./views/SettingsView').then((m) => ({ default: m.SettingsView }))
);
const CreateInstanceModal = lazy(() =>
  import('./components/CreateInstanceModal').then((m) => ({ default: m.CreateInstanceModal }))
);
const AccountModal = lazy(() =>
  import('./components/AccountModal').then((m) => ({ default: m.AccountModal }))
);
const InstanceSettingsModal = lazy(() =>
  import('./components/InstanceSettingsModal').then((m) => ({ default: m.InstanceSettingsModal }))
);
const GameLogsModal = lazy(() =>
  import('./components/GameLogsModal').then((m) => ({ default: m.GameLogsModal }))
);

const THEME_CYCLE_ORDER: ThemePresetId[] = ['obsidian', 'cobalt', 'ember', 'crimson', 'teal'];

export function App() {
  const [currentTab, setCurrentTab] = useState<MainTabId>('instances');
  const [isIslandExpanded, setIsIslandExpanded] = useState(false);

  const [themeSettings, setThemeSettings] = useState<ThemeSettings>(() =>
    loadThemeSettings()
  );

  const [accounts, setAccounts] = useState<Account[]>([]);
  const [activeAccount, setActiveAccount] = useState<Account | null>(null);
  const [instances, setInstances] = useState<Instance[]>([]);
  const [activeInstance, setActiveInstance] = useState<Instance | null>(null);
  const [manifest, setManifest] = useState<MojangManifest | null>(null);
  const [linuxRenderMode, setLinuxRenderMode] = useState<'gpu_full' | 'dmabuf_balanced' | 'zero_vram'>('dmabuf_balanced');

  const [selectedInstanceForSettings, setSelectedInstanceForSettings] = useState<Instance | null>(null);
  const [isCreateOpen, setIsCreateOpen] = useState(false);
  const [isAccountOpen, setIsAccountOpen] = useState(false);
  const [isLogsOpen, setIsLogsOpen] = useState(false);
  const [visitedModals, setVisitedModals] = useState({
    create: false,
    account: false,
    settings: false,
    logs: false,
  });
  const [isLaunching, setIsLaunching] = useState(false);
  const [confirmModal, setConfirmModal] = useState<{
    isOpen: boolean;
    title: string;
    description: string;
    confirmLabel?: string;
    cancelLabel?: string;
    variant?: 'danger' | 'warning' | 'default';
    inputConfig?: {
      label?: string;
      placeholder?: string;
      defaultValue?: string;
    };
    onConfirm: (val?: string) => void;
  } | null>(null);

  const [menuContext, setMenuContext] = useState<'instance' | 'group' | 'empty'>('instance');
  const [menuGroup, setMenuGroup] = useState<string | null>(null);
  const [settingsTab, setSettingsTab] = useState<'general' | 'iconos' | 'java' | 'display'>('general');
  const [contextMenu, setContextMenu] = useState<ContextMenuState>({
    isOpen: false,
    x: 0,
    y: 0,
  });
  const globalImportInputRef = useRef<HTMLInputElement | null>(null);
  const downloadTimerRef = useRef<number | null>(null);

  const [liveActivity, setLiveActivity] = useState<LiveActivityInfo>({
    mode: 'idle',
    title: '',
  });
  const [gameLogs, setGameLogs] = useState<string[]>([
    '[INFO] GhosttyLauncher JVM Supervisor inicializado.',
    '[INFO] Listo para lanzar instancias de Minecraft.',
  ]);
  const [mascotMood, setMascotMood] = useState<MascotMood>('idle');
  const [isDraggingPack, setIsDraggingPack] = useState(false);
  const [isDraggingContent, setIsDraggingContent] = useState(false);
  const [contentRefreshKey, setContentRefreshKey] = useState(0);
  const [isGroupPickerOpen, setIsGroupPickerOpen] = useState(false);
  const [groupOptions, setGroupOptions] = useState<string[]>([]);
  const dragImportRef = useRef<((fileOrPath: File | string) => void) | null>(null);
  const dragContextRef = useRef({ currentTab, activeInstance });
  const [toasts, setToasts] = useState<ToastMessage[]>([]);

  useEffect(() => {
    dragContextRef.current = { currentTab, activeInstance };
  }, [currentTab, activeInstance]);

  useEffect(() => {
    applyThemeToDocument(themeSettings, linuxRenderMode);
  }, [themeSettings, linuxRenderMode]);

  useEffect(() => {
    const syncBlurState = () => {
      const inactive = document.hidden || !document.hasFocus();
      document.documentElement.dataset.windowBlurred = inactive ? 'true' : 'false';
    };
    syncBlurState();
    window.addEventListener('blur', syncBlurState);
    window.addEventListener('focus', syncBlurState);
    document.addEventListener('visibilitychange', syncBlurState);
    return () => {
      window.removeEventListener('blur', syncBlurState);
      window.removeEventListener('focus', syncBlurState);
      document.removeEventListener('visibilitychange', syncBlurState);
    };
  }, []);

  useEffect(() => {
    loadInitialData();
  }, []);

  useEffect(() => {
    if (typeof window === 'undefined' || !('__TAURI_INTERNALS__' in window)) return;
    let unlistenLog: (() => void) | undefined;
    let unlistenProgress: (() => void) | undefined;
    let unlistenModpackProgress: (() => void) | undefined;
    let unlistenExit: (() => void) | undefined;

    (async () => {
      try {
        const { listen } = await import('@tauri-apps/api/event');
        unlistenLog = await listen<{ line: string; level: string }>('game-log', (event) => {
          const { line, level } = event.payload;
          setGameLogs((prev) => [...prev.slice(-400), `[${level}] ${line}`]);
        });
        unlistenProgress = await listen<{
          stage: string;
          current: number;
          total: number;
          detail: string;
        }>('launch-progress', (event) => {
          const { stage, current, total } = event.payload;
          const pct = total > 0 ? Math.min(100, Math.round((current / total) * 100)) : 50;
          setLiveActivity((prev) =>
            prev.mode === 'playing'
              ? prev
              : {
                  mode: 'downloading',
                  title: stage,
                  progress: pct,
                }
          );
        });
        unlistenModpackProgress = await listen<{
          current: number;
          total: number;
          filename: string;
        }>('modpack-progress', (event) => {
          if (downloadTimerRef.current) {
            window.clearInterval(downloadTimerRef.current);
            downloadTimerRef.current = null;
          }
          const { current, total, filename } = event.payload;
          const pct = total > 0 ? Math.min(100, Math.round((current / total) * 100)) : 50;
          setLiveActivity((prev) =>
            prev.mode === 'playing'
              ? prev
              : {
                  mode: 'downloading',
                  title: `Instalando (${current}/${total}) • ${filename}`,
                  progress: pct,
                }
          );
        });
        unlistenExit = await listen('game-exited', () => {
          setLiveActivity({ mode: 'idle', title: '' });
          setGameLogs((prev) => [...prev, '[INFO] Proceso de Minecraft finalizado (Código 0).']);
        });
      } catch {}
    })();

    return () => {
      unlistenLog?.();
      unlistenProgress?.();
      unlistenModpackProgress?.();
      unlistenExit?.();
    };
  }, []);

  useEffect(() => {
    if (liveActivity.mode !== 'playing') return;
    const interval = setInterval(() => {
      setLiveActivity((prev) => ({
        ...prev,
        elapsedSeconds: (prev.elapsedSeconds || 0) + 1,
      }));
    }, 1000);
    return () => clearInterval(interval);
  }, [liveActivity.mode]);

  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      const lower = e.key.toLowerCase();
      if (
        e.key === 'F5' ||
        e.key === 'F12' ||
        ((e.ctrlKey || e.metaKey) &&
          ['r', 'u', 'p', 's', 'f', 'g'].includes(lower)) ||
        ((e.ctrlKey || e.metaKey) && e.shiftKey && ['i', 'j', 'c', 'r'].includes(lower))
      ) {
        e.preventDefault();
        return;
      }

      if (e.altKey) {
        if (lower === '1') {
          e.preventDefault();
          setCurrentTab('instances');
          setIsIslandExpanded(false);
        } else if (lower === '2') {
          e.preventDefault();
          setCurrentTab('discover');
          setIsIslandExpanded(true);
        } else if (lower === '3') {
          e.preventDefault();
          setCurrentTab('mods');
          setIsIslandExpanded(true);
        } else if (lower === '4') {
          e.preventDefault();
          setCurrentTab('settings');
          setIsIslandExpanded(true);
        } else if (lower === 'n') {
          e.preventDefault();
          setIsCreateOpen(true);
        } else if (lower === 'i') {
          e.preventDefault();
          globalImportInputRef.current?.click();
        }
      }
      if (e.key === 'Escape' && isIslandExpanded && currentTab !== 'instances') {
        setCurrentTab('instances');
        setIsIslandExpanded(false);
      }
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [isIslandExpanded, currentTab]);

  const handleGlobalContextMenu = (e: React.MouseEvent) => {
    e.preventDefault();
    const target = e.target as HTMLElement;
    const instanceEl = target.closest('[data-instance-id]');
    const groupEl = target.closest('[data-group-tab]');

    if (instanceEl) {
      const id = instanceEl.getAttribute('data-instance-id');
      const inst = instances.find((i) => i.id === id);
      if (inst) setActiveInstance(inst);
      setMenuContext('instance');
      setMenuGroup(null);
    } else if (groupEl) {
      setMenuContext('group');
      setMenuGroup(groupEl.getAttribute('data-group-tab'));
    } else {
      setMenuContext('empty');
      setMenuGroup(null);
    }

    setContextMenu({ isOpen: true, x: e.clientX, y: e.clientY });
  };

  const handleChangeIcon = () => {
    if (!activeInstance) return;
    setSettingsTab('iconos');
    setSelectedInstanceForSettings(activeInstance);
  };

  const handleRenameGroup = () => {
    if (!menuGroup) return;
    const groupName = menuGroup;
    setConfirmModal({
      isOpen: true,
      title: 'Renombrar Grupo',
      description: `Introduce el nuevo nombre para el grupo "${groupName}".`,
      confirmLabel: 'Guardar',
      cancelLabel: 'Cancelar',
      variant: 'default',
      inputConfig: {
        label: 'Nombre del grupo',
        placeholder: 'ej. Favoritos, Modpacks...',
        defaultValue: groupName,
      },
      onConfirm: (next) => {
        setConfirmModal(null);
        if (!next || !next.trim() || next.trim() === groupName) return;
        window.dispatchEvent(
          new CustomEvent('ghostty:rename-group', { detail: { from: groupName, to: next.trim() } })
        );
      },
    });
  };

  const handleDeleteGroup = () => {
    if (!menuGroup) return;
    const groupName = menuGroup;
    setConfirmModal({
      isOpen: true,
      title: `¿Eliminar el grupo "${groupName}"?`,
      description: 'Las estancias de este grupo no se borrarán; volverán al listado general.',
      confirmLabel: 'Eliminar Grupo',
      cancelLabel: 'Cancelar',
      variant: 'danger',
      onConfirm: () => {
        setConfirmModal(null);
        window.dispatchEvent(new CustomEvent('ghostty:delete-group', { detail: groupName }));
      },
    });
  };

  const handleUpdateThemeSettings = (next: ThemeSettings) => {
    setThemeSettings(next);
    saveThemeSettings(next);
    applyThemeToDocument(next, linuxRenderMode);
  };

  useEffect(() => {
    applyThemeToDocument(themeSettings, linuxRenderMode);
  }, []);

  const handleCycleTheme = () => {
    const idx = THEME_CYCLE_ORDER.indexOf(themeSettings.preset);
    const nextPreset = THEME_CYCLE_ORDER[(idx + 1) % THEME_CYCLE_ORDER.length];
    handleUpdateThemeSettings({ ...themeSettings, preset: nextPreset });
  };

  const pulseMascot = (mood: MascotMood, durationMs = 2600) => {
    setMascotMood(mood);
    setTimeout(() => {
      setMascotMood('idle');
    }, durationMs);
  };

  const addToast = (
    type: 'success' | 'warning' | 'error' | 'info',
    title: string,
    message?: string
  ) => {
    const id = Math.random().toString(36).substring(2, 9);
    setToasts((prev) => [...prev, { id, type, title, message }]);
    if (type === 'error') {
      pulseMascot('sad', 3200);
    } else if (type === 'success') {
      pulseMascot('celebrating', 2200);
    }
    setTimeout(() => {
      setToasts((prev) => prev.filter((t) => t.id !== id));
    }, 4500);
  };

  const removeToast = (id: string) => {
    setToasts((prev) => prev.filter((t) => t.id !== id));
  };

  const loadInitialData = async () => {
    try {
      api.getLinuxRenderMode().then((mode) => setLinuxRenderMode(mode)).catch(() => {});
      const accs = await api.getAccounts();
      setAccounts(accs);
      const activeAcc = accs.find((a) => a.is_active) || accs[0] || null;
      setActiveAccount(activeAcc);

      const insts = await api.getInstances();
      setInstances(insts);
      if (insts.length > 0) {
        setActiveInstance(insts[0]);
      }
    } catch (e: any) {
      addToast('error', 'Error al cargar datos', e.toString());
    }
  };

  useEffect(() => {
    setVisitedModals((prev) => {
      const nextCreate = prev.create || isCreateOpen;
      const nextAccount = prev.account || isAccountOpen;
      const nextSettings = prev.settings || Boolean(selectedInstanceForSettings);
      const nextLogs = prev.logs || isLogsOpen;
      if (
        nextCreate === prev.create &&
        nextAccount === prev.account &&
        nextSettings === prev.settings &&
        nextLogs === prev.logs
      ) {
        return prev;
      }
      return {
        create: nextCreate,
        account: nextAccount,
        settings: nextSettings,
        logs: nextLogs,
      };
    });
  }, [isCreateOpen, isAccountOpen, selectedInstanceForSettings, isLogsOpen]);

  // Desmonta modales cerrados tras completar la animación de salida para liberar estado/listas en WebKit
  useEffect(() => {
    const hasPendingUnmount =
      (visitedModals.create && !isCreateOpen) ||
      (visitedModals.account && !isAccountOpen) ||
      (visitedModals.settings && !selectedInstanceForSettings) ||
      (visitedModals.logs && !isLogsOpen && liveActivity.mode !== 'playing');

    if (!hasPendingUnmount) return;

    const timer = window.setTimeout(() => {
      setVisitedModals((prev) => ({
        create: prev.create && isCreateOpen,
        account: prev.account && isAccountOpen,
        settings: prev.settings && Boolean(selectedInstanceForSettings),
        logs: prev.logs && (isLogsOpen || liveActivity.mode === 'playing'),
      }));
    }, 240);

    return () => window.clearTimeout(timer);
  }, [
    visitedModals.create,
    visitedModals.account,
    visitedModals.settings,
    visitedModals.logs,
    isCreateOpen,
    isAccountOpen,
    selectedInstanceForSettings,
    isLogsOpen,
    liveActivity.mode,
  ]);

  useEffect(() => {
    if (manifest || (!isCreateOpen && currentTab !== 'discover')) return;
    let cancelled = false;
    api
      .getMojangManifest()
      .then((man) => {
        if (!cancelled) setManifest(man);
      })
      .catch(() => {});
    return () => {
      cancelled = true;
    };
  }, [manifest, isCreateOpen, currentTab]);

  const syncUpdatedInstanceState = (
    target: Instance,
    updatedList: Instance[] | undefined
  ): Instance => {
    if (!Array.isArray(updatedList) || updatedList.length === 0) {
      setInstances((prev) => prev.map((i) => (i.id === target.id ? target : i)));
      if (activeInstance?.id === target.id) setActiveInstance(target);
      if (selectedInstanceForSettings?.id === target.id) setSelectedInstanceForSettings(target);
      return target;
    }
    const synced =
      updatedList.find((i) => i.id === target.id) ||
      updatedList.find(
        (i) =>
          i.name === target.name &&
          i.mc_version === target.mc_version &&
          i.loader === target.loader
      ) ||
      target;
    setInstances(updatedList);
    if (activeInstance?.id === target.id) setActiveInstance(synced);
    if (selectedInstanceForSettings?.id === target.id) setSelectedInstanceForSettings(synced);
    return synced;
  };

  const handleUpdateInstance = async (inst: Instance) => {
    try {
      const updatedList = await api.updateInstance(inst);
      syncUpdatedInstanceState(inst, updatedList);
    } catch (e: any) {
      addToast('error', 'Error al actualizar', e.toString());
    }
  };

  const handleCreateInstance = async (payload: CreateInstancePayload) => {
    try {
      const newInst = await api.createInstance(payload);
      if (!newInst.icon || newInst.icon === 'ghostty' || newInst.icon === 'cube') {
        newInst.icon = 'minecraft';
      }
      setInstances((prev) => [newInst, ...prev]);
      setActiveInstance(newInst);
      triggerMinecraftBurst('install');
      addToast(
        'success',
        'Estancia Creada',
        `Se creó "${newInst.name}" (${newInst.loader} ${newInst.mc_version}).`
      );
    } catch (e: any) {
      addToast('error', 'Error al crear', e.toString());
    }
  };

  const persistInstance = async (updated: Instance) => {
    const updatedList = await api.updateInstance(updated);
    syncUpdatedInstanceState(updated, updatedList);
  };

  const toggleFavoriteFor = async (target: Instance) => {
    try {
      const updated = { ...target, favorite: !target.favorite };
      await persistInstance(updated);
      addToast(
        'success',
        updated.favorite ? 'Añadida a Favoritos' : 'Quitada de Favoritos',
        target.name
      );
    } catch (e: any) {
      addToast('error', 'No se pudo actualizar', String(e));
    }
  };

  const handleToggleFavorite = async () => {
    if (activeInstance) await toggleFavoriteFor(activeInstance);
  };

  const openGroupPicker = () => {
    if (!activeInstance) return;
    try {
      const raw = localStorage.getItem('ghostty_launcher_groups');
      const groups: string[] = raw ? JSON.parse(raw) : [];
      setGroupOptions(groups.filter((g) => g !== 'Todos' && g !== 'Favoritos'));
    } catch {
      setGroupOptions([]);
    }
    setIsGroupPickerOpen(true);
  };

  const closeGroupPicker = () => {
    setIsGroupPickerOpen(false);
  };

  const applyGroup = async (group: string | null) => {
    if (!activeInstance) return;
    closeGroupPicker();
    try {
      await persistInstance({ ...activeInstance, group });
      addToast('success', 'Grupo actualizado', group || 'Sin grupo');
    } catch (e: any) {
      addToast('error', 'No se pudo actualizar', String(e));
    }
  };

  const assignGroupFor = async (target: Instance, group: string | null) => {
    try {
      await persistInstance({ ...target, group });
      addToast('success', 'Grupo actualizado', group || 'Sin grupo');
    } catch (e: any) {
      addToast('error', 'No se pudo actualizar', String(e));
    }
  };

  const handleDuplicateInstance = async () => {
    if (!activeInstance) return;
    try {
      const copy = await api.duplicateInstance(activeInstance.id);
      setInstances((prev) => [copy, ...prev]);
      setActiveInstance(copy);
      addToast('success', 'Instancia duplicada', copy.name);
    } catch (e: any) {
      addToast('error', 'No se pudo duplicar', String(e));
    }
  };

  const requestDeleteInstance = (instance: Instance) => {
    setConfirmModal({
      isOpen: true,
      title: `¿Eliminar la estancia "${instance.name}"?`,
      description: `Esta acción eliminará de forma permanente los mundos locales, mods, configuraciones y datos de "${instance.name}". Esta acción no se puede deshacer.`,
      confirmLabel: 'Eliminar Estancia',
      cancelLabel: 'Cancelar',
      variant: 'danger',
      onConfirm: async () => {
        setConfirmModal(null);
        await handleDeleteInstance(instance.id);
      },
    });
  };

  const handleDeleteActive = () => {
    if (!activeInstance) return;
    requestDeleteInstance(activeInstance);
  };

  const handleDeleteInstance = async (id: string) => {
    try {
      await api.deleteInstance(id);
      setInstances((prev) => prev.filter((i) => i.id !== id));
      if (activeInstance?.id === id) {
        const remaining = instances.filter((i) => i.id !== id);
        setActiveInstance(remaining[0] || null);
      }
      addToast('info', 'Estancia eliminada');
    } catch (e: any) {
      addToast('error', 'Error al eliminar', e.toString());
    }
  };

  const handleImportModpack = async (fileOrPath: File | string) => {
    try {
      const displayLabel =
        typeof File !== 'undefined' && fileOrPath instanceof File
          ? fileOrPath.name
          : String(fileOrPath).split(/[\\/]/).pop() || 'Modpack';

      startDownloadActivity(`Extrayendo ${displayLabel}...`);
      const inst = await api.importModpackFile(fileOrPath);
      const mods = await api.getInstanceMods(inst.id);

      setInstances((prev) => [inst, ...prev.filter((i) => i.id !== inst.id)]);
      setActiveInstance(inst);
      triggerMinecraftBurst('install');

      addToast(
        'success',
        'Modpack Importado con Éxito',
        `"${inst.name}" • ${inst.loader.toUpperCase()} ${inst.mc_version} (${mods.length} mods instalados).`
      );
    } catch (e: any) {
      addToast('error', 'Error al importar modpack', e.toString());
    } finally {
      endDownloadActivity();
    }
  };

  const handleImportContent = async (instanceId: string, paths: string[]) => {
    if (!paths || paths.length === 0) return;
    startDownloadActivity('Importando contenido local...');
    try {
      const items = await api.importLocalContent(instanceId, paths);
      if (items.length === 0) {
        addToast(
          'warning',
          'Sin contenido compatible',
          'No se encontraron archivos válidos (.jar para mods, .zip para texturas o shaders).'
        );
        return;
      }
      const counts = { mods: 0, resourcepacks: 0, shaderpacks: 0 };
      for (const item of items) {
        if (item.category === 'mods') counts.mods++;
        else if (item.category === 'resourcepacks') counts.resourcepacks++;
        else if (item.category === 'shaderpacks') counts.shaderpacks++;
      }
      const summary: string[] = [];
      if (counts.mods > 0) summary.push(`${counts.mods} mod(s)`);
      if (counts.resourcepacks > 0) summary.push(`${counts.resourcepacks} textura(s)`);
      if (counts.shaderpacks > 0) summary.push(`${counts.shaderpacks} shader(s)`);

      addToast(
        'success',
        'Contenido importado con éxito',
        `Añadido a "${activeInstance?.name || 'instancia'}": ${summary.join(', ')}.`
      );
      setContentRefreshKey((k) => k + 1);
    } catch (e: any) {
      addToast('error', 'Error al importar contenido', e.toString());
    } finally {
      endDownloadActivity();
    }
  };

  dragImportRef.current = handleImportModpack;

  useEffect(() => {
    let unlisten: (() => void) | undefined;
    let cancelled = false;

    import('@tauri-apps/api/webview')
      .then(({ getCurrentWebview }) =>
        getCurrentWebview().onDragDropEvent((event) => {
          const payload = event.payload as { type: string; paths?: string[] };
          const { currentTab: tab, activeInstance: inst } = dragContextRef.current;
          const isContentMode = tab === 'mods' && !!inst;

          if (payload.type === 'enter' || payload.type === 'over') {
            if (isContentMode) {
              setIsDraggingContent(true);
              setIsDraggingPack(false);
            } else {
              setIsDraggingPack(true);
              setIsDraggingContent(false);
            }
          } else if (payload.type === 'drop') {
            setIsDraggingPack(false);
            setIsDraggingContent(false);
            const paths = payload.paths || [];
            if (paths.length > 0) {
              if (isContentMode && inst) {
                void handleImportContent(inst.id, paths);
              } else {
                dragImportRef.current?.(paths[0]);
              }
            }
          } else {
            setIsDraggingPack(false);
            setIsDraggingContent(false);
          }
        })
      )
      .then((fn) => {
        if (cancelled) fn();
        else unlisten = fn;
      })
      .catch(() => {
        /* entorno web sin Tauri */
      });

    return () => {
      cancelled = true;
      unlisten?.();
    };
  }, []);

  const handleExportInstance = async (
    id: string,
    format: 'mrpack' | 'prism' | 'curseforge'
  ) => {
    startDownloadActivity('Exportando pack...');
    try {
      const path = await api.exportInstance(id, format);
      addToast('success', 'Instancia exportada', path);
    } catch (e: any) {
      addToast('error', 'Error al exportar', String(e));
    } finally {
      endDownloadActivity();
    }
  };

  const handleOpenInstanceFolder = async (instanceId: string) => {
    try {
      await api.openInstanceFolder(instanceId);
      const inst = instances.find((i) => i.id === instanceId);
      addToast('info', 'Directorio Abierto', `Mostrando archivos de "${inst?.name || instanceId}".`);
    } catch (e: any) {
      addToast('error', 'Error al abrir carpeta', e.toString());
    }
  };

  const syncAccountIntoState = (acc: Account, label: string) => {
    setAccounts((prev) => {
      const updated = prev.map((a) => ({ ...a, is_active: false }));
      const existingIdx = updated.findIndex((a) => a.id === acc.id);
      if (existingIdx >= 0) {
        updated[existingIdx] = acc;
        return updated;
      }
      return [...updated, acc];
    });
    setActiveAccount(acc);
    addToast('success', label, `Sesión activa como ${acc.username}.`);
  };

  const handleAddAccount = async (username: string) => {
    try {
      const acc = await api.addOfflineAccount(username);
      syncAccountIntoState(acc, 'Cuenta Offline Añadida');
    } catch (e: any) {
      addToast('error', 'Error al añadir cuenta', e.toString());
    }
  };

  const handleLoginElyBy = async (
    username: string,
    password: string,
    totpToken?: string
  ) => {
    try {
      const acc = await api.loginElyByAccount(username, password, totpToken);
      syncAccountIntoState(acc, 'Ely.by Conectado');
    } catch (e: any) {
      addToast('error', 'Error de autenticación Ely.by', e.toString());
      throw e;
    }
  };

  const handleLoginMicrosoft = async (username: string, accessToken?: string) => {
    try {
      const acc = await api.loginMicrosoftAccount(username, accessToken);
      syncAccountIntoState(acc, 'Cuenta Minecraft Conectada');
    } catch (e: any) {
      addToast('error', 'Error de autenticación Minecraft', e.toString());
      throw e;
    }
  };

  const handleSetActiveAccount = async (id: string) => {
    try {
      await api.setActiveAccount(id);
      setAccounts((prev) =>
        prev.map((a) => ({ ...a, is_active: a.id === id }))
      );
      const acc = accounts.find((a) => a.id === id) || null;
      setActiveAccount(acc);
      addToast('info', 'Cuenta activa cambiada', acc?.username);
    } catch (e: any) {
      addToast('error', 'Error cambiando cuenta', e.toString());
    }
  };

  const handleDeleteAccount = async (id: string) => {
    try {
      await api.deleteAccount(id);
      const remaining = accounts.filter((a) => a.id !== id);
      setAccounts(remaining);
      if (activeAccount?.id === id) {
        setActiveAccount(remaining[0] || null);
      }
      addToast('info', 'Cuenta eliminada');
    } catch (e: any) {
      addToast('error', 'Error al eliminar cuenta', e.toString());
    }
  };

  const handleRefreshAccountSession = async (accountId: string) => {
    try {
      const updated = await api.refreshAccountSession(accountId);
      setAccounts(updated);
      const nextActive = updated.find((a) => a.is_active) || updated.find((a) => a.id === accountId) || null;
      if (nextActive && activeAccount?.id === nextActive.id) {
        setActiveAccount(nextActive);
      } else if (!activeAccount && nextActive) {
        setActiveAccount(nextActive);
      }
      const targetAcc = updated.find((a) => a.id === accountId);
      addToast(
        'success',
        'Sesión actualizada',
        targetAcc
          ? `Token renovado correctamente para ${targetAcc.username}.`
          : 'Sesión renovada correctamente.'
      );
    } catch (e: any) {
      addToast('error', 'No se pudo recargar la sesión', e.toString());
      throw e;
    }
  };

  const handleUpdateSkin = async (
    accountId: string,
    skinUrl: string | null,
    skinModel: 'classic' | 'slim'
  ) => {
    try {
      const updatedAcc = await api.updateAccountSkin(accountId, skinUrl, skinModel);
      setAccounts((prev) =>
        prev.map((a) => (a.id === accountId ? updatedAcc : a))
      );
      if (activeAccount?.id === accountId) {
        setActiveAccount(updatedAcc);
      }
      addToast(
        'success',
        'Skin Actualizada',
        `Textura y modelo (${skinModel === 'slim' ? 'Slim 3px' : 'Clásico 4px'}) guardados.`
      );
    } catch (e: any) {
      addToast('error', 'Error al actualizar skin', e.toString());
    }
  };

  const startDownloadActivity = (title: string) => {
    if (downloadTimerRef.current) {
      window.clearInterval(downloadTimerRef.current);
      downloadTimerRef.current = null;
    }
    setMascotMood('loading');
    setLiveActivity({
      mode: 'downloading',
      title,
      progress: 8,
    });
    downloadTimerRef.current = window.setInterval(() => {
      setLiveActivity((prev) => {
        if (prev.mode !== 'downloading') return prev;
        const curr = prev.progress ?? 8;
        const next = curr < 92 ? curr + Math.max(2, Math.round((95 - curr) * 0.14)) : curr;
        return { ...prev, progress: next };
      });
    }, 280);
  };

  const endDownloadActivity = () => {
    if (downloadTimerRef.current) {
      window.clearInterval(downloadTimerRef.current);
      downloadTimerRef.current = null;
    }
    setMascotMood('idle');
      if (themeSettings.launchBurstEnabled) {
        triggerMinecraftBurst('install');
      }
    setLiveActivity((prev) =>
      prev.mode === 'downloading' ? { ...prev, progress: 100 } : prev
    );
    setTimeout(() => {
      setLiveActivity((prev) =>
        prev.mode === 'downloading' ? { mode: 'idle', title: '' } : prev
      );
    }, 240);
  };

  const handleLaunch = async (instToLaunch?: Instance) => {
    const target = instToLaunch || activeInstance;
    if (!target) {
      addToast('warning', 'Selecciona una estancia', 'No hay ninguna estancia seleccionada para jugar.');
      return;
    }
    if (!activeAccount) {
      addToast('warning', 'Selecciona un jugador', 'Debes tener una cuenta activa para jugar.');
      return;
    }

    try {
      setIsLaunching(true);
      setMascotMood('launching');
      const nowTime = new Date().toLocaleTimeString();
      setGameLogs((prev) => [
        ...prev,
        `[${nowTime}] [INFO] Preparando entorno para "${target.name}" (${target.loader} ${target.mc_version})...`,
        `[${nowTime}] [INFO] Asignando RAM: -Xms${target.memory_min_mb ?? 2048}M -Xmx${target.memory_max_mb ?? 4096}M`,
      ]);

      const output = await api.launchGame(target, activeAccount.username, activeAccount.uuid);
      setGameLogs((prev) => [
        ...prev,
        ...output.split('\n').map((l) => `[JVM] ${l}`),
        `[SUCCESS] Cliente Minecraft activo. Supervisando proceso...`,
      ]);

      setLiveActivity({
        mode: 'playing',
        title: target.name,
        elapsedSeconds: 0,
      });

      if (themeSettings.launchBurstEnabled) {
        triggerMinecraftBurst('launch');
      }

      addToast('success', 'Minecraft en Ejecución', `La isla superior muestra ahora el estado en vivo.`);
    } catch (e: any) {
      const msg = e.toString();
      if (msg.startsWith('JAVA_REQUIRED:') && target.loader.toLowerCase() === 'horizon') {
        const promptText = msg.split(':').slice(2).join(':');
        setConfirmModal({
          isOpen: true,
          title: 'Java requerido para Horizon',
          description: promptText,
          confirmLabel: 'Instalar Java y lanzar',
          variant: 'warning',
          onConfirm: async () => {
            setConfirmModal(null);
            try {
              setIsLaunching(true);
              await api.prepareHorizonRuntime(true, false);
              await handleLaunch(target);
            } catch (err: any) {
              addToast('error', 'Error preparando Horizon', String(err));
            } finally {
              setIsLaunching(false);
            }
          },
        });
      } else {
        setGameLogs((prev) => [...prev, `[ERROR] Fallo de inicio: ${msg}`]);
        addToast('error', 'Fallo al iniciar juego', msg);
      }
    } finally {
      setIsLaunching(false);
      setTimeout(() => setMascotMood('idle'), 1800);
    }
  };

  const handleApplyCrashAction = async (diag: CrashDiagnosis) => {
    if (!activeInstance) return;
    if (diag.action_kind === 'open_mods') {
      setIsLogsOpen(false);
      setCurrentTab('mods');
      setIsIslandExpanded(true);
      return;
    }
    if (diag.action_kind === 'switch_java' && diag.action_payload) {
      await persistInstance({ ...activeInstance, java_path: diag.action_payload });
      addToast('success', 'Java actualizado', `Asignado: ${diag.action_payload}`);
      return;
    }
    if (diag.action_kind === 'install_java' && diag.action_payload) {
      const major = Number(diag.action_payload);
      if (!Number.isFinite(major)) return;
      addToast('info', `Descargando Java ${major}`, 'Instalando runtime Eclipse Temurin...');
      const info = await api.downloadJavaRuntime('temurin', major);
      await persistInstance({ ...activeInstance, java_path: info.path });
      addToast('success', `Java ${major} instalado`, `Configurado en ${activeInstance.name}.`);
      return;
    }
    if (diag.action_kind === 'bump_ram_capped' && diag.action_payload) {
      const targetMb = Number(diag.action_payload);
      if (!Number.isFinite(targetMb)) return;
      await persistInstance({
        ...activeInstance,
        memory_max_mb: targetMb,
        memory_min_mb: Math.min(activeInstance.memory_min_mb || 2048, targetMb),
      });
      addToast('success', 'Memoria RAM ajustada', `Nuevo límite asignado: ${targetMb} MB.`);
    }
  };

  const handleStopGame = async () => {
    try {
      await api.stopGame();
    } catch {}
    const nowTime = new Date().toLocaleTimeString();
    setGameLogs((prev) => [
      ...prev,
      `[${nowTime}] [WARN] Señal SIGTERM enviada por el usuario. Proceso de Minecraft detenido.`,
    ]);
    setLiveActivity({ mode: 'idle', title: '' });
    addToast('info', 'Juego Detenido', 'Se cerró la sesión de Minecraft correctamente.');
  };

  useEffect(() => {
    if (!activeInstance) return;
    api
      .setDiscordSelection(activeInstance.name, activeInstance.mc_version, activeInstance.loader)
      .catch(() => {});
  }, [activeInstance?.id]);

  return (
    <MotionProvider preference={themeSettings.motionMode}>
      <div
        onContextMenu={handleGlobalContextMenu}
        className="relative flex flex-col h-screen w-screen overflow-hidden text-ghost-100 font-sans select-none"
      >
        <MinecraftParticlesCanvas
          enabled={themeSettings.particlesEnabled}
          idleEnabled={themeSettings.particlesIdleEnabled}
          pack={themeSettings.particlePack}
          density={themeSettings.particleDensity}
          launchBurstEnabled={themeSettings.launchBurstEnabled}
          isGameRunning={liveActivity.mode === 'playing'}
          renderMode={linuxRenderMode}
          paused={
            Boolean(isIslandExpanded && currentTab !== 'instances') ||
            isCreateOpen ||
            isAccountOpen ||
            isLogsOpen ||
            Boolean(selectedInstanceForSettings) ||
            Boolean(confirmModal?.isOpen) ||
            isGroupPickerOpen
          }
        />
        <input
          ref={globalImportInputRef}
          type="file"
          accept=".mrpack,.zip"
          className="hidden"
          onChange={(e) => {
            const file = e.target.files?.[0];
            if (file) {
              handleImportModpack(file);
              e.target.value = '';
            }
          }}
        />

      <ContextMenu
        menu={contextMenu}
        onClose={() => setContextMenu((prev) => ({ ...prev, isOpen: false }))}
        activeInstance={activeInstance}
        isPlaying={liveActivity.mode === 'playing'}
        currentThemePreset={themeSettings.preset}
        onLaunch={() => handleLaunch()}
        onStopGame={handleStopGame}
        onOpenCreate={() => setIsCreateOpen(true)}
        onTriggerImportFile={() => globalImportInputRef.current?.click()}
        onOpenMods={() => {
          setCurrentTab('mods');
          setIsIslandExpanded(true);
        }}
        onOpenDiscover={() => {
          setCurrentTab('discover');
          setIsIslandExpanded(true);
        }}
        onOpenInstanceSettings={() => {
          if (activeInstance) setSelectedInstanceForSettings(activeInstance);
        }}
        onOpenInstanceFolder={() => {
          if (activeInstance) handleOpenInstanceFolder(activeInstance.id);
        }}
        onOpenAccountsAndSkins={() => setIsAccountOpen(true)}
        onOpenLogs={() => setIsLogsOpen(true)}
        onCycleTheme={handleCycleTheme}
        onOpenGlobalSettings={() => {
          setCurrentTab('settings');
          setIsIslandExpanded(true);
        }}
        onToggleFavorite={handleToggleFavorite}
        onAddToGroup={openGroupPicker}
        onDeleteInstance={handleDeleteActive}
        onDuplicateInstance={handleDuplicateInstance}
        context={menuContext}
        contextGroup={menuGroup}
        onChangeIcon={handleChangeIcon}
        onRenameGroup={handleRenameGroup}
        onDeleteGroup={handleDeleteGroup}
      />

      <ToastContainer toasts={toasts} onDismiss={removeToast} />

      <DynamicIslandHeader
        currentTab={currentTab}
        onTabChange={(tab) => setCurrentTab(tab)}
        activeInstance={activeInstance}
        activeAccount={activeAccount}
        accounts={accounts}
        onSelectAccount={handleSetActiveAccount}
        onOpenAccounts={() => setIsAccountOpen(true)}
        onOpenCreateInstance={() => setIsCreateOpen(true)}
        isIslandExpanded={isIslandExpanded}
        setIsIslandExpanded={setIsIslandExpanded}
        liveActivity={liveActivity}
        onStopGame={handleStopGame}
        onOpenLogs={() => setIsLogsOpen(true)}
        mascotMood={mascotMood}
        onTriggerMascotReaction={() => {
          pulseMascot('celebrating', 1800);
        }}
      />

      <main className="flex-1 flex overflow-hidden relative z-10">
        <div
          className={`flex-1 flex overflow-hidden ${
            isIslandExpanded && currentTab !== 'instances' ? 'pointer-events-none' : ''
          }`}
        >
          <InstancesView
            instances={instances}
            activeInstance={activeInstance}
            onSelectInstance={setActiveInstance}
            onOpenCreate={() => setIsCreateOpen(true)}
            onImportModpack={handleImportModpack}
            onOpenMods={(inst) => {
              setActiveInstance(inst);
              setCurrentTab('mods');
              setIsIslandExpanded(true);
            }}
            onOpenSettings={(inst) => setSelectedInstanceForSettings(inst)}
            onOpenFolder={handleOpenInstanceFolder}
            onOpenLogs={async (inst) => {
              setActiveInstance(inst);
              try {
                const logs = await api.getInstanceLogs(inst.id);
                if (logs && logs.length > 0 && !(logs.length === 1 && logs[0].includes('no hay logs'))) {
                  setGameLogs(logs);
                }
              } catch (e) {
                console.error(e);
              }
              setIsLogsOpen(true);
            }}
            onLaunch={handleLaunch}
            onDeleteInstance={(id) => {
              const inst = instances.find((i) => i.id === id) || (activeInstance?.id === id ? activeInstance : null);
              if (inst) {
                requestDeleteInstance(inst);
              } else {
                handleDeleteInstance(id);
              }
            }}
            onExportInstance={handleExportInstance}
            onToggleFavorite={toggleFavoriteFor}
            onAssignGroup={assignGroupFor}
            playingInstanceId={liveActivity.mode === 'playing' ? activeInstance?.id ?? null : null}
            isLaunching={isLaunching}
            ambientArtworkEnabled={themeSettings.ambientArtworkEnabled}
            renderMode={linuxRenderMode}
            isOverlayOpen={
              Boolean(isIslandExpanded && currentTab !== 'instances') ||
              isCreateOpen ||
              isAccountOpen ||
              isLogsOpen ||
              Boolean(selectedInstanceForSettings) ||
              Boolean(confirmModal?.isOpen) ||
              isGroupPickerOpen
            }
          />
        </div>

        <AnimatePresence>
          {isIslandExpanded && currentTab !== 'instances' && (
            <div className="absolute inset-0 z-30 pointer-events-none">
              <div
                onClick={() => {
                  setIsIslandExpanded(false);
                  setCurrentTab('instances');
                }}
                className="absolute inset-0 pointer-events-auto overlay-scrim"
              />

              <div className="absolute inset-0 flex items-start justify-center pt-2 pb-4 px-4 pointer-events-none">
                <motion.div
                  initial={{ opacity: 0, y: -8, scale: 0.985 }}
                  animate={{ opacity: 1, y: 0, scale: 1 }}
                  exit={{ opacity: 0, y: -6, scale: 0.985 }}
                  transition={getOverlayTransition(themeSettings.motionMode === 'minimal')}
                  style={{ contain: 'layout style' }}
                  className="pointer-events-auto relative w-full max-w-[60rem] h-full max-h-[84vh] workbench-panel overflow-hidden flex flex-col z-10"
                >
                  <AnimatePresence mode="wait" initial={false}>
                    <motion.div
                      key={currentTab}
                      initial={
                        themeSettings.motionMode === 'minimal'
                          ? { opacity: 0 }
                          : { opacity: 0, y: 10, scale: 0.994 }
                      }
                      animate={{ opacity: 1, y: 0, scale: 1 }}
                      exit={
                        themeSettings.motionMode === 'minimal'
                          ? { opacity: 0 }
                          : { opacity: 0, y: -8, scale: 0.994 }
                      }
                      transition={{
                        duration: themeSettings.motionMode === 'minimal' ? 0.08 : 0.2,
                        ease: WORKBENCH_EASE,
                      }}
                      className="w-full h-full flex flex-col overflow-hidden relative"
                    >
                      {currentTab === 'discover' && (
                        <Suspense fallback={null}>
                          <DiscoverView
                            activeInstance={activeInstance}
                            manifest={manifest}
                            onShowToast={addToast}
                            onStartDownloadActivity={startDownloadActivity}
                            onEndDownloadActivity={endDownloadActivity}
                            onModpackInstalled={(inst) => {
                              setInstances((prev) => [inst, ...prev.filter((i) => i.id !== inst.id)]);
                              setActiveInstance(inst);
                              setCurrentTab('instances');
                              setIsIslandExpanded(false);
                            }}
                          />
                        </Suspense>
                      )}

                      {currentTab === 'mods' && (
                        <Suspense fallback={null}>
                          <ModsManagerView
                            activeInstance={activeInstance}
                            refreshKey={contentRefreshKey}
                            onShowToast={addToast}
                            onGoDiscover={() => setCurrentTab('discover')}
                            onImportFiles={(paths) =>
                              activeInstance ? handleImportContent(activeInstance.id, paths) : Promise.resolve()
                            }
                          />
                        </Suspense>
                      )}

                      {currentTab === 'settings' && (
                        <Suspense fallback={null}>
                          <SettingsView
                            activeInstance={activeInstance}
                            onUpdateInstance={handleUpdateInstance}
                            onShowToast={addToast}
                            themeSettings={themeSettings}
                            onUpdateThemeSettings={handleUpdateThemeSettings}
                            onClose={() => {
                              setIsIslandExpanded(false);
                              setCurrentTab('instances');
                            }}
                          />
                        </Suspense>
                      )}
                    </motion.div>
                  </AnimatePresence>
                </motion.div>
              </div>
            </div>
          )}
        </AnimatePresence>
      </main>

      {isDraggingPack && (
        <div className="fixed inset-0 z-[90] overlay-scrim flex items-center justify-center p-4">
          <div className="workbench-panel px-10 py-8 text-center max-w-sm mx-6">
            <div className="w-12 h-12 mx-auto rounded-control bg-[var(--accent-soft)] border border-[var(--accent-border)] flex items-center justify-center mb-3">
              <PackageOpen className="w-6 h-6 text-[var(--accent)]" />
            </div>
            <h2 className="heading-display text-lg font-bold text-ghost-50">
              Suelta el modpack
            </h2>
            <p className="text-xs text-ghost-400 mt-1">
              Se importará como instancia nueva (.mrpack o .zip de CurseForge).
            </p>
          </div>
        </div>
      )}

      {isDraggingContent && (
        <div className="fixed inset-0 z-[90] overlay-scrim flex items-center justify-center p-4">
          <div className="workbench-panel px-10 py-8 text-center max-w-sm mx-6">
            <div className="w-12 h-12 mx-auto rounded-control bg-[var(--accent-soft)] border border-[var(--accent-border)] flex items-center justify-center mb-3">
              <FolderInput className="w-6 h-6 text-[var(--accent)]" />
            </div>
            <h2 className="heading-display text-lg font-bold text-ghost-50">
              Añadir a {activeInstance?.name || 'la instancia'}
            </h2>
            <p className="text-xs text-ghost-400 mt-1">
              Suelta mods (.jar), texturas (.zip) o shaders (.zip) para importarlos a esta instancia.
            </p>
          </div>
        </div>
      )}

      <AnimatePresence>
        {isGroupPickerOpen && (
          <OverlayLayer
            onClose={closeGroupPicker}
            tier="modal"
            maxWidthClass="max-w-sm"
            ariaLabel="Mover a grupo"
            className="p-5"
          >
            <h3 className="heading-display text-base font-bold text-ghost-50">Mover a grupo</h3>
            <p className="text-xs text-ghost-400 mb-3 truncate">
              {activeInstance?.name}
            </p>

            <div className="space-y-1.5 max-h-64 overflow-y-auto pr-1">
              <button
                type="button"
                onClick={() => applyGroup(null)}
                className={`w-full text-left px-3 py-2 rounded-control text-xs ${
                  !activeInstance?.group
                    ? 'bg-[var(--accent-soft)] border border-[var(--accent-border)] font-semibold text-ghost-50'
                    : 'workbench-control text-ghost-200'
                }`}
              >
                Sin grupo
              </button>

              {groupOptions.map((g) => (
                <button
                  key={g}
                  type="button"
                  onClick={() => applyGroup(g)}
                  className={`w-full text-left px-3 py-2 rounded-control text-xs ${
                    activeInstance?.group === g
                      ? 'bg-[var(--accent-soft)] border border-[var(--accent-border)] font-semibold text-ghost-50'
                      : 'workbench-control text-ghost-200'
                  }`}
                >
                  {g}
                </button>
              ))}

              {groupOptions.length === 0 && (
                <p className="text-xs text-ghost-400 pt-2">
                  No hay grupos todavía. Crea uno con “Grupo” en la barra de arriba.
                </p>
              )}
            </div>

            <div className="flex justify-end pt-4">
              <button
                type="button"
                onClick={closeGroupPicker}
                className="px-4 py-2 btn-ghost text-xs font-medium"
              >
                Cancelar
              </button>
            </div>
          </OverlayLayer>
        )}
      </AnimatePresence>

      <StatusFooterDock
        activeInstance={activeInstance}
        activeAccount={activeAccount}
        isGameRunning={liveActivity.mode === 'playing'}
        onOpenAccountModal={() => setIsAccountOpen(true)}
        onRefreshSession={
          activeAccount && activeAccount.account_type !== 'Offline'
            ? () => handleRefreshAccountSession(activeAccount.id)
            : undefined
        }
        onOpenLogs={() => setIsLogsOpen(true)}
      />

      <Suspense fallback={null}>
        {visitedModals.create && (
          <CreateInstanceModal
            isOpen={isCreateOpen}
            onClose={() => setIsCreateOpen(false)}
            onCreate={handleCreateInstance}
            manifest={manifest}
          />
        )}

        {visitedModals.settings && (
          <ModalErrorBoundary
            fallbackTitle="Error en Ajustes de Estancia"
            onReset={() => setSelectedInstanceForSettings(null)}
          >
            <InstanceSettingsModal
              isOpen={!!selectedInstanceForSettings}
              instance={selectedInstanceForSettings}
              onClose={() => setSelectedInstanceForSettings(null)}
              onUpdate={handleUpdateInstance}
              onShowToast={addToast}
              initialTab={settingsTab}
            />
          </ModalErrorBoundary>
        )}

        {visitedModals.account && (
          <AccountModal
            isOpen={isAccountOpen}
            onClose={() => setIsAccountOpen(false)}
            accounts={accounts}
            onAddAccount={handleAddAccount}
            onLoginElyBy={handleLoginElyBy}
            onLoginMicrosoft={handleLoginMicrosoft}
            onAccountAuthenticated={(acc) =>
              syncAccountIntoState(acc, 'Cuenta Microsoft Premium Conectada')
            }
            onSetActive={handleSetActiveAccount}
            onRefreshSession={handleRefreshAccountSession}
            onDeleteAccount={handleDeleteAccount}
            onUpdateSkin={handleUpdateSkin}
          />
        )}

        {visitedModals.logs && (
          <GameLogsModal
            isOpen={isLogsOpen}
            instanceId={activeInstance?.id}
            instanceName={activeInstance?.name || 'Minecraft'}
            instanceLoader={activeInstance?.loader}
            logs={gameLogs}
            isRunning={liveActivity.mode === 'playing'}
            onClose={() => setIsLogsOpen(false)}
            onClearLogs={() => setGameLogs([])}
            onStopGame={handleStopGame}
            onApplyCrashAction={handleApplyCrashAction}
          />
        )}
      </Suspense>

      <ConfirmModal
        isOpen={Boolean(confirmModal?.isOpen)}
        title={confirmModal?.title || ''}
        description={confirmModal?.description || ''}
        confirmLabel={confirmModal?.confirmLabel}
        cancelLabel={confirmModal?.cancelLabel}
        variant={confirmModal?.variant}
        inputConfig={confirmModal?.inputConfig}
        onConfirm={(val) => confirmModal?.onConfirm(val)}
        onClose={() => setConfirmModal(null)}
      />
      </div>
    </MotionProvider>
  );
}
export default App;
