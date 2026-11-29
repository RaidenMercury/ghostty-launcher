use ghostty_core::events::{CoreEvent, EventSink};
use ghostty_core::models::Account;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Mutex;

#[allow(dead_code)]
pub enum AsyncUiUpdate {
    AccountsUpdated(Vec<Account>),
    AccountSkinAndCapes {
        account_id: String,
        skin_data_url: Option<String>,
        capes_json: String,
    },
    DeviceCodeReady(String),
    DeviceCodeCleared,
    AccountBusy(bool),
    InstancesChanged {
        select_id: Option<String>,
    },
    ModsLoaded {
        mods_json: String,
        pinned_json: String,
    },
    ModsLoading(bool),
    WorldsLoaded {
        req_id: u64,
        json: String,
    },
    ExportingWorld(bool),
    ScreenshotsLoaded {
        req_id: u64,
        json: String,
    },
    SchematicsSupport(bool),
    SchematicsLoaded {
        req_id: u64,
        json: String,
    },
    UpdateCheckReady(String),
    ModUpdatesLoaded(String),
    CheckingUpdates(bool),
    ModAuditLoaded(String),
    AuditingMods(bool),
    DiscoverHits {
        hits_json: String,
        total_hits: i32,
    },
    DiscoverNotice(String),
    SearchingDiscover(bool),
    DiscoverVersions(String),
    LoadingVersions(bool),
    MojangVersions(String),
    HorizonStatus(String),
    PreparingHorizon(bool),
    JavaRuntimes(String),
    ScanningJava(bool),
    JavaReleases(String),
    JavaCatalog(String),
    LoadingJavaCatalog(bool),
    JavaBuilds(String),
    LoadingJavaBuilds(bool),
    DownloadingJava(bool),
    InstanceLogs(Vec<String>),
    CrashAnalysis(String),
    AnalyzingCrash(bool),
    Toast {
        kind: String,
        title: String,
        message: String,
    },
    HorizonJavaRequired {
        instance_id: String,
        major: i32,
        message: String,
    },
    HorizonReadyRelaunch(String),
    Burst(String),
}

pub struct QtEventQueue {
    critical_core_events: Mutex<Vec<CoreEvent>>,
    core_events: Mutex<Vec<CoreEvent>>,
    ui_updates: Mutex<Vec<AsyncUiUpdate>>,
    oauth_cancelled: AtomicBool,
}

impl QtEventQueue {
    pub fn new() -> Self {
        Self {
            critical_core_events: Mutex::new(Vec::new()),
            core_events: Mutex::new(Vec::new()),
            ui_updates: Mutex::new(Vec::new()),
            oauth_cancelled: AtomicBool::new(false),
        }
    }

    pub fn push_ui(&self, update: AsyncUiUpdate) {
        let mut guard = self.ui_updates.lock().unwrap_or_else(|e| e.into_inner());
        if guard.len() > 2048 {
            // Only trim non-critical burst/toast noise if the queue ever explodes.
            let mut removed = 0usize;
            guard.retain(|u| {
                if removed < 256 && matches!(u, AsyncUiUpdate::Burst(_)) {
                    removed += 1;
                    false
                } else {
                    true
                }
            });
        }
        guard.push(update);
    }

    pub fn drain_core(&self) -> Vec<CoreEvent> {
        let mut regular = {
            let mut guard = self.core_events.lock().unwrap_or_else(|e| e.into_inner());
            std::mem::take(&mut *guard)
        };
        let critical = {
            let mut guard = self
                .critical_core_events
                .lock()
                .unwrap_or_else(|e| e.into_inner());
            std::mem::take(&mut *guard)
        };
        regular.extend(critical);
        regular
    }

    pub fn drain_ui(&self) -> Vec<AsyncUiUpdate> {
        let mut guard = self.ui_updates.lock().unwrap_or_else(|e| e.into_inner());
        std::mem::take(&mut *guard)
    }

    pub fn set_oauth_cancelled(&self, cancelled: bool) {
        self.oauth_cancelled.store(cancelled, Ordering::Release);
    }

    pub fn is_oauth_cancelled(&self) -> bool {
        self.oauth_cancelled.load(Ordering::Acquire)
    }
}

impl Default for QtEventQueue {
    fn default() -> Self {
        Self::new()
    }
}

impl EventSink for QtEventQueue {
    fn emit(&self, event: CoreEvent) {
        if matches!(event, CoreEvent::GameStarted { .. } | CoreEvent::GameExited) {
            let mut guard = self
                .critical_core_events
                .lock()
                .unwrap_or_else(|e| e.into_inner());
            guard.push(event);
            return;
        }
        let mut guard = self.core_events.lock().unwrap_or_else(|e| e.into_inner());
        if guard.len() > 1024 {
            guard.drain(0..256);
        }
        guard.push(event);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn queue_pushes_and_drains_ui_and_core_events() {
        let q = QtEventQueue::new();
        q.push_ui(AsyncUiUpdate::Burst("launch".to_string()));
        q.emit(CoreEvent::GameExited);
        assert_eq!(q.drain_ui().len(), 1);
        assert!(q.drain_ui().is_empty());
        assert_eq!(q.drain_core().len(), 1);
        assert!(q.drain_core().is_empty());
    }

    #[test]
    fn oauth_cancellation_flag_toggles_atomically() {
        let q = QtEventQueue::new();
        assert!(!q.is_oauth_cancelled());
        q.set_oauth_cancelled(true);
        assert!(q.is_oauth_cancelled());
        q.set_oauth_cancelled(false);
        assert!(!q.is_oauth_cancelled());
    }
}
