#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

fn main() {
    ghostty_launcher_lib::configure_linux_render_env();
    ghostty_launcher_lib::run();
}
