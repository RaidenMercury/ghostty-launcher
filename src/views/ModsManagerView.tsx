import React, { useState, useEffect, useRef } from 'react';
import { useWindowedList } from '../hooks/useWindowedList';
import {
  Search,
  RefreshCw,
  FolderOpen,
  Download,
  Trash2,
  Package,
  Upload,
  ArrowUpCircle,
  CheckCircle2,
  AlertCircle,
  Pin,
  PinOff,
  ShieldAlert,
  Info,
} from 'lucide-react';
import { Instance, ModAuditResult, ModFileInfo, ContentUpdateInfo } from '../types';
import { api } from '../services/api';
import { InstanceIcon } from '../components/InstanceIcon';
import { GhosttyMascot } from '../components/GhosttyMascot';
import { ContextMenu } from '../components/ContextMenu';
import { useI18n } from '../utils/i18n';

interface ModsManagerViewProps {
  activeInstance: Instance | null;
  refreshKey?: number;
  onShowToast: (type: 'success' | 'warning' | 'error' | 'info', title: string, message?: string) => void;
  onGoDiscover?: () => void;
  onImportFiles?: (paths: string[]) => Promise<void>;
}

export const ModsManagerView: React.FC<ModsManagerViewProps> = ({
  activeInstance,
  refreshKey,
  onShowToast,
  onGoDiscover,
  onImportFiles,
}) => {
  const { t, language } = useI18n();
  const [mods, setMods] = useState<ModFileInfo[]>([]);
  const iconRequest = useRef(0);
  const fileInputRef = useRef<HTMLInputElement | null>(null);
  const [loading, setLoading] = useState(false);
  const [search, setSearch] = useState('');
  const [filterState, setFilterState] = useState<'all' | 'enabled' | 'disabled'>('all');
  const [kind, setKind] = useState<'mods' | 'resourcepacks' | 'shaderpacks'>('mods');
  const [checkingUpdates, setCheckingUpdates] = useState(false);
  const [updatesByFile, setUpdatesByFile] = useState<Record<string, ContentUpdateInfo>>({});
  const [unverifiedSet, setUnverifiedSet] = useState<Set<string>>(new Set());
  const [hasCheckedUpdates, setHasCheckedUpdates] = useState(false);
  const [updatingFiles, setUpdatingFiles] = useState<Set<string>>(new Set());
  const [updatingAll, setUpdatingAll] = useState(false);
  const [pinnedSet, setPinnedSet] = useState<Set<string>>(new Set());
  const [auditing, setAuditing] = useState(false);
  const [auditReport, setAuditReport] = useState<ModAuditResult | null>(null);
  const [contentMenu, setContentMenu] = useState<{
    x: number;
    y: number;
    mod: ModFileInfo;
  } | null>(null);
  const updateScopeRef = useRef(0);

  const kindMeta = {
    mods: {
      label: t.mods_tab_mods,
      plural: 'mods',
      hint: t.mods_hint_mods,
    },
    resourcepacks: {
      label: t.mods_tab_textures,
      plural: language === 'es' ? 'paquetes de recursos' : 'resource packs',
      hint: t.mods_hint_textures,
    },
    shaderpacks: {
      label: t.mods_tab_shaders,
      plural: 'shaders',
      hint: t.mods_hint_shaders,
    },
  };

  useEffect(() => {
    updateScopeRef.current += 1;
    setUpdatesByFile({});
    setUnverifiedSet(new Set());
    setHasCheckedUpdates(false);
    setUpdatingFiles(new Set());
    setUpdatingAll(false);
    setAuditReport(null);
    if (activeInstance) {
      loadMods();
    }
  }, [activeInstance, kind, refreshKey]);

  const handleManualFileInput = async (e: React.ChangeEvent<HTMLInputElement>) => {
    if (!activeInstance || !e.target.files || e.target.files.length === 0) return;
    const fileList = Array.from(e.target.files);
    e.target.value = '';

    const paths: string[] = [];
    for (const file of fileList) {
      const nativePath = (file as any).path;
      if (nativePath) {
        paths.push(nativePath);
      }
    }

    if (paths.length > 0) {
      if (onImportFiles) {
        await onImportFiles(paths);
      } else {
        try {
          setLoading(true);
          await api.importLocalContent(activeInstance.id, paths);
          await loadMods();
          onShowToast('success', 'Archivos importados', `${paths.length} archivo(s) añadidos.`);
        } catch (err: any) {
          onShowToast('error', 'Error al importar', err.toString());
        } finally {
          setLoading(false);
        }
      }
    } else {
      onShowToast(
        'warning',
        'Arrastra los archivos',
        language === 'es'
          ? 'Arrastra y suelta tus archivos (.jar / .zip) directamente dentro de la ventana del launcher.'
          : 'Drag and drop your (.jar / .zip) files directly onto the launcher window.'
      );
    }
  };

  const loadMods = async () => {
    if (!activeInstance) return;
    try {
      setLoading(true);
      const [list, pins] = await Promise.all([
        api.getInstanceMods(activeInstance.id, kind),
        api.getPinnedContent(activeInstance.id, kind).catch(() => [] as string[]),
      ]);
      setMods(list);
      setPinnedSet(new Set(pins));
      void loadIcons(list.map((m) => m.filename));
    } catch (e: any) {
      onShowToast('error', 'Error al cargar contenido', e.toString());
    } finally {
      setLoading(false);
    }
  };

  const handleTogglePin = async (filename: string) => {
    if (!activeInstance) return;
    try {
      const updatedPins = await api.toggleContentPin(activeInstance.id, filename, kind);
      setPinnedSet(new Set(updatedPins));
    } catch (e: any) {
      onShowToast('error', 'Error al fijar versión', String(e));
    }
  };

  const handleAuditMods = async () => {
    if (!activeInstance || auditing) return;
    try {
      setAuditing(true);
      const report = await api.auditInstanceMods(activeInstance.id);
      setAuditReport(report);
    } catch (e: any) {
      onShowToast('error', 'Error ejecutando auditoría', String(e));
    } finally {
      setAuditing(false);
    }
  };

  const loadIcons = async (filenames: string[]) => {
    if (!activeInstance) return;
    const token = ++iconRequest.current;

    for (let i = 0; i < filenames.length; i += 8) {
      if (token !== iconRequest.current) return;
      const chunk = filenames.slice(i, i + 8);
      try {
        const pairs = await api.getModIcons(activeInstance.id, chunk, kind);
        if (token !== iconRequest.current) return;
        setMods((prev) =>
          prev.map((mod) => {
            const hit = pairs.find(([name]) => name === mod.filename);
            return hit && hit[1] ? { ...mod, icon: hit[1] } : mod;
          })
        );
      } catch {
        /* sin icono: se queda el placeholder */
      }
      await new Promise((resolve) => setTimeout(resolve, 16));
    }
  };

  const handleToggle = async (mod: ModFileInfo) => {
    if (!activeInstance) return;
    try {
      const updated = await api.toggleInstanceMod(activeInstance.id, mod.filename, kind);
      setMods((prev) =>
        prev.map((m) =>
          m.filename.replace(/(\.disabled)+$/, '') === mod.filename.replace(/(\.disabled)+$/, '')
            ? updated
            : m
        )
      );
      if (mod.filename !== updated.filename) {
        setUpdatesByFile((prev) => {
          const entry = prev[mod.filename];
          if (!entry) return prev;
          const next = { ...prev };
          delete next[mod.filename];
          next[updated.filename] = { ...entry, filename: updated.filename };
          return next;
        });
        setUnverifiedSet((prev) => {
          if (!prev.has(mod.filename)) return prev;
          const next = new Set(prev);
          next.delete(mod.filename);
          next.add(updated.filename);
          return next;
        });
      }
      onShowToast('info', updated.enabled ? 'Mod Activado' : 'Mod Desactivado', updated.filename);
    } catch (e: any) {
      onShowToast('error', 'Fallo al alternar mod', e.toString());
    }
  };

  const handleDelete = async (filename: string) => {
    if (!activeInstance) return;
    try {
      await api.deleteInstanceMod(activeInstance.id, filename, kind);
      const cleanTarget = filename.replace(/(\.disabled)+$/, '');
      setMods((prev) =>
        prev.filter((m) => m.filename.replace(/(\.disabled)+$/, '') !== cleanTarget)
      );
      setUpdatesByFile((prev) => {
        if (!prev[filename]) return prev;
        const next = { ...prev };
        delete next[filename];
        return next;
      });
      setUnverifiedSet((prev) => {
        if (!prev.has(filename)) return prev;
        const next = new Set(prev);
        next.delete(filename);
        return next;
      });
      onShowToast('info', 'Mod Eliminado', cleanTarget);
    } catch (e: any) {
      onShowToast('error', 'Error al eliminar mod', e.toString());
    }
  };

  const applySingleUpdateResult = (oldFilename: string, res: Awaited<ReturnType<typeof api.updateContentItem>>) => {
    setMods((prev) => {
      const exists = prev.some((m) => m.filename === oldFilename);
      if (!exists) return [res.updated_file, ...prev];
      return prev.map((m) => (m.filename === oldFilename ? res.updated_file : m));
    });
    setUpdatesByFile((prev) => {
      const next = { ...prev };
      delete next[oldFilename];
      return next;
    });
    void loadIcons([res.updated_file.filename]);
  };

  const handleCheckUpdates = async () => {
    if (!activeInstance || checkingUpdates || updatingAll) return;
    const scopeToken = updateScopeRef.current;
    try {
      setCheckingUpdates(true);
      const res = await api.checkContentUpdates(activeInstance.id, kind);
      if (scopeToken !== updateScopeRef.current) return;

      const nextMap: Record<string, ContentUpdateInfo> = {};
      for (const item of res.updates) {
        nextMap[item.filename] = item;
      }
      setUpdatesByFile(nextMap);
      setUnverifiedSet(new Set(res.unverified_files));
      setHasCheckedUpdates(true);

      if (res.updates.length > 0) {
        onShowToast(
          'info',
          language === 'es' ? 'Actualizaciones disponibles' : 'Updates available',
          language === 'es'
            ? `${res.updates.length} elemento(s) actualizable(s) (${res.checked_count}/${res.total_files} verificados en Modrinth).`
            : `${res.updates.length} item(s) can be updated (${res.checked_count}/${res.total_files} verified on Modrinth).`
        );
      } else if (res.checked_count > 0) {
        onShowToast(
          'success',
          language === 'es' ? 'Todo al día' : 'All up to date',
          language === 'es'
            ? `${res.checked_count} archivo(s) verificados en Modrinth sin actualizaciones pendientes.`
            : `${res.checked_count} file(s) verified on Modrinth with no pending updates.`
        );
      } else if (res.total_files > 0) {
        onShowToast(
          'warning',
          language === 'es' ? 'Sin archivos verificables' : 'No verifiable files',
          language === 'es'
            ? 'Ningún archivo coincide por hash SHA-1 con Modrinth (origen local o externo).'
            : 'No files matched Modrinth by SHA-1 hash (local or external source).'
        );
      }
    } catch (e: any) {
      if (scopeToken === updateScopeRef.current) {
        onShowToast(
          'error',
          language === 'es' ? 'Error buscando actualizaciones' : 'Failed to check updates',
          e.toString()
        );
      }
    } finally {
      if (scopeToken === updateScopeRef.current) {
        setCheckingUpdates(false);
      }
    }
  };

  const handleUpdateSingle = async (filename: string) => {
    if (!activeInstance || updatingFiles.has(filename)) return;
    const updateInfo = updatesByFile[filename];
    if (!updateInfo) return;
    const scopeToken = updateScopeRef.current;

    setUpdatingFiles((prev) => new Set(prev).add(filename));
    try {
      const res = await api.updateContentItem(
        activeInstance.id,
        kind,
        filename,
        updateInfo.latest_version_id
      );
      if (scopeToken !== updateScopeRef.current) return;

      applySingleUpdateResult(filename, res);
      if (res.missing_dependencies.length > 0) {
        onShowToast(
          'warning',
          language === 'es' ? 'Actualizado (revisa dependencias)' : 'Updated (check dependencies)',
          language === 'es'
            ? `${res.updated_file.filename} -> v${res.version_number}. Requiere: ${res.missing_dependencies.join(', ')}`
            : `${res.updated_file.filename} -> v${res.version_number}. Requires: ${res.missing_dependencies.join(', ')}`
        );
      } else {
        onShowToast(
          'success',
          language === 'es' ? 'Actualización completada' : 'Update complete',
          `${res.updated_file.filename} (v${res.version_number})`
        );
      }
    } catch (e: any) {
      if (scopeToken === updateScopeRef.current) {
        onShowToast(
          'error',
          language === 'es' ? 'Error al actualizar' : 'Update failed',
          `${filename}: ${e.toString()}`
        );
      }
    } finally {
      setUpdatingFiles((prev) => {
        const next = new Set(prev);
        next.delete(filename);
        return next;
      });
    }
  };

  const handleUpdateAll = async () => {
    if (!activeInstance || updatingAll) return;
    const queue = Object.values(updatesByFile).filter((item) => {
      const key = item.filename.replace(/(\.disabled)+$/, '');
      return !item.pinned && !pinnedSet.has(key);
    });
    if (queue.length === 0) return;

    const scopeToken = updateScopeRef.current;
    setUpdatingAll(true);
    let succeeded = 0;
    let failed = 0;
    const missingDeps = new Set<string>();

    try {
      for (const item of queue) {
        if (scopeToken !== updateScopeRef.current) break;

        setUpdatingFiles((prev) => new Set(prev).add(item.filename));
        try {
          const res = await api.updateContentItem(
            activeInstance.id,
            kind,
            item.filename,
            item.latest_version_id
          );
          if (scopeToken !== updateScopeRef.current) break;

          applySingleUpdateResult(item.filename, res);
          succeeded += 1;
          for (const dep of res.missing_dependencies) {
            missingDeps.add(dep);
          }
        } catch {
          failed += 1;
        } finally {
          setUpdatingFiles((prev) => {
            const next = new Set(prev);
            next.delete(item.filename);
            return next;
          });
        }
      }

      if (scopeToken === updateScopeRef.current) {
        const depNote =
          missingDeps.size > 0
            ? language === 'es'
              ? ` | Dependencias requeridas faltantes: ${Array.from(missingDeps).join(', ')}`
              : ` | Missing required dependencies: ${Array.from(missingDeps).join(', ')}`
            : '';

        if (failed > 0 || missingDeps.size > 0) {
          onShowToast(
            failed > 0 ? 'warning' : 'info',
            language === 'es' ? 'Actualización masiva finalizada' : 'Bulk update finished',
            language === 'es'
              ? `${succeeded} actualizado(s), ${failed} fallido(s).${depNote}`
              : `${succeeded} updated, ${failed} failed.${depNote}`
          );
        } else {
          onShowToast(
            'success',
            language === 'es' ? 'Todos actualizados' : 'All updated',
            language === 'es'
              ? `${succeeded} elemento(s) actualizados correctamente.`
              : `${succeeded} item(s) updated successfully.`
          );
        }
      }
    } finally {
      if (scopeToken === updateScopeRef.current) {
        setUpdatingAll(false);
      }
    }
  };

  const handleOpenFolder = async () => {
    if (!activeInstance) return;
    try {
      await api.openInstanceFolder(activeInstance.id);
      onShowToast('info', 'Carpeta Abierta', `Mostrando archivos de ${activeInstance.name}`);
    } catch (e: any) {
      onShowToast('error', 'Error al abrir carpeta', e.toString());
    }
  };

  const filteredMods = mods.filter((mod) => {
    const matchesSearch = mod.filename.toLowerCase().includes(search.toLowerCase());
    const matchesStatus =
      filterState === 'all'
        ? true
        : filterState === 'enabled'
        ? mod.enabled
        : !mod.enabled;
    return matchesSearch && matchesStatus;
  });

  const windowed = useWindowedList(filteredMods.length, 58);

  const enabledCount = mods.filter((m) => m.enabled).length;
  const disabledCount = mods.length - enabledCount;
  const totalSizeBytes = mods.reduce((acc, m) => acc + m.size, 0);
  const availableUpdatesCount = Object.values(updatesByFile).filter((item) => {
    const key = item.filename.replace(/(\.disabled)+$/, '');
    return !item.pinned && !pinnedSet.has(key);
  }).length;
  const isHorizon = activeInstance?.loader?.toLowerCase() === 'horizon';

  if (!activeInstance) {
    return (
      <div className="flex-1 flex flex-col items-center justify-center p-12 text-center select-none">
        <GhosttyMascot
          mood="idle"
          size="lg"
          caption={t.mods_select_instance_prompt}
        />
      </div>
    );
  }

  return (
    <div className="flex-1 flex flex-col overflow-hidden select-none">
      <div className="px-6 pt-5 pb-4 border-b glass-divider space-y-3.5 shrink-0">
        <div className="flex flex-wrap items-center justify-between gap-4">
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded-control bg-black/25 border border-[var(--glass-border)] p-1.5 flex items-center justify-center shrink-0">
              <InstanceIcon icon={activeInstance.icon} alt={activeInstance.name} />
            </div>
            <div>
              <div className="flex items-center gap-2">
                <h2 className="heading-display text-xl font-extrabold text-ghost-50">
                  {activeInstance.name}
                </h2>
                <span className="text-[11px] px-2 py-0.5 rounded bg-[var(--accent-soft)] border border-[var(--accent-border)] uppercase font-semibold tabular-nums text-ghost-100">
                  {isHorizon ? 'Horizon Rust' : activeInstance.loader} {activeInstance.mc_version}
                </span>
              </div>
              <p className="text-xs text-ghost-400">
                {kindMeta[kind].hint}
              </p>
            </div>
          </div>

          <div className="flex items-center gap-5 text-xs tabular-nums">
            {kind === 'mods' ? (
              <>
                <div>
                  <span className="text-ghost-400 block text-[11px]">{t.mods_count_active}</span>
                  <span className="text-sm font-bold text-emerald-400">{enabledCount}</span>
                </div>
                <div className="border-l border-white/[0.08] pl-4">
                  <span className="text-ghost-400 block text-[11px]">{t.mods_count_inactive}</span>
                  <span className="text-sm font-bold text-ghost-200">{disabledCount}</span>
                </div>
              </>
            ) : (
              <div>
                <span className="text-ghost-400 block text-[11px]">{t.mods_count_files}</span>
                <span className="text-sm font-bold text-ghost-200">{mods.length}</span>
              </div>
            )}
            <div className="border-l border-white/[0.08] pl-4">
              <span className="text-ghost-400 block text-[11px]">{t.mods_total_size}</span>
              <span className="text-sm font-bold text-ghost-100">
                {(totalSizeBytes / (1024 * 1024)).toFixed(1)} MB
              </span>
            </div>
          </div>
        </div>

        <div className="flex items-center gap-1 p-1 rounded-control workbench-control text-xs w-fit">
          {(['mods', 'resourcepacks', 'shaderpacks'] as const).map((k) => (
            <button
              key={k}
              type="button"
              onClick={() => {
                setKind(k);
                setSearch('');
              }}
              className={`px-3 py-1 rounded-[4px] transition-colors ${
                kind === k ? 'bg-[var(--accent)] text-[var(--accent-fg)] font-semibold' : 'text-ghost-300 hover:text-ghost-50'
              }`}
            >
              {kindMeta[k].label}
            </button>
          ))}
        </div>

        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex items-center gap-2.5 flex-1 sm:flex-initial">
            <div className="relative w-full sm:w-64">
              <Search className="w-3.5 h-3.5 absolute left-3 top-2.5 text-ghost-400" />
              <input
                type="text"
                placeholder={t.mods_search_placeholder}
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                className="w-full pl-9 pr-3 py-1.5 input-ghost text-xs placeholder:text-ghost-400"
              />
            </div>

            {kind === 'mods' && (
            <div className="flex items-center gap-1 p-1 rounded-control workbench-control text-xs">
              {(['all', 'enabled', 'disabled'] as const).map((st) => (
                <button
                  key={st}
                  onClick={() => setFilterState(st)}
                  className={`px-2.5 py-1 rounded-[4px] transition-colors ${
                    filterState === st
                      ? 'bg-[var(--accent)] text-[var(--accent-fg)] font-semibold'
                      : 'text-ghost-300 hover:text-ghost-50'
                  }`}
                >
                  {st === 'all'
                    ? t.mods_filter_all
                    : st === 'enabled'
                    ? t.mods_filter_enabled
                    : t.mods_filter_disabled}
                </button>
              ))}
            </div>
            )}
          </div>

          <div className="flex items-center gap-2 flex-wrap">
            <input
              ref={fileInputRef}
              type="file"
              multiple
              accept=".jar,.zip"
              className="hidden"
              onChange={handleManualFileInput}
            />

            {kind === 'mods' && !isHorizon && (
              <button
                type="button"
                onClick={handleAuditMods}
                disabled={auditing || mods.length === 0}
                className="flex items-center gap-1.5 px-3 py-1.5 btn-ghost text-xs font-medium disabled:opacity-45"
                title="Analizar dependencias faltantes, mods duplicados y archivos corruptos"
              >
                <ShieldAlert className={`w-3.5 h-3.5 text-[var(--accent)] ${auditing ? 'animate-pulse' : ''}`} />
                <span>{auditing ? 'Auditando...' : 'Auditar Mods'}</span>
              </button>
            )}

            <button
              type="button"
              onClick={handleCheckUpdates}
              disabled={checkingUpdates || updatingAll || mods.length === 0}
              className="flex items-center gap-1.5 px-3 py-1.5 btn-ghost text-xs font-medium disabled:opacity-45"
              title={t.mods_check_updates}
            >
              <RefreshCw className={`w-3.5 h-3.5 ${checkingUpdates ? 'animate-spin' : ''}`} />
              <span>{checkingUpdates ? t.mods_checking_updates : t.mods_check_updates}</span>
            </button>

            {availableUpdatesCount > 0 && (
              <button
                type="button"
                onClick={handleUpdateAll}
                disabled={updatingAll || checkingUpdates}
                className="flex items-center gap-1.5 px-3.5 py-1.5 glass-button-primary font-semibold text-xs disabled:opacity-50"
              >
                <ArrowUpCircle className={`w-3.5 h-3.5 ${updatingAll ? 'animate-pulse' : ''}`} />
                <span>
                  {updatingAll
                    ? t.mods_updating_all
                    : `${t.mods_update_all} (${availableUpdatesCount})`}
                </span>
              </button>
            )}

            <button
              type="button"
              onClick={() => fileInputRef.current?.click()}
              className="flex items-center gap-1.5 px-3 py-1.5 btn-ghost text-xs font-medium"
              title={
                language === 'es'
                  ? 'Importar mods (.jar), texturas o shaders (.zip)'
                  : 'Import mods (.jar), textures or shaders (.zip)'
              }
            >
              <Upload className="w-3.5 h-3.5 text-ghost-300" />
              <span>{t.mods_import_btn}</span>
            </button>

            {onGoDiscover && (
              <button
                onClick={onGoDiscover}
                className="flex items-center gap-1.5 px-3.5 py-1.5 glass-button-primary font-semibold text-xs"
              >
                <Download className="w-3.5 h-3.5" />
                <span>{t.mods_add_resources_btn}</span>
              </button>
            )}

            <button
              onClick={handleOpenFolder}
              className="flex items-center gap-1.5 px-3 py-1.5 btn-ghost text-xs font-medium"
              title={language === 'es' ? 'Abrir carpeta de contenido' : 'Open content folder'}
            >
              <FolderOpen className="w-3.5 h-3.5" />
              <span>{t.mods_folder_btn}</span>
            </button>

            <button
              onClick={loadMods}
              className="p-1.5 btn-ghost text-ghost-300 hover:text-ghost-50"
              title={language === 'es' ? 'Recargar contenido' : 'Reload content'}
            >
              <RefreshCw className={`w-3.5 h-3.5 ${loading ? 'animate-spin' : ''}`} />
            </button>
          </div>
        </div>

        {isHorizon && kind === 'mods' && (
          <div className="p-3 workbench-surface border-[var(--accent-border)] flex items-center gap-2.5 text-xs text-ghost-200">
            <Info className="w-4 h-4 text-[var(--accent)] shrink-0" />
            <span>
              Horizon Rust utiliza un motor nativo sin JVM ni cargadores Java; los archivos JAR de mods no aplican a esta instancia. Puedes gestionar resource packs desde la pestaña Texturas.
            </span>
          </div>
        )}

        {auditReport && (
          <div className="p-3.5 workbench-surface space-y-2 max-h-48 overflow-y-auto">
            <div className="flex items-center justify-between text-xs">
              <span className="font-semibold text-ghost-100">
                Auditoría local ({auditReport.scanned_files} archivos · {auditReport.error_count} error(es), {auditReport.warning_count} aviso(s))
              </span>
              <button
                type="button"
                onClick={() => setAuditReport(null)}
                className="text-[11px] text-ghost-400 hover:text-ghost-200"
              >
                Ocultar
              </button>
            </div>
            {auditReport.issues.length === 0 ? (
              <div className="flex items-center gap-2 text-xs text-emerald-300">
                <CheckCircle2 className="w-4 h-4 shrink-0" />
                <span>Sin archivos corruptos, duplicados ni dependencias faltantes detectadas.</span>
              </div>
            ) : (
              auditReport.issues.map((issue, idx) => (
                <div
                  key={`${issue.kind}-${issue.filename}-${idx}`}
                  className={`p-2 rounded border text-xs ${
                    issue.severity === 'error'
                      ? 'bg-red-500/10 border-red-500/30 text-red-200'
                      : issue.severity === 'warning'
                      ? 'bg-amber-500/10 border-amber-500/30 text-amber-200'
                      : 'bg-white/[0.04] border-white/10 text-ghost-200'
                  }`}
                >
                  <div className="font-semibold">{issue.filename}</div>
                  <div className="text-[11px] opacity-90">{issue.detail}</div>
                  <div className="text-[11px] opacity-75 mt-0.5">{issue.suggestion}</div>
                </div>
              ))
            )}
          </div>
        )}
      </div>

      <div ref={windowed.ref} onScroll={windowed.onScroll} className="flex-1 overflow-y-auto px-6 py-3">
        {loading ? (
          <div className="py-16 flex flex-col items-center justify-center">
            <GhosttyMascot mood="loading" size="md" caption={`Escaneando ${kindMeta[kind].plural}...`} />
          </div>
        ) : filteredMods.length === 0 ? (
          <div className="py-16 flex flex-col items-center justify-center">
            <GhosttyMascot
              mood="idle"
              size="md"
              caption={t.mods_empty_desc}
            />
          </div>
        ) : (
          <div className="space-y-1.5">
            {windowed.padTop > 0 && <div style={{ height: windowed.padTop }} />}
            {filteredMods.slice(windowed.start, windowed.end).map((mod) => {
              const cleanName = mod.filename.replace(/(\.disabled)+$/, '');
              const updateInfo = updatesByFile[mod.filename];
              const isUpdating = updatingFiles.has(mod.filename);
              const isPinned = pinnedSet.has(cleanName);
              const isUnverified = hasCheckedUpdates && unverifiedSet.has(mod.filename);
              const isVerifiedUpToDate = hasCheckedUpdates && !updateInfo && !isUnverified;

              return (
                <div
                  key={mod.filename}
                  onContextMenu={(e) => {
                    e.preventDefault();
                    e.stopPropagation();
                    setContentMenu({ x: e.clientX, y: e.clientY, mod });
                  }}
                  className="row-deferred flex items-center justify-between py-2.5 px-3 bg-white/[0.025] hover:bg-white/[0.06] border border-transparent hover:border-white/[0.08] transition-colors rounded-xl group cursor-context-menu"
                >
                  <div className="flex items-center gap-3 min-w-0 pr-4">
                    {kind === 'mods' && (
                    <button
                      type="button"
                      onClick={() => handleToggle(mod)}
                      role="switch"
                      aria-checked={mod.enabled}
                      className={`btn-tactile relative inline-flex h-5 w-9 shrink-0 cursor-pointer rounded-full border transition-colors duration-100 ${
                        mod.enabled
                          ? 'accent-bg border-transparent'
                          : 'bg-black/40 border-white/15'
                      }`}
                      title={mod.enabled ? t.mods_toggle_off : t.mods_toggle_on}
                    >
                      <span
                        className={`pointer-events-none inline-block h-3.5 w-3.5 transform rounded-full bg-white transition-transform duration-100 mt-0.5 ${
                          mod.enabled ? 'translate-x-4' : 'translate-x-0.5 opacity-60'
                        }`}
                      />
                    </button>
                    )}

                    <div className="w-8 h-8 rounded-[6px] bg-black/30 border border-white/10 flex items-center justify-center shrink-0 overflow-hidden">
                      {mod.icon ? (
                        <img
                          src={mod.icon}
                          alt=""
                          className="w-full h-full object-cover"
                          loading="lazy"
                          decoding="async"
                        />
                      ) : (
                        <Package className="w-4 h-4 text-ghost-400" />
                      )}
                    </div>

                    <div className="min-w-0 flex items-center gap-2">
                      <h4
                        className={`text-xs truncate ${
                          mod.enabled ? 'text-ghost-50 font-medium' : 'text-ghost-400 line-through'
                        }`}
                      >
                        {cleanName}
                      </h4>
                      {isPinned && (
                        <span
                          className="shrink-0 inline-flex items-center gap-1 text-[10px] px-2 py-0.5 rounded bg-amber-500/15 border border-amber-500/30 text-amber-200"
                          title="Versión fijada (excluida de Actualizar todos)"
                        >
                          <Pin className="w-2.5 h-2.5" />
                          <span>Fijado</span>
                        </span>
                      )}
                      {updateInfo && (
                        <span
                          className="shrink-0 inline-flex items-center gap-1 text-[10px] px-2 py-0.5 rounded bg-emerald-500/15 border border-emerald-500/30 text-emerald-300"
                          title={updateInfo.latest_version_name}
                        >
                          {updateInfo.current_version_number ? `${updateInfo.current_version_number} -> ` : ''}
                          {updateInfo.latest_version_number}
                        </span>
                      )}
                      {isVerifiedUpToDate && (
                        <span
                          className="shrink-0 inline-flex items-center gap-1 text-[10px] px-1.5 py-0.5 rounded bg-white/5 text-ghost-400"
                          title={t.mods_up_to_date}
                        >
                          <CheckCircle2 className="w-3 h-3 text-emerald-400" />
                          <span>{t.mods_up_to_date}</span>
                        </span>
                      )}
                      {isUnverified && (
                        <span
                          className="shrink-0 inline-flex items-center gap-1 text-[10px] px-1.5 py-0.5 rounded bg-amber-500/10 text-amber-300/80 border border-amber-500/20"
                          title={t.mods_unverified}
                        >
                          <AlertCircle className="w-3 h-3" />
                          <span>{language === 'es' ? 'Local' : 'Local'}</span>
                        </span>
                      )}
                    </div>
                  </div>

                  <div className="flex items-center gap-2 shrink-0">
                    {updateInfo && (
                      <button
                        type="button"
                        onClick={() => handleUpdateSingle(mod.filename)}
                        disabled={isUpdating || updatingAll}
                        className="flex items-center gap-1 px-2.5 py-1 rounded-control bg-emerald-500/20 border border-emerald-500/35 text-emerald-300 hover:bg-emerald-500/30 text-[11px] font-semibold disabled:opacity-50"
                        title={`${t.mods_update_one}: ${updateInfo.latest_version_number}`}
                      >
                        <ArrowUpCircle className={`w-3.5 h-3.5 ${isUpdating ? 'animate-spin' : ''}`} />
                        <span>{isUpdating ? t.mods_updating_one : t.mods_update_one}</span>
                      </button>
                    )}

                    <button
                      type="button"
                      onClick={() => handleTogglePin(mod.filename)}
                      className={`p-1.5 rounded-control transition-colors ${
                        isPinned
                          ? 'text-amber-300 bg-amber-500/15 hover:bg-amber-500/25'
                          : 'text-ghost-400 hover:text-ghost-100 hover:bg-white/[0.06] opacity-70 group-hover:opacity-100'
                      }`}
                      title={isPinned ? 'Desbloquear versión' : 'Fijar versión (evitar Actualizar todos)'}
                    >
                      {isPinned ? <PinOff className="w-3.5 h-3.5" /> : <Pin className="w-3.5 h-3.5" />}
                    </button>

                    <span className="text-[11px] text-ghost-400 tabular-nums">
                      {(mod.size / (1024 * 1024)).toFixed(2)} MB
                    </span>

                    <button
                      onClick={() => handleDelete(mod.filename)}
                      disabled={isUpdating}
                      className="p-1.5 rounded-control text-ghost-400 hover:text-red-400 hover:bg-red-500/10 opacity-70 group-hover:opacity-100 transition-opacity disabled:opacity-40"
                      title={t.mods_delete_title}
                    >
                      <Trash2 className="w-3.5 h-3.5" />
                    </button>
                  </div>
                </div>
              );
            })}
            {windowed.padBottom > 0 && <div style={{ height: windowed.padBottom }} />}
          </div>
        )}
      </div>

      <ContextMenu
        menu={{
          isOpen: Boolean(contentMenu),
          x: contentMenu?.x ?? 0,
          y: contentMenu?.y ?? 0,
        }}
        onClose={() => setContentMenu(null)}
        context="content"
        contentTarget={
          contentMenu
            ? (() => {
                const targetMod = contentMenu.mod;
                const cleanName = targetMod.filename.replace(/(\.disabled)+$/, '');
                const updateInfo = updatesByFile[targetMod.filename];
                return {
                  mod: targetMod,
                  cleanName,
                  kindLabel: kindMeta[kind].label,
                  updateVersion: updateInfo?.latest_version_number,
                  isPinned: pinnedSet.has(cleanName),
                  isUpdating: updatingFiles.has(targetMod.filename),
                  updatingAll,
                  canToggleEnabled: kind === 'mods',
                  onUpdateSingle: () => handleUpdateSingle(targetMod.filename),
                  onTogglePin: () => handleTogglePin(targetMod.filename),
                  onToggleEnabled: () => handleToggle(targetMod),
                  onOpenFolder: handleOpenFolder,
                  onCopyName: () => {
                    navigator.clipboard?.writeText(cleanName).catch(() => {});
                    onShowToast('info', 'Nombre copiado', cleanName);
                  },
                  onDelete: () => handleDelete(targetMod.filename),
                };
              })()
            : null
        }
      />
    </div>
  );
};
