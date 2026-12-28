#![windows_subsystem = "windows"]
mod lifecycle;
use std::{
    process::{Child, Command},
    thread,
    time::Duration,
};
fn main() {
    let Some(_lock) = lifecycle::singleton(r"Local\OpenAI.Presence.Public.Watcher") else {
        return;
    };
    let Ok(path) = std::env::current_exe() else {
        return;
    };
    let exe = path.with_file_name("openai-presence.exe");
    let mut child: Option<Child> = None;
    let mut suppressed = None;
    let mut previous = None;
    loop {
        if path.with_file_name("maintenance.lock").exists() {
            return;
        }
        let current = lifecycle::window().map(|(_, p)| p);
        if previous != current {
            lifecycle::log(if current.is_some() {
                "desktop opened"
            } else {
                "desktop closed"
            });
            suppressed = None;
            previous = current;
        }
        if let Some(status) = child.as_mut().and_then(|c| c.try_wait().ok().flatten()) {
            child = None;
            if status.code() == Some(42) {
                suppressed = current;
            }
        }
        if current.is_some()
            && suppressed != current
            && child.is_none()
            && !lifecycle::companion_running()
        {
            lifecycle::log("launching companion");
            child = Command::new(&exe).arg("--engine").spawn().ok();
        }
        thread::sleep(Duration::from_secs(2));
    }
}
