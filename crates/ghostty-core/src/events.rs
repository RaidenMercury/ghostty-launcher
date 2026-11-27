use crate::engine::{GameLogEvent, LaunchProgressEvent};
use crate::modpack::ModpackProgress;
use serde::{Deserialize, Serialize};
use std::sync::Arc;

/// Eventos de dominio emitidos por `ghostty-core` hacia cualquier adaptador de UI (Tauri, Qt6 QML, CLI).
/// Los implementadores de [`EventSink::emit`] deben ser rápidos/no bloqueantes (p. ej. canal o cola)
/// porque se invocan desde hilos lectores de `stdout`/`stderr` del proceso hijo.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "type", content = "payload")]
pub enum CoreEvent {
    LaunchProgress(LaunchProgressEvent),
    GameLog(GameLogEvent),
    GameStarted { instance_id: String },
    GameExited,
    ModpackProgress(ModpackProgress),
}

impl CoreEvent {
    pub fn name(&self) -> &'static str {
        match self {
            Self::LaunchProgress(_) => "launch-progress",
            Self::GameLog(_) => "game-log",
            Self::GameStarted { .. } => "game-started",
            Self::GameExited => "game-exited",
            Self::ModpackProgress(_) => "modpack-progress",
        }
    }
}

pub trait EventSink: Send + Sync + 'static {
    fn emit(&self, event: CoreEvent);
}

pub type SharedEventSink = Arc<dyn EventSink>;

/// Sumidero nulo para tests unitarios y ejecución headless.
#[derive(Debug, Default, Clone, Copy)]
pub struct NullEventSink;

impl EventSink for NullEventSink {
    fn emit(&self, _event: CoreEvent) {}
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn event_names_match_ipc_contract() {
        let lp = CoreEvent::LaunchProgress(LaunchProgressEvent {
            stage: "test".into(),
            current: 1,
            total: 2,
            detail: "ok".into(),
        });
        assert_eq!(lp.name(), "launch-progress");
        assert_eq!(
            CoreEvent::GameLog(GameLogEvent {
                line: "hi".into(),
                level: "INFO".into(),
            })
            .name(),
            "game-log"
        );
        assert_eq!(CoreEvent::GameExited.name(), "game-exited");
        assert_eq!(
            CoreEvent::ModpackProgress(ModpackProgress {
                current: 1,
                total: 1,
                filename: "pack.mrpack".into(),
            })
            .name(),
            "modpack-progress"
        );
        NullEventSink.emit(CoreEvent::GameExited);
    }
}
