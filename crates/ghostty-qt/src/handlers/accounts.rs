use crate::bridge::events::{AsyncUiUpdate, QtEventQueue};
use crate::bridge::util::{shared_runtime, spawn_host_open, tr_bi};
use ghostty_core::accounts::AccountManager;
use ghostty_core::models::Account;
use std::sync::Arc;

pub fn add_offline_account(username: &str) -> Option<Result<Vec<Account>, String>> {
    let name = username.trim();
    if name.is_empty() {
        return None;
    }
    Some(AccountManager::add_account(name))
}

pub fn set_active_account(account_id: &str) -> Result<Vec<Account>, String> {
    AccountManager::set_active_account(account_id)
}

pub fn remove_account(account_id: &str) -> Result<Vec<Account>, String> {
    AccountManager::remove_account(account_id)
}

pub fn start_microsoft_oauth(queue: Arc<QtEventQueue>) {
    queue.set_oauth_cancelled(false);
    shared_runtime().spawn(async move {
        match AccountManager::iniciar_oauth_dispositivo().await {
            Ok(dc) => {
                if queue.is_oauth_cancelled() {
                    return;
                }
                let json = serde_json::to_string(&dc).unwrap_or_else(|_| "".to_string());
                spawn_host_open(&dc.verification_uri);
                queue.push_ui(AsyncUiUpdate::DeviceCodeReady(json));
                queue.push_ui(AsyncUiUpdate::AccountBusy(false));

                match AccountManager::esperar_autorizacion_microsoft(&dc.device_code, dc.interval)
                    .await
                {
                    Ok(acc) => {
                        if queue.is_oauth_cancelled() {
                            return;
                        }
                        queue.push_ui(AsyncUiUpdate::DeviceCodeCleared);
                        if let Ok(accs) = AccountManager::load_accounts() {
                            queue.push_ui(AsyncUiUpdate::AccountsUpdated(accs));
                        }
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "success".to_string(),
                            title: tr_bi("Cuenta Microsoft vinculada", "Microsoft account linked")
                                .to_string(),
                            message: acc.username,
                        });
                    }
                    Err(e) => {
                        if queue.is_oauth_cancelled() {
                            return;
                        }
                        queue.push_ui(AsyncUiUpdate::DeviceCodeCleared);
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "error".to_string(),
                            title: tr_bi(
                                "OAuth Microsoft cancelado o expirado",
                                "Microsoft OAuth canceled or expired",
                            )
                            .to_string(),
                            message: e,
                        });
                    }
                }
            }
            Err(e) => {
                queue.push_ui(AsyncUiUpdate::AccountBusy(false));
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "error".to_string(),
                    title: tr_bi(
                        "Error iniciando Microsoft OAuth",
                        "Failed to start Microsoft OAuth",
                    )
                    .to_string(),
                    message: e,
                });
            }
        }
    });
}

pub fn login_microsoft_direct(queue: Arc<QtEventQueue>, ident: String) {
    shared_runtime().spawn(async move {
        match AccountManager::login_microsoft(&ident).await {
            Ok(accs) => {
                queue.push_ui(AsyncUiUpdate::AccountsUpdated(accs));
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "success".to_string(),
                    title: tr_bi("Cuenta Microsoft vinculada", "Microsoft account linked")
                        .to_string(),
                    message: ident,
                });
            }
            Err(e) => {
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "error".to_string(),
                    title: tr_bi("Error vinculando cuenta", "Failed linking account").to_string(),
                    message: e,
                });
            }
        }
        queue.push_ui(AsyncUiUpdate::AccountBusy(false));
    });
}

pub fn login_elyby(queue: Arc<QtEventQueue>, u: String, p: String, totp: Option<String>) {
    shared_runtime().spawn(async move {
        match AccountManager::login_elyby(&u, &p, totp).await {
            Ok(accs) => {
                queue.push_ui(AsyncUiUpdate::AccountsUpdated(accs));
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "success".to_string(),
                    title: tr_bi("Conectado a Ely.by", "Signed in to Ely.by").to_string(),
                    message: u,
                });
            }
            Err(e) => {
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "error".to_string(),
                    title: tr_bi("Error de inicio Ely.by", "Ely.by sign-in failed").to_string(),
                    message: e,
                });
            }
        }
        queue.push_ui(AsyncUiUpdate::AccountBusy(false));
    });
}

pub fn refresh_account_session(queue: Arc<QtEventQueue>, id: String) {
    shared_runtime().spawn(async move {
        match AccountManager::refresh_account_session(&id).await {
            Ok(accs) => {
                queue.push_ui(AsyncUiUpdate::AccountsUpdated(accs));
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "success".to_string(),
                    title: tr_bi("Sesión renovada", "Session refreshed").to_string(),
                    message: tr_bi(
                        "El token de autenticación se ha verificado y renovado.",
                        "Authentication token verified and refreshed.",
                    )
                    .to_string(),
                });
            }
            Err(e) => {
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "warning".to_string(),
                    title: tr_bi("No se pudo renovar sesión", "Could not refresh session")
                        .to_string(),
                    message: e,
                });
            }
        }
        queue.push_ui(AsyncUiUpdate::AccountBusy(false));
    });
}

pub fn load_account_skin_and_capes(queue: Arc<QtEventQueue>, id: String) {
    shared_runtime().spawn(async move {
        let skin_data_url = ghostty_core::capes::skin_url(&id).await.ok().flatten();
        let capes = ghostty_core::capes::list(&id).await.unwrap_or_default();
        let capes_json = serde_json::to_string(&capes).unwrap_or_else(|_| "[]".to_string());
        queue.push_ui(AsyncUiUpdate::AccountSkinAndCapes {
            account_id: id,
            skin_data_url,
            capes_json,
        });
    });
}

pub fn normalize_skin_input(raw: &str) -> Option<String> {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        None
    } else if trimmed.starts_with("http://")
        || trimmed.starts_with("https://")
        || trimmed.starts_with("data:image/")
        || trimmed.starts_with("mc-user:")
    {
        Some(trimmed.to_string())
    } else {
        Some(format!("mc-user:{trimmed}"))
    }
}

pub fn update_account_skin(
    id: &str,
    skin_input: &str,
    skin_model: &str,
) -> Result<Vec<Account>, String> {
    let skin_url = normalize_skin_input(skin_input);
    AccountManager::update_skin(id, skin_url, Some(skin_model.to_string()))
}

pub fn set_account_cape(queue: Arc<QtEventQueue>, id: String, cid: Option<String>) {
    shared_runtime().spawn(async move {
        match ghostty_core::capes::set(&id, cid).await {
            Ok(capes) => {
                let capes_json = serde_json::to_string(&capes).unwrap_or_else(|_| "[]".to_string());
                queue.push_ui(AsyncUiUpdate::AccountSkinAndCapes {
                    account_id: id,
                    skin_data_url: None,
                    capes_json,
                });
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "success".to_string(),
                    title: "Capa actualizada".to_string(),
                    message: "Sincronizado con el perfil de Minecraft.".to_string(),
                });
            }
            Err(e) => {
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "error".to_string(),
                    title: "Error cambiando capa".to_string(),
                    message: e,
                });
            }
        }
    });
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn normalize_skin_input_preserves_urls_and_prefixes_usernames() {
        assert_eq!(normalize_skin_input("   "), None);
        assert_eq!(
            normalize_skin_input("Notch"),
            Some("mc-user:Notch".to_string())
        );
        assert_eq!(
            normalize_skin_input("https://textures.minecraft.net/x"),
            Some("https://textures.minecraft.net/x".to_string())
        );
        assert_eq!(
            normalize_skin_input("data:image/png;base64,AAA"),
            Some("data:image/png;base64,AAA".to_string())
        );
    }
}
