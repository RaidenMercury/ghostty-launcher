//! Discord Rich Presence por IPC local.
//!
//! Discord borra la actividad cuando se cierra el socket o cuando ocurre un
//! error/reinicio del cliente de Discord. El worker mantiene la conexión viva,
//! envía keepalives periódicos (especialmente mientras se juega) y reconecta
//! automáticamente con backoff exponencial si el socket cae o Discord aún no está abierto.

use std::env;
use std::io::{self, Read, Write};
use std::process;
use std::sync::mpsc::{self, Receiver, RecvTimeoutError, Sender};
use std::sync::{LazyLock, Mutex};
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use serde_json::json;

const DEFAULT_CLIENT_ID: &str = "1566205071929385052";
const DEFAULT_DETAILS: &str = "Jugando en GhosttyLauncher";
const DEFAULT_STATE: &str = "En el menú principal";
const PLAYING_HEARTBEAT_SECS: u64 = 15;
const IDLE_HEARTBEAT_SECS: u64 = 45;
const MIN_BACKOFF_SECS: u64 = 2;
const MAX_BACKOFF_SECS: u64 = 30;

fn now_epoch_secs() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0)
}

#[derive(Clone, Debug, PartialEq, Eq)]
struct PlayingSession {
    details: String,
    state: String,
    started_at: u64,
}

#[derive(Clone, Debug)]
struct RpcState {
    enabled: bool,
    idle_details: String,
    idle_state: String,
    launcher_started_at: u64,
    playing: Option<PlayingSession>,
}

impl Default for RpcState {
    fn default() -> Self {
        Self {
            enabled: true,
            idle_details: DEFAULT_DETAILS.to_string(),
            idle_state: DEFAULT_STATE.to_string(),
            launcher_started_at: now_epoch_secs(),
            playing: None,
        }
    }
}

static RPC_STATE: LazyLock<Mutex<RpcState>> = LazyLock::new(|| Mutex::new(RpcState::default()));
static ACTIVITY_TX: LazyLock<Mutex<Option<Sender<Presence>>>> = LazyLock::new(|| Mutex::new(None));

#[derive(Clone, Debug, PartialEq, Eq)]
struct Presence {
    enabled: bool,
    details: String,
    state: String,
    start_timestamp: u64,
    is_playing: bool,
}

#[cfg(unix)]
type Stream = std::os::unix::net::UnixStream;
#[cfg(windows)]
type Stream = std::fs::File;

pub struct DiscordRpcManager;

impl DiscordRpcManager {
    fn snapshot_presence(state: &RpcState) -> Presence {
        if !state.enabled {
            return Presence {
                enabled: false,
                details: String::new(),
                state: String::new(),
                start_timestamp: 0,
                is_playing: state.playing.is_some(),
            };
        }
        if let Some(session) = &state.playing {
            Presence {
                enabled: true,
                details: session.details.clone(),
                state: session.state.clone(),
                start_timestamp: session.started_at,
                is_playing: true,
            }
        } else {
            Presence {
                enabled: true,
                details: state.idle_details.clone(),
                state: state.idle_state.clone(),
                start_timestamp: state.launcher_started_at,
                is_playing: false,
            }
        }
    }

    fn dispatch(presence: Presence) {
        Self::ensure_worker();
        if let Ok(guard) = ACTIVITY_TX.lock() {
            if let Some(tx) = guard.as_ref() {
                let _ = tx.send(presence);
            }
        }
    }

    pub fn init_from_config() {
        match crate::launcher::LauncherManager::load_config() {
            Ok(cfg) => Self::update_presence(
                cfg.enable_discord_rpc,
                &cfg.discord_Rpc_details,
                &cfg.discord_Rpc_state,
            ),
            Err(_) => Self::update_presence(true, DEFAULT_DETAILS, DEFAULT_STATE),
        }
    }

    pub fn update_presence(enabled: bool, details: &str, state: &str) {
        let presence = if let Ok(mut guard) = RPC_STATE.lock() {
            guard.enabled = enabled;
            let trimmed_details = details.trim();
            let trimmed_state = state.trim();
            if !trimmed_details.is_empty() {
                guard.idle_details = trimmed_details.to_string();
            } else {
                guard.idle_details = DEFAULT_DETAILS.to_string();
            }
            if !trimmed_state.is_empty() {
                guard.idle_state = trimmed_state.to_string();
            } else {
                guard.idle_state = DEFAULT_STATE.to_string();
            }
            Self::snapshot_presence(&guard)
        } else {
            Presence {
                enabled,
                details: details.trim().to_string(),
                state: state.trim().to_string(),
                start_timestamp: now_epoch_secs(),
                is_playing: false,
            }
        };

        Self::dispatch(presence);
    }

    pub fn set_playing_instance(instance_name: &str, mc_version: &str, loader: &str) {
        let details = format!("Jugando Minecraft {} ({})", mc_version, loader.to_uppercase());
        let state = format!("Estancia: {}", instance_name);

        let presence = if let Ok(mut guard) = RPC_STATE.lock() {
            let preserve_start = guard
                .playing
                .as_ref()
                .filter(|p| p.details == details && p.state == state)
                .map(|p| p.started_at)
                .unwrap_or_else(now_epoch_secs);

            guard.playing = Some(PlayingSession {
                details,
                state,
                started_at: preserve_start,
            });

            if !guard.enabled {
                return;
            }
            Self::snapshot_presence(&guard)
        } else {
            return;
        };

        Self::dispatch(presence);
    }

    /// Actualiza la presencia con la instancia seleccionada en la UI, sin pisar
    /// el estado de "jugando" mientras haya una partida activa.
    pub fn set_selected_instance(instance_name: &str, mc_version: &str, loader: &str) {
        let details = format!("{} ({})", instance_name, mc_version);
        let state = format!("Explorando · {}", loader.to_uppercase());

        let presence = if let Ok(mut guard) = RPC_STATE.lock() {
            if guard.playing.is_some() || !guard.enabled {
                return;
            }
            guard.idle_details = details;
            guard.idle_state = state;
            Self::snapshot_presence(&guard)
        } else {
            return;
        };

        Self::dispatch(presence);
    }

    pub fn restore_idle() {
        if let Ok(mut guard) = RPC_STATE.lock() {
            guard.playing = None;
        }
        Self::init_from_config();
    }

    fn client_id() -> String {
        env::var("GHOSTTY_DISCORD_CLIENT_ID")
            .ok()
            .filter(|v| !v.trim().is_empty())
            .unwrap_or_else(|| DEFAULT_CLIENT_ID.to_string())
    }

    fn ensure_worker() {
        let mut guard = match ACTIVITY_TX.lock() {
            Ok(g) => g,
            Err(_) => return,
        };
        if guard.is_some() {
            return;
        }

        let (tx, rx) = mpsc::channel::<Presence>();
        *guard = Some(tx);
        std::thread::spawn(move || Self::run_worker(rx));
    }

    fn next_wait_duration(presence: Option<&Presence>, connected: bool, backoff_secs: u64) -> Option<Duration> {
        match presence {
            None => None,
            Some(p) if !p.enabled => None,
            Some(_) if !connected => Some(Duration::from_secs(backoff_secs)),
            Some(p) if p.is_playing => Some(Duration::from_secs(PLAYING_HEARTBEAT_SECS)),
            Some(_) => Some(Duration::from_secs(IDLE_HEARTBEAT_SECS)),
        }
    }

    fn run_worker(rx: Receiver<Presence>) {
        let mut connection: Option<(Stream, bool)> = None;
        let mut current: Option<Presence> = None;
        let mut backoff_secs = MIN_BACKOFF_SECS;

        loop {
            let next_msg = match Self::next_wait_duration(current.as_ref(), connection.is_some(), backoff_secs) {
                None => match rx.recv() {
                    Ok(p) => Some(p),
                    Err(_) => break,
                },
                Some(wait) => match rx.recv_timeout(wait) {
                    Ok(p) => Some(p),
                    Err(RecvTimeoutError::Timeout) => None,
                    Err(RecvTimeoutError::Disconnected) => break,
                },
            };

            if let Some(mut updated) = next_msg {
                // Coalesce: si llegaron varios cambios seguidos, conserva solo el último.
                while let Ok(newer) = rx.try_recv() {
                    updated = newer;
                }
                if updated.enabled && !current.as_ref().is_some_and(|c| c.enabled) {
                    backoff_secs = MIN_BACKOFF_SECS;
                }
                current = Some(updated);
            }

            let Some(presence) = current.as_ref() else {
                continue;
            };

            if !presence.enabled {
                if let Some((stream, handshaked)) = connection.as_mut() {
                    let _ = Self::send_activity(stream, presence, !*handshaked);
                }
                connection = None;
                backoff_secs = MIN_BACKOFF_SECS;
                continue;
            }

            if connection.is_none() {
                connection = Self::connect().map(|stream| (stream, false));
            }

            let Some((stream, handshaked)) = connection.as_mut() else {
                backoff_secs = (backoff_secs.saturating_mul(2)).min(MAX_BACKOFF_SECS);
                continue;
            };

            match Self::send_activity(stream, presence, !*handshaked) {
                Ok(()) => {
                    *handshaked = true;
                    backoff_secs = MIN_BACKOFF_SECS;
                }
                Err(err) => {
                    eprintln!("[discord] fallo al enviar actividad (se reconectará): {err}");
                    connection = None;
                    backoff_secs = MIN_BACKOFF_SECS;
                }
            }
        }
    }

    fn connect() -> Option<Stream> {
        #[cfg(unix)]
        {
            use std::os::unix::net::UnixStream;

            let mut dirs = Vec::new();
            if let Ok(xdg) = env::var("XDG_RUNTIME_DIR") {
                let base = std::path::PathBuf::from(&xdg);
                dirs.push(base.clone());
                dirs.push(base.join("app/com.discordapp.Discord"));
                dirs.push(base.join("snap.discord"));
                dirs.push(base.join("app/com.discordapp.DiscordCanary"));
            }
            dirs.push(std::path::PathBuf::from("/tmp"));

            for dir in dirs {
                for i in 0..10 {
                    let path = dir.join(format!("discord-ipc-{i}"));
                    if !path.exists() {
                        continue;
                    }
                    if let Ok(stream) = UnixStream::connect(&path) {
                        let _ = stream.set_read_timeout(Some(Duration::from_secs(5)));
                        let _ = stream.set_write_timeout(Some(Duration::from_secs(2)));
                        return Some(stream);
                    }
                }
            }
            None
        }
        #[cfg(windows)]
        {
            use std::fs::OpenOptions;
            for i in 0..10 {
                let name = format!(r"\\?\pipe\discord-ipc-{i}");
                if let Ok(file) = OpenOptions::new().read(true).write(true).open(&name) {
                    return Some(file);
                }
            }
            None
        }
    }

    fn read_ipc_ack(stream: &mut Stream, stage: &str) -> Result<(), String> {
        match Self::read_frame(stream) {
            Ok((opcode, body)) => {
                if opcode == 2 || body.contains("\"evt\":\"ERROR\"") || body.contains("\"error\"") {
                    return Err(format!("[discord] {stage} rechazado (op={opcode}): {body}"));
                }
                Ok(())
            }
            Err(err)
                if err.kind() == io::ErrorKind::TimedOut || err.kind() == io::ErrorKind::WouldBlock =>
            {
                Ok(())
            }
            Err(err) => Err(format!("Error leyendo respuesta IPC ({stage}): {err}")),
        }
    }

    fn send_activity(
        stream: &mut Stream,
        presence: &Presence,
        handshake: bool,
    ) -> Result<(), String> {
        if handshake {
            let packet = json!({ "v": 1, "client_id": Self::client_id() }).to_string();
            Self::write_frame(stream, 0, &packet)?;
            Self::read_ipc_ack(stream, "handshake")?;
        }

        let nonce = format!(
            "ghostty-{}",
            SystemTime::now()
                .duration_since(UNIX_EPOCH)
                .map(|d| d.as_millis())
                .unwrap_or(0)
        );
        let activity = Self::build_activity_packet(presence, &nonce);
        Self::write_frame(stream, 1, &activity)?;
        Self::read_ipc_ack(stream, "SET_ACTIVITY")
    }

    fn write_frame<W: Write>(stream: &mut W, opcode: u32, payload: &str) -> Result<(), String> {
        let bytes = payload.as_bytes();
        stream
            .write_all(&opcode.to_le_bytes())
            .map_err(|e| e.to_string())?;
        stream
            .write_all(&(bytes.len() as u32).to_le_bytes())
            .map_err(|e| e.to_string())?;
        stream.write_all(bytes).map_err(|e| e.to_string())?;
        stream.flush().map_err(|e| e.to_string())
    }

    fn read_frame<R: Read>(stream: &mut R) -> io::Result<(u32, String)> {
        let mut header = [0u8; 8];
        stream.read_exact(&mut header)?;
        let opcode = u32::from_le_bytes([header[0], header[1], header[2], header[3]]);
        let len = u32::from_le_bytes([header[4], header[5], header[6], header[7]]) as usize;
        if len > 65536 {
            return Err(io::Error::new(
                io::ErrorKind::InvalidData,
                "Frame Discord IPC demasiado grande",
            ));
        }
        let mut buf = vec![0u8; len];
        stream.read_exact(&mut buf)?;
        Ok((opcode, String::from_utf8_lossy(&buf).to_string()))
    }

    fn build_activity_packet(presence: &Presence, nonce: &str) -> String {
        if !presence.enabled {
            return json!({
                "cmd": "SET_ACTIVITY",
                "args": { "pid": process::id(), "activity": null },
                "nonce": nonce
            })
            .to_string();
        }

        let details = if presence.details.is_empty() {
            DEFAULT_DETAILS
        } else {
            &presence.details
        };
        let state = if presence.state.is_empty() {
            DEFAULT_STATE
        } else {
            &presence.state
        };

        json!({
            "cmd": "SET_ACTIVITY",
            "args": {
                "pid": process::id(),
                "activity": {
                    "details": details,
                    "state": state,
                    "timestamps": { "start": presence.start_timestamp }
                }
            },
            "nonce": nonce
        })
        .to_string()
    }
}

#[cfg(test)]
mod tests {
    use super::{DiscordRpcManager, Presence, RpcState, PLAYING_HEARTBEAT_SECS};
    use std::time::Duration;

    #[test]
    fn frame_roundtrip() {
        let mut buf: Vec<u8> = Vec::new();
        DiscordRpcManager::write_frame(&mut buf, 1, "{\"a\":1}").unwrap();

        let mut cursor = std::io::Cursor::new(buf);
        let (opcode, payload) = DiscordRpcManager::read_frame(&mut cursor).unwrap();
        assert_eq!(opcode, 1);
        assert_eq!(payload, "{\"a\":1}");
    }

    #[test]
    fn disabled_presence_sends_null_activity() {
        let packet = DiscordRpcManager::build_activity_packet(
            &Presence {
                enabled: false,
                details: String::new(),
                state: String::new(),
                start_timestamp: 0,
                is_playing: false,
            },
            "n1",
        );
        let value: serde_json::Value = serde_json::from_str(&packet).unwrap();
        assert!(value["args"]["activity"].is_null());
    }

    #[test]
    fn enabled_presence_carries_text_and_timestamp() {
        let packet = DiscordRpcManager::build_activity_packet(
            &Presence {
                enabled: true,
                details: "Jugando".into(),
                state: "Estancia: X".into(),
                start_timestamp: 123456789,
                is_playing: true,
            },
            "n2",
        );
        let value: serde_json::Value = serde_json::from_str(&packet).unwrap();
        assert_eq!(value["args"]["activity"]["details"], "Jugando");
        assert_eq!(value["args"]["activity"]["timestamps"]["start"], 123456789);
    }

    #[test]
    fn snapshot_keeps_playing_session_when_idle_details_change() {
        let mut rpc = RpcState {
            enabled: true,
            idle_details: "En menú".into(),
            idle_state: "Idle".into(),
            launcher_started_at: 100,
            playing: Some(super::PlayingSession {
                details: "Jugando Minecraft 1.21.1 (FABRIC)".into(),
                state: "Estancia: Survival".into(),
                started_at: 500,
            }),
        };

        let playing_presence = DiscordRpcManager::snapshot_presence(&rpc);
        assert!(playing_presence.is_playing);
        assert_eq!(playing_presence.start_timestamp, 500);
        assert_eq!(playing_presence.state, "Estancia: Survival");

        rpc.enabled = false;
        let disabled_presence = DiscordRpcManager::snapshot_presence(&rpc);
        assert!(!disabled_presence.enabled);

        rpc.enabled = true;
        let restored = DiscordRpcManager::snapshot_presence(&rpc);
        assert_eq!(restored.details, "Jugando Minecraft 1.21.1 (FABRIC)");
        assert_eq!(restored.start_timestamp, 500);

        let wait = DiscordRpcManager::next_wait_duration(Some(&restored), true, 2);
        assert_eq!(wait, Some(Duration::from_secs(PLAYING_HEARTBEAT_SECS)));
    }
}
