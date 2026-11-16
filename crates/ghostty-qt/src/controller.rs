#[cxx_qt::bridge]
pub mod qobject {
    unsafe extern "C++" {
        include!("cxx-qt-lib/qstring.h");
        type QString = cxx_qt_lib::QString;
    }

    extern "RustQt" {
        #[qobject]
        #[qml_element]
        #[qproperty(bool, is_launching)]
        #[qproperty(QString, playing_instance_id)]
        #[qproperty(QString, progress_stage)]
        #[qproperty(i32, progress_current)]
        #[qproperty(i32, progress_total)]
        #[qproperty(QString, progress_detail)]
        #[qproperty(QString, last_log_line)]
        #[qproperty(QString, account_name)]
        #[qproperty(QString, account_type)]
        #[qproperty(QString, status_error)]
        type LauncherController = super::LauncherControllerRust;

        #[qinvokable]
        fn refresh_account(self: Pin<&mut LauncherController>);

        #[qinvokable]
        fn launch_instance(self: Pin<&mut LauncherController>, instance_id: &QString);

        #[qinvokable]
        fn stop_game(self: Pin<&mut LauncherController>);

        #[qinvokable]
        fn cycle_account(self: Pin<&mut LauncherController>);
    }

    impl cxx_qt::Threading for LauncherController {}
    impl cxx_qt::Initialize for LauncherController {}
}

use core::pin::Pin;
use cxx_qt::{CxxQtThread, CxxQtType, Threading};
use cxx_qt_lib::QString;
use ghostty_core::accounts::AccountManager;
use ghostty_core::discord::DiscordRpcManager;
use ghostty_core::engine::GameEngine;
use ghostty_core::events::{CoreEvent, EventSink};
use ghostty_core::horizon::HorizonManager;
use ghostty_core::instances::ensure_supported_loader;
use ghostty_core::launcher::LauncherManager;
use std::future::Future;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{mpsc, Arc, Mutex};
use std::thread::JoinHandle;
use std::time::Duration;

enum WorkerCommand {
    Launch {
        op_id: u64,
        instance_id: String,
    },
}

struct CoreWorker {
    tx: Option<mpsc::SyncSender<WorkerCommand>>,
    abort_handle: Arc<Mutex<Option<tokio::task::AbortHandle>>>,
    thread: Option<JoinHandle<()>>,
}

impl CoreWorker {
    fn spawn<F, Fut>(on_launch: F) -> Self
    where
        F: Fn(u64, String) -> Fut + Send + Sync + 'static,
        Fut: Future<Output = ()> + Send + 'static,
    {
        let (tx, rx) = mpsc::sync_channel::<WorkerCommand>(16);
        let on_launch = Arc::new(on_launch);
        let abort_handle: Arc<Mutex<Option<tokio::task::AbortHandle>>> =
            Arc::new(Mutex::new(None));
        let abort_slot = Arc::clone(&abort_handle);

        let thread = std::thread::Builder::new()
            .name("ghostty-qt-core".to_string())
            .spawn(move || {
                let rt = tokio::runtime::Builder::new_multi_thread()
                    .worker_threads(2)
                    .max_blocking_threads(4)
                    .thread_stack_size(2 * 1024 * 1024)
                    .thread_name("ghostty-tokio")
                    .enable_all()
                    .build()
                    .expect("Failed to create bounded Tokio runtime for ghostty-qt");

                while let Ok(cmd) = rx.recv() {
                    match cmd {
                        WorkerCommand::Launch { op_id, instance_id } => {
                            let task = rt.spawn(on_launch(op_id, instance_id));
                            if let Ok(mut guard) = abort_slot.lock() {
                                *guard = Some(task.abort_handle());
                            }
                            // Evita block_on anidado y captura panics o abort() sin tumbar el hilo worker
                            let _ = rt.block_on(task);
                            if let Ok(mut guard) = abort_slot.lock() {
                                *guard = None;
                            }
                        }
                    }
                }

                // Evita bloquear indefinidamente el cierre de la UI si queda I/O pendiente
                rt.shutdown_timeout(Duration::from_millis(250));
            })
            .expect("Failed to spawn ghostty-qt-core worker thread");

        Self {
            tx: Some(tx),
            abort_handle,
            thread: Some(thread),
        }
    }

    fn send_launch(&self, op_id: u64, instance_id: String) -> Result<(), String> {
        let Some(ref tx) = self.tx else {
            return Err("Motor detenido".to_string());
        };
        tx.try_send(WorkerCommand::Launch { op_id, instance_id })
            .map_err(|_| "Cola de lanzamiento ocupada".to_string())
    }

    fn abort_active(&self) {
        if let Ok(mut guard) = self.abort_handle.lock() {
            if let Some(handle) = guard.take() {
                handle.abort();
            }
        }
    }
}

impl Drop for CoreWorker {
    fn drop(&mut self) {
        // Cierra el canal, cancela lanzamiento en vuelo y espera de forma acotada
        self.tx.take();
        self.abort_active();
        if let Some(handle) = self.thread.take() {
            let _ = handle.join();
        }
    }
}

fn should_deliver_event(op_id: u64, active_op: &AtomicU64) -> bool {
    op_id == active_op.load(Ordering::Acquire)
}

struct QtEventSink {
    qt_thread: CxxQtThread<qobject::LauncherController>,
    op_id: u64,
    active_op: Arc<AtomicU64>,
}

impl EventSink for QtEventSink {
    fn emit(&self, event: CoreEvent) {
        if !should_deliver_event(self.op_id, &self.active_op) {
            return;
        }
        let op_id = self.op_id;
        let active_op = Arc::clone(&self.active_op);
        let _ = self.qt_thread.queue(move |mut qobject| {
            if !should_deliver_event(op_id, &active_op) {
                return;
            }
            match event {
                CoreEvent::LaunchProgress(p) => {
                    qobject.as_mut().set_progress_stage(QString::from(&p.stage));
                    qobject.as_mut().set_progress_current(p.current as i32);
                    qobject.as_mut().set_progress_total(p.total.max(1) as i32);
                    qobject.as_mut().set_progress_detail(QString::from(&p.detail));
                }
                CoreEvent::GameLog(l) => {
                    qobject
                        .as_mut()
                        .set_last_log_line(QString::from(&format!("[{}] {}", l.level, l.line)));
                }
                CoreEvent::GameExited => {
                    qobject.as_mut().set_is_launching(false);
                    qobject.as_mut().set_playing_instance_id(QString::default());
                    qobject
                        .as_mut()
                        .set_progress_stage(QString::from("Sesión finalizada"));
                    qobject.as_mut().set_progress_current(0);
                    qobject.as_mut().set_progress_total(1);
                }
                CoreEvent::ModpackProgress(m) => {
                    qobject
                        .as_mut()
                        .set_progress_stage(QString::from(&m.filename));
                    qobject.as_mut().set_progress_current(m.current as i32);
                    qobject.as_mut().set_progress_total(m.total.max(1) as i32);
                }
            }
        });
    }
}

#[derive(Default)]
pub struct LauncherControllerRust {
    is_launching: bool,
    playing_instance_id: QString,
    progress_stage: QString,
    progress_current: i32,
    progress_total: i32,
    progress_detail: QString,
    last_log_line: QString,
    account_name: QString,
    account_type: QString,
    status_error: QString,
    active_op: Arc<AtomicU64>,
    worker: Option<CoreWorker>,
}

impl cxx_qt::Initialize for qobject::LauncherController {
    fn initialize(mut self: Pin<&mut Self>) {
        if self.rust().worker.is_some() {
            return;
        }
        let _ = LauncherManager::ensure_structure();
        DiscordRpcManager::init_from_config();
        self.as_mut().set_progress_total(1);
        self.as_mut().refresh_account();

        let qt_thread = self.qt_thread();
        let active_op = Arc::clone(&self.rust().active_op);

        let worker = CoreWorker::spawn(move |op_id, instance_id| {
            let qt_thread = qt_thread.clone();
            let active_op = Arc::clone(&active_op);
            async move {
                let sink = Arc::new(QtEventSink {
                    qt_thread: qt_thread.clone(),
                    op_id,
                    active_op: Arc::clone(&active_op),
                });

                let result: Result<String, String> = async {
                    let instances = LauncherManager::load_instances()?;
                    let target = instances
                        .into_iter()
                        .find(|i| i.id == instance_id)
                        .ok_or_else(|| "La instancia seleccionada no existe".to_string())?;
                    ensure_supported_loader(&target.loader)?;

                    // Comprueba cancelación justo antes de iniciar lanzamiento real
                    if !should_deliver_event(op_id, &active_op) {
                        return Err("Lanzamiento cancelado por el usuario".to_string());
                    }

                    if target.loader.eq_ignore_ascii_case("horizon") {
                        HorizonManager::launch_instance(sink.clone(), target).await
                    } else {
                        GameEngine::launch_game_real(sink.clone(), target).await
                    }
                }
                .await;

                let active_guard = Arc::clone(&active_op);
                let _ = qt_thread.queue(move |mut qobject| {
                    if !should_deliver_event(op_id, &active_guard) {
                        return;
                    }
                    qobject.as_mut().set_is_launching(false);
                    match result {
                        Ok(msg) => {
                            qobject.as_mut().set_status_error(QString::default());
                            qobject.as_mut().set_last_log_line(QString::from(&msg));
                            qobject
                                .as_mut()
                                .set_progress_stage(QString::from("En juego"));
                        }
                        Err(err) => {
                            qobject.as_mut().set_playing_instance_id(QString::default());
                            qobject.as_mut().set_status_error(QString::from(&err));
                            qobject.as_mut().set_last_log_line(QString::from(&err));
                        }
                    }
                });
            }
        });

        self.as_mut().rust_mut().worker = Some(worker);
    }
}

impl qobject::LauncherController {
    pub fn refresh_account(mut self: Pin<&mut Self>) {
        let accounts = AccountManager::load_accounts().unwrap_or_default();
        if let Some(active) = accounts.iter().find(|a| a.is_active).or(accounts.first()) {
            self.as_mut().set_account_name(QString::from(&active.username));
            self.as_mut()
                .set_account_type(QString::from(&active.account_type));
        } else {
            self.as_mut().set_account_name(QString::from("Sin Cuenta"));
            self.as_mut().set_account_type(QString::from("Offline"));
        }
    }

    pub fn cycle_account(mut self: Pin<&mut Self>) {
        if let Ok(accounts) = AccountManager::load_accounts() {
            if accounts.len() > 1 {
                let current_idx = accounts.iter().position(|a| a.is_active).unwrap_or(0);
                let next = &accounts[(current_idx + 1) % accounts.len()];
                let _ = AccountManager::set_active_account(&next.id);
            }
        }
        self.as_mut().refresh_account();
    }

    pub fn launch_instance(mut self: Pin<&mut Self>, instance_id: &QString) {
        let id_str = instance_id.to_string();
        if id_str.trim().is_empty() || *self.is_launching() || !self.playing_instance_id().is_empty()
        {
            return;
        }

        let op_id = self.rust().active_op.fetch_add(1, Ordering::AcqRel) + 1;
        self.as_mut().set_status_error(QString::default());
        self.as_mut().set_is_launching(true);
        self.as_mut()
            .set_playing_instance_id(QString::from(&id_str));
        self.as_mut()
            .set_progress_stage(QString::from("Preparando lanzamiento..."));
        self.as_mut().set_progress_current(0);
        self.as_mut().set_progress_total(5);
        self.as_mut().set_progress_detail(QString::default());

        let send_res = match self.rust().worker.as_ref() {
            Some(w) => w.send_launch(op_id, id_str),
            None => Err("Worker no inicializado".to_string()),
        };

        if let Err(err) = send_res {
            self.as_mut().set_is_launching(false);
            self.as_mut().set_playing_instance_id(QString::default());
            self.as_mut().set_status_error(QString::from(&err));
        }
    }

    pub fn stop_game(mut self: Pin<&mut Self>) {
        // Avanza active_op inmediatamente y aborta la tarea async en curso antes de intentar matar el proceso
        self.rust().active_op.fetch_add(1, Ordering::AcqRel);
        if let Some(worker) = self.rust().worker.as_ref() {
            worker.abort_active();
        }
        let qt_thread = self.qt_thread();
        std::thread::spawn(move || {
            let kill_res = GameEngine::kill_running_game();
            let _ = qt_thread.queue(move |mut qobject| match kill_res {
                Ok(msg) => {
                    qobject.as_mut().set_status_error(QString::default());
                    qobject.as_mut().set_last_log_line(QString::from(&msg));
                }
                Err(err) => {
                    qobject.as_mut().set_last_log_line(QString::from(&err));
                }
            });
        });
        self.as_mut().set_is_launching(false);
        self.as_mut().set_playing_instance_id(QString::default());
        self.as_mut().set_progress_stage(QString::default());
        self.as_mut().set_progress_current(0);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn stale_operation_id_is_rejected() {
        let active = AtomicU64::new(3);
        assert!(!should_deliver_event(2, &active));
        assert!(should_deliver_event(3, &active));
    }

    #[test]
    fn core_worker_shuts_down_cleanly_on_drop() {
        let worker = CoreWorker::spawn(|_, _| async {});
        drop(worker);
    }

    #[test]
    fn core_worker_abort_stops_inflight_task_promptly() {
        let worker = CoreWorker::spawn(|_, _| async {
            tokio::time::sleep(Duration::from_secs(10)).await;
        });
        assert!(worker.send_launch(1, "inst".to_string()).is_ok());
        std::thread::sleep(Duration::from_millis(30));
        worker.abort_active();
        drop(worker);
    }
}
