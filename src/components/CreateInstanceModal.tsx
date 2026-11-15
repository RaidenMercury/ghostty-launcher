import React, { useState, useEffect } from 'react';
import { AnimatePresence } from 'framer-motion';
import { X, Cpu, Plus, Sparkles, RefreshCw, AlertTriangle, CheckCircle2, Download, Loader2 } from 'lucide-react';
import { CreateInstancePayload, HorizonStatus, MojangManifest } from '../types';
import { AccordionSection } from './AccordionSection';
import { InstanceIcon } from './InstanceIcon';
import { GlassSelect } from './GlassSelect';
import { OverlayLayer } from './OverlayLayer';
import { useI18n } from '../utils/i18n';
import { api } from '../services/api';

interface CreateInstanceModalProps {
  isOpen: boolean;
  onClose: () => void;
  onCreate: (payload: CreateInstancePayload) => Promise<void>;
  manifest: MojangManifest | null;
}

export function CreateInstanceModal({
  isOpen,
  onClose,
  onCreate,
  manifest,
}: CreateInstanceModalProps) {
  const { t, language } = useI18n();
  const [name, setName] = useState('');
  const [mcVersion, setMcVersion] = useState('1.21.4');
  const [versionTypeFilter, setVersionTypeFilter] = useState<'all' | 'release' | 'snapshot'>('release');
  const [loader, setLoader] = useState<'vanilla' | 'fabric' | 'quilt' | 'forge' | 'neoforge' | 'horizon'>('fabric');
  const [ramGb, setRamGb] = useState(4);
  const [icon] = useState('minecraft');
  const [jvmArgs, setJvmArgs] = useState('-XX:+UseG1GC -XX:+ParallelRefProcEnabled');
  const [preLaunchCmd, setPreLaunchCmd] = useState('');
  const [isSubmitting, setIsSubmitting] = useState(false);

  // Estado sincronizado de Horizon Rust (horizon-rust/horizon)
  const [horizonStatus, setHorizonStatus] = useState<HorizonStatus | null>(null);
  const [horizonLoading, setHorizonLoading] = useState(false);
  const [horizonPreparing, setHorizonPreparing] = useState(false);
  const [horizonJavaPrompt, setHorizonJavaPrompt] = useState<string | null>(null);
  const [horizonError, setHorizonError] = useState<string | null>(null);

  useEffect(() => {
    if (manifest?.latest?.release && loader !== 'horizon') {
      setMcVersion(manifest.latest.release);
    }
  }, [manifest]);

  const loadHorizon = async () => {
    setHorizonLoading(true);
    setHorizonError(null);
    try {
      const status = await api.fetchHorizonStatus();
      setHorizonStatus(status);
      if (status.target_mc_version) {
        setMcVersion(status.target_mc_version);
      }
    } catch (e: any) {
      setHorizonError(e?.message || String(e));
    } finally {
      setHorizonLoading(false);
    }
  };

  useEffect(() => {
    if (isOpen && loader === 'horizon') {
      loadHorizon();
    }
  }, [isOpen, loader]);

  const handlePrepareHorizon = async (allowJavaInstall: boolean) => {
    setHorizonPreparing(true);
    setHorizonError(null);
    setHorizonJavaPrompt(null);
    try {
      const status = await api.prepareHorizonRuntime(allowJavaInstall, true);
      setHorizonStatus(status);
      if (status.target_mc_version) {
        setMcVersion(status.target_mc_version);
      }
    } catch (e: any) {
      const msg = String(e?.message || e);
      if (msg.startsWith('JAVA_REQUIRED:')) {
        setHorizonJavaPrompt(msg.split(':').slice(2).join(':'));
      } else {
        setHorizonError(msg);
      }
    } finally {
      setHorizonPreparing(false);
    }
  };

  const loaderOptions = [
    { id: 'fabric', label: 'Fabric', desc: t.create_loader_fabric_desc },
    { id: 'neoforge', label: 'NeoForge', desc: t.create_loader_neoforge_desc },
    { id: 'forge', label: 'Forge', desc: t.create_loader_forge_desc },
    { id: 'quilt', label: 'Quilt', desc: t.create_loader_quilt_desc },
    { id: 'vanilla', label: 'Vanilla', desc: t.create_loader_vanilla_desc },
    { id: 'horizon', label: 'Horizon (Rust)', desc: 'Cliente nativo experimental en Rust' },
  ];

  const allVersions = manifest?.versions || [];
  const filteredVersions = allVersions.filter((v) => {
    if (versionTypeFilter === 'all') return true;
    return v.type === versionTypeFilter;
  });

  const isHorizon = loader === 'horizon';
  const horizonBlocked =
    isHorizon && horizonStatus?.ready_state === 'error' && !horizonStatus.installed;

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim() || horizonBlocked) return;

    try {
      setIsSubmitting(true);
      await onCreate({
        name: name.trim(),
        mc_version: isHorizon ? horizonStatus?.target_mc_version || '26.3' : mcVersion,
        loader,
        loader_version: isHorizon ? horizonStatus?.release_tag || 'nightly' : null,
        memory_min_mb: isHorizon ? 1024 : 2048,
        memory_max_mb: isHorizon ? 2048 : ramGb * 1024,
        jvm_args: isHorizon ? undefined : jvmArgs.trim() || undefined,
        pre_launch_command: preLaunchCmd.trim() || undefined,
        icon,
      });
      setName('');
      onClose();
    } finally {
      setIsSubmitting(false);
    }
  };

  return (
    <AnimatePresence>
      {isOpen && (
        <OverlayLayer
          onClose={onClose}
          tier="modal"
          maxWidthClass="max-w-lg"
          ariaLabel={t.create_modal_title}
          className="max-h-[88vh] overflow-y-auto p-6 text-ghost-100"
        >
          <div className="flex items-center justify-between pb-4 border-b border-white/[0.08]">
            <div className="flex items-center gap-3">
              <div className="w-10 h-10 rounded-control bg-black/30 border border-white/10 p-1.5 flex items-center justify-center shrink-0">
                <InstanceIcon icon="minecraft" />
              </div>
              <div>
                <h3 className="heading-display text-xl font-extrabold text-ghost-50">
                  {t.create_modal_title}
                </h3>
                <p className="text-xs text-ghost-400">{t.create_modal_subtitle}</p>
              </div>
            </div>
            <button onClick={onClose} className="p-1.5 btn-ghost text-ghost-300 hover:text-ghost-50">
              <X className="w-4 h-4" />
            </button>
          </div>

          <form onSubmit={handleSubmit} className="mt-5 space-y-5">
            <div>
              <label className="block text-xs font-medium text-ghost-300 mb-1.5">
                {t.create_name_label}
              </label>
              <input
                type="text"
                required
                autoFocus
                placeholder={isHorizon ? 'ej. Horizon Rust 26.3' : t.create_name_placeholder}
                value={name}
                onChange={(e) => setName(e.target.value)}
                className="w-full px-3.5 py-2 input-ghost text-xs placeholder:text-ghost-400"
              />
            </div>

            <div>
              <label className="block text-xs font-medium text-ghost-300 mb-1.5">
                {t.create_loader_label}
              </label>
              <div className="grid grid-cols-2 sm:grid-cols-3 gap-2">
                {loaderOptions.map((opt) => {
                  const active = loader === opt.id;
                  return (
                    <button
                      key={opt.id}
                      type="button"
                      onClick={() => setLoader(opt.id as any)}
                      className={`p-2.5 rounded-control text-left border transition-colors ${
                        active
                          ? 'bg-[var(--accent-soft)] border-[var(--accent-border)] text-ghost-50 font-semibold'
                          : 'workbench-control text-ghost-300 hover:text-ghost-50 hover:border-white/20'
                      }`}
                    >
                      <div className="text-xs font-semibold flex items-center gap-1.5">
                        {opt.id === 'horizon' && <Sparkles className="w-3 h-3 text-[var(--accent)]" />}
                        <span>{opt.label}</span>
                      </div>
                      <div className="text-[10px] opacity-75 truncate mt-0.5">{opt.desc}</div>
                    </button>
                  );
                })}
              </div>
            </div>

            {isHorizon ? (
              <div className="workbench-surface p-4 space-y-3 border-[var(--accent-border)]">
                <div className="flex items-start justify-between gap-2">
                  <div>
                    <div className="flex items-center gap-2">
                      <span className="text-xs font-semibold text-ghost-50">
                        Minecraft Horizon · Canal Experimental (Nightly Rust)
                      </span>
                    </div>
                    <p className="text-[11px] text-ghost-300 mt-0.5">
                      Sincronizado automáticamente con las publicaciones oficiales de <code className="font-mono text-[10px] text-ghost-200">horizon-rust/horizon</code>.
                    </p>
                  </div>
                  <button
                    type="button"
                    onClick={loadHorizon}
                    disabled={horizonLoading || horizonPreparing}
                    className="p-1.5 btn-ghost text-ghost-300 hover:text-ghost-50"
                    title="Actualizar estado de Horizon"
                  >
                    <RefreshCw className={`w-3.5 h-3.5 ${horizonLoading ? 'animate-spin' : ''}`} />
                  </button>
                </div>

                {horizonLoading ? (
                  <div className="flex items-center gap-2 text-xs text-ghost-300">
                    <Loader2 className="w-3.5 h-3.5 animate-spin text-[var(--accent)]" />
                    <span>Consultando release oficial y SHA256SUMS...</span>
                  </div>
                ) : horizonStatus ? (
                  <div className="space-y-2 text-xs">
                    <div className="grid grid-cols-2 gap-2 text-[11px] tabular-nums">
                      <div className="p-2 rounded bg-black/25 border border-white/[0.06]">
                        <div className="text-ghost-400">Versión Minecraft objetivo</div>
                        <div className="font-semibold text-ghost-100 mt-0.5">
                          MC {horizonStatus.target_mc_version} ({horizonStatus.release_tag})
                        </div>
                      </div>
                      <div className="p-2 rounded bg-black/25 border border-white/[0.06]">
                        <div className="text-ghost-400">Preparación & Java</div>
                        <div className="font-semibold text-ghost-100 mt-0.5">
                          Java {horizonStatus.required_java_major}{' '}
                          {horizonStatus.java_installed_path ? '· Detectado' : '· Requerido'}
                        </div>
                      </div>
                    </div>

                    {horizonStatus.ready_state === 'ready' ? (
                      <div className="flex items-center justify-between gap-2 text-[11px] text-emerald-300">
                        <span className="flex items-center gap-1.5">
                          <CheckCircle2 className="w-3.5 h-3.5 shrink-0" />
                          Binarios Horizon preparados y verificados por SHA-256
                        </span>
                        {horizonStatus.update_available && (
                          <button
                            type="button"
                            onClick={() => handlePrepareHorizon(false)}
                            disabled={horizonPreparing}
                            className="px-2.5 py-1 btn-ghost text-[11px] font-medium"
                          >
                            {horizonPreparing ? 'Actualizando...' : 'Actualizar Nightly'}
                          </button>
                        )}
                      </div>
                    ) : (
                      <div className="flex flex-wrap items-center justify-between gap-2 pt-1">
                        <span className="text-[11px] text-amber-300 flex items-center gap-1.5">
                          <AlertTriangle className="w-3.5 h-3.5 shrink-0" />
                          {horizonStatus.ready_state === 'error'
                            ? horizonStatus.warning || 'Sin conexión ni instalación local de Horizon.'
                            : 'Se descargará y preparará al lanzar (o puedes prepararlo ahora).'}
                        </span>
                        {horizonStatus.ready_state !== 'error' && (
                          <button
                            type="button"
                            onClick={() => handlePrepareHorizon(false)}
                            disabled={horizonPreparing}
                            className="px-3 py-1.5 glass-button-primary text-[11px] font-semibold inline-flex items-center gap-1.5"
                          >
                            {horizonPreparing ? (
                              <Loader2 className="w-3.5 h-3.5 animate-spin" />
                            ) : (
                              <Download className="w-3.5 h-3.5" />
                            )}
                            <span>{horizonPreparing ? 'Preparando...' : 'Preparar Horizon'}</span>
                          </button>
                        )}
                      </div>
                    )}

                    {horizonJavaPrompt && (
                      <div className="p-2.5 rounded bg-amber-500/10 border border-amber-500/30 text-[11px] text-amber-200 space-y-2">
                        <p>{horizonJavaPrompt}</p>
                        <button
                          type="button"
                          onClick={() => handlePrepareHorizon(true)}
                          disabled={horizonPreparing}
                          className="px-3 py-1 glass-button-primary text-[11px] font-semibold"
                        >
                          Confirmar descarga automática de Java {horizonStatus.required_java_major}
                        </button>
                      </div>
                    )}

                    {horizonError && (
                      <div className="p-2 rounded bg-red-500/10 border border-red-500/30 text-[11px] text-red-300">
                        {horizonError}
                      </div>
                    )}
                  </div>
                ) : null}
              </div>
            ) : (
              <>
                <div>
                  <div className="flex items-center justify-between mb-1.5">
                    <label className="text-xs font-medium text-ghost-300 tabular-nums">
                      {t.create_version_label} ({filteredVersions.length} {t.create_instances_count})
                    </label>
                    <div className="flex items-center gap-1 text-[11px]">
                      {(['release', 'snapshot', 'all'] as const).map((filterType) => (
                        <button
                          key={filterType}
                          type="button"
                          onClick={() => setVersionTypeFilter(filterType)}
                          className={`px-2 py-0.5 rounded transition-colors ${
                            versionTypeFilter === filterType
                              ? 'bg-[var(--accent)] text-[var(--accent-fg)] font-semibold'
                              : 'text-ghost-400 hover:text-ghost-200'
                          }`}
                        >
                          {filterType === 'release'
                            ? 'Releases'
                            : filterType === 'snapshot'
                            ? 'Snapshots'
                            : language === 'es'
                            ? 'Todas'
                            : 'All'}
                        </button>
                      ))}
                    </div>
                  </div>

                  <GlassSelect
                    value={mcVersion}
                    onChange={setMcVersion}
                    className="w-full"
                    popoverWidth="w-full"
                    options={filteredVersions.map((v) => ({
                      value: v.id,
                      label: `${v.id} (${v.type})`,
                      sublabel: v.releaseTime
                        ? `${language === 'es' ? 'Lanzado' : 'Released'}: ${v.releaseTime.split('T')[0]}`
                        : undefined,
                      badge: v.type === 'release' ? 'Release' : v.type,
                    }))}
                  />
                </div>

                <div className="pt-3 border-t border-white/[0.08] space-y-2">
                  <div className="flex items-center justify-between text-xs">
                    <span className="flex items-center gap-1.5 text-ghost-200 font-medium">
                      <Cpu className="w-3.5 h-3.5 text-[var(--accent)]" />
                      {t.create_ram_label}
                    </span>
                    <span className="font-semibold text-[var(--accent)] tabular-nums">
                      {ramGb} GB ({ramGb * 1024} MB)
                    </span>
                  </div>
                  <input
                    type="range"
                    min="2"
                    max="16"
                    step="1"
                    value={ramGb}
                    onChange={(e) => setRamGb(Number(e.target.value))}
                    className="w-full accent-[var(--accent)] cursor-pointer"
                  />
                </div>

                <AccordionSection title={t.create_adv_options} defaultOpen={false}>
                  <div className="space-y-3">
                    <div>
                      <label className="block text-xs text-ghost-400 mb-1">
                        {t.create_jvm_args}
                      </label>
                      <input
                        type="text"
                        value={jvmArgs}
                        onChange={(e) => setJvmArgs(e.target.value)}
                        className="w-full px-3 py-1.5 input-ghost text-xs font-mono"
                      />
                    </div>
                    <div>
                      <label className="block text-xs text-ghost-400 mb-1">
                        {t.create_pre_launch}
                      </label>
                      <input
                        type="text"
                        value={preLaunchCmd}
                        onChange={(e) => setPreLaunchCmd(e.target.value)}
                        placeholder="ej. gamemoderun, mangohud"
                        className="w-full px-3 py-1.5 input-ghost text-xs font-mono"
                      />
                    </div>
                  </div>
                </AccordionSection>
              </>
            )}

            <div className="flex items-center justify-end gap-2 pt-3 border-t border-white/[0.08]">
              <button type="button" onClick={onClose} className="px-4 py-2 btn-ghost text-xs font-medium">
                {t.create_cancel}
              </button>
              <button
                type="submit"
                disabled={isSubmitting || !name.trim() || horizonBlocked || horizonPreparing}
                className="flex items-center gap-1.5 px-5 py-2 glass-button-primary font-semibold text-xs disabled:opacity-50"
              >
                <Plus className="w-3.5 h-3.5" />
                <span>{isSubmitting ? t.create_creating : t.create_submit}</span>
              </button>
            </div>
          </form>
        </OverlayLayer>
      )}
    </AnimatePresence>
  );
}
