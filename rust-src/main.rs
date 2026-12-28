#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]
use eframe::egui;
use serde::{Deserialize, Serialize};
use tray_icon::{
    menu::{Menu, MenuEvent, MenuId, MenuItem},
    Icon, TrayIconBuilder, TrayIconEvent,
};
mod discord;
mod lifecycle;
mod mode;
use std::sync::{
    atomic::{AtomicBool, Ordering},
    Arc, Mutex,
};
use std::{
    fs,
    io::Read,
    path::PathBuf,
    time::{Duration, SystemTime, UNIX_EPOCH},
};

#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
#[serde(default)]
pub struct Settings {
    pub alias: String,
    pub chat_small: String,
    pub codex_small: String,
    pub chat_id: String,
    pub codex_id: String,
    pub chat_asset: String,
    pub codex_asset: String,
    pub chat_text: String,
    pub codex_text: String,
    pub private: bool,
    pub show_model: bool,
    pub show_effort: bool,
    pub show_typing: bool,
    pub show_processing: bool,
    pub show_idle: bool,
    pub show_time: bool,
    pub startup: bool,
    pub idle_enabled: bool,
    pub idle_minutes: u32,
}
impl Default for Settings {
    fn default() -> Self {
        Self {
            alias: String::new(),
            chat_small: String::new(),
            codex_small: String::new(),
            chat_id: String::new(),
            codex_id: String::new(),
            chat_asset: "chatgpt".into(),
            codex_asset: "codex".into(),
            chat_text: "Chatting with ChatGPT".into(),
            codex_text: "Working on a project".into(),
            private: false,
            show_model: true,
            show_effort: true,
            show_typing: true,
            show_processing: true,
            show_idle: true,
            show_time: true,
            startup: false,
            idle_enabled: false,
            idle_minutes: 5,
        }
    }
}
fn settings_path() -> PathBuf {
    dirs::data_local_dir()
        .unwrap_or_else(|| PathBuf::from("."))
        .join("OpenAI Presence")
        .join("settings.json")
}
fn browser_signal_path() -> PathBuf {
    settings_path().with_file_name("browser-signal.json")
}
fn load() -> Settings {
    fs::read_to_string(settings_path())
        .ok()
        .and_then(|s| serde_json::from_str(&s).ok())
        .unwrap_or_default()
}
fn save(s: &Settings) {
    let p = settings_path();
    if let Some(d) = p.parent() {
        let _ = fs::create_dir_all(d);
    }
    if let Ok(v) = serde_json::to_vec_pretty(s) {
        let t = p.with_extension("json.tmp");
        let _ = fs::write(&t, v);
        let _ = fs::rename(t, p);
    }
}

#[derive(Serialize, Deserialize, Clone, Copy, PartialEq, Eq, Debug)]
pub enum Mode {
    ChatGPT,
    Codex,
}

#[derive(Clone, Debug, Serialize)]
struct Activity<'a> {
    details: &'a str,
    #[serde(skip_serializing_if = "Option::is_none")]
    state: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    timestamps: Option<Timestamps>,
    assets: Option<Assets<'a>>,
    buttons: Vec<Button<'a>>,
}
#[derive(Clone, Debug, Serialize)]
struct Timestamps {
    start: i64,
}
#[derive(Clone, Debug, Serialize)]
struct Assets<'a> {
    #[serde(skip_serializing_if = "Option::is_none")]
    small_image: Option<&'a str>,
    large_image: &'a str,
    large_text: &'a str,
}
#[derive(Clone, Debug, Serialize)]
struct Button<'a> {
    label: &'a str,
    url: &'a str,
}
pub fn activity(
    s: &Settings,
    mode: Mode,
    model: Option<&str>,
    effort: Option<&str>,
    start: i64,
) -> serde_json::Value {
    let codex = mode == Mode::Codex;
    let small = if codex { &s.codex_small } else { &s.chat_small };
    let product = if codex { "Codex" } else { "ChatGPT" };
    let mut parts = Vec::new();
    if s.show_model {
        if let Some(v) = model {
            parts.push(v.to_string());
        }
    }
    if s.show_effort {
        if let Some(v) = effort {
            parts.push(v.to_string());
        }
    }
    if codex && !s.alias.trim().is_empty() {
        parts.push(s.alias.chars().take(36).collect())
    }
    if s.private {
        parts.clear()
    }
    serde_json::to_value(Activity {
        details: if s.private {
            "Using OpenAI"
        } else {
            if codex {
                &s.codex_text
            } else {
                &s.chat_text
            }
        },
        state: (!parts.is_empty()).then(|| parts.join("  ·  ")),
        timestamps: (s.show_time && !s.private).then_some(Timestamps { start }),
        assets: Some(Assets {
            small_image: (!s.private && !small.is_empty()).then_some(small.as_str()),
            large_image: if codex { &s.codex_asset } else { &s.chat_asset },
            large_text: product,
        }),
        buttons: vec![Button {
            label: if codex { "Open Codex" } else { "Open ChatGPT" },
            url: if codex {
                "https://chatgpt.com/codex"
            } else {
                "https://chatgpt.com/"
            },
        }],
    })
    .unwrap()
}
type SharedRuntime = Arc<Mutex<(Settings, bool, Option<Mode>, String, mode::Info)>>;
fn payload(s: &Settings, m: Mode, i: &mode::Info, start: i64) -> serde_json::Value {
    let mut v = activity(s, m, i.model.as_deref(), i.effort.as_deref(), start);
    if !s.private && s.show_processing && i.busy {
        v["details"] = serde_json::json!(if m == Mode::Codex {
            "Working on a task"
        } else {
            "Generating a response"
        });
    } else if !s.private && i.typing && s.show_typing {
        v["details"] = "Writing a prompt".into()
    } else if !s.private && i.idle && !i.typing && !i.busy && s.show_idle {
        v["details"] = "Idle".into()
    }
    v
}
fn engine_settings() -> Settings {
    use std::os::windows::process::CommandExt;
    let mut s = load();
    if let Ok(result) = std::process::Command::new(
        std::path::PathBuf::from(std::env::var_os("SystemRoot").unwrap()).join("System32/reg.exe"),
    )
    .creation_flags(0x08000000)
    .args([
        "query",
        r"HKCU\Software\Microsoft\Windows\CurrentVersion\Run",
        "/v",
        "OpenAI Presence Watcher",
    ])
    .output()
    {
        s.startup = result.status.success();
    }
    s
}
fn startup(enable: bool) -> bool {
    use std::os::windows::process::CommandExt;
    let Ok(path) = std::env::current_exe() else {
        return false;
    };
    let watcher = path.with_file_name("openai-presence-watcher.exe");
    let mut cmd = std::process::Command::new(
        std::path::PathBuf::from(std::env::var_os("SystemRoot").unwrap()).join("System32/reg.exe"),
    );
    cmd.creation_flags(0x08000000).args([
        if enable { "add" } else { "delete" },
        r"HKCU\Software\Microsoft\Windows\CurrentVersion\Run",
        "/v",
        "OpenAI Presence Watcher",
        "/f",
    ]);
    if enable {
        cmd.args(["/t", "REG_SZ", "/d", &format!("\"{}\"", watcher.display())]);
    }
    cmd.status().is_ok_and(|s| s.success())
}

struct App {
    info: mode::Info,
    settings: Settings,
    mode: Mode,
    start: i64,
    sharing: bool,
    discord: String,
}
impl Default for App {
    fn default() -> Self {
        Self {
            info: mode::Info::default(),
            settings: load(),
            mode: Mode::ChatGPT,
            start: now(),
            sharing: true,
            discord: "Standby".into(),
        }
    }
}
fn now() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or(Duration::ZERO)
        .as_secs() as i64
}
impl eframe::App for App {
    fn update(&mut self, ctx: &egui::Context, _frame: &mut eframe::Frame) {
        let before = self.settings.clone();
        let sharing = self.sharing;
        egui::CentralPanel::default().show(ctx, |ui| {
            ui.visuals_mut().override_text_color = Some(egui::Color32::from_rgb(232, 235, 230));
            ui.spacing_mut().item_spacing = egui::vec2(12., 9.);
            ui.heading("OpenAI Presence");
            ui.add_space(4.);

            ui.separator();
            ui.horizontal(|ui| {
                ui.vertical(|ui| {
                    ui.set_width(260.);
                    ui.monospace("DISCORD PREVIEW");
                    ui.heading(if self.mode == Mode::Codex {
                        "Codex"
                    } else {
                        "ChatGPT"
                    });
                    let v = payload(&self.settings, self.mode, &self.info, self.start);
                    ui.label(v["details"].as_str().unwrap_or_default());
                    if let Some(state) = v["state"].as_str() {
                        ui.label(state);
                    }
                    ui.label(format!(
                        "{} elapsed",
                        Duration::from_secs(now().saturating_sub(self.start).max(0) as u64)
                            .as_secs()
                    ));
                    ui.colored_label(
                        if self.discord == "Connected" {
                            egui::Color32::from_rgb(103, 220, 177)
                        } else {
                            egui::Color32::LIGHT_GRAY
                        },
                        format!("Discord  ·  {}", self.discord),
                    );
                    ui.separator();
                    ui.monospace("ENGINE");
                    ui.label("Selector events + fallback");
                    ui.monospace(format!("Engine PID {}", self.info.pid));
                    ui.monospace(format!("Selector read {} ms", self.info.read_ms));
                    ui.label(format!(
                        "Updates  ·  {}",
                        if self.info.busy {
                            "Working"
                        } else {
                            "Monitoring"
                        }
                    ));
                });
                ui.separator();
                ui.vertical(|ui| {
                    ui.monospace("VISIBILITY");
                    ui.checkbox(&mut self.settings.startup, "Start watcher at sign-in");
                    ui.checkbox(&mut self.settings.private, "Privacy mode");
                    ui.checkbox(&mut self.settings.show_model, "Show model");
                    ui.checkbox(&mut self.settings.show_effort, "Show reasoning effort");
                    ui.checkbox(&mut self.settings.show_typing, "Show typing activity");
                    ui.checkbox(
                        &mut self.settings.show_processing,
                        "Show processing activity",
                    );
                    ui.checkbox(&mut self.settings.show_idle, "Show idle status");
                    ui.checkbox(&mut self.settings.show_time, "Show elapsed time");
                    ui.separator();
                    ui.monospace("ACTIVITY");
                    for (label, field) in [
                        ("ChatGPT description", &mut self.settings.chat_text),
                        ("Codex description", &mut self.settings.codex_text),
                        ("Public Codex alias (optional)", &mut self.settings.alias),
                        ("ChatGPT small asset key", &mut self.settings.chat_small),
                        ("Codex small asset key", &mut self.settings.codex_small),
                    ] {
                        ui.label(label);
                        ui.add(
                            egui::TextEdit::singleline(field)
                                .char_limit(64)
                                .desired_width(310.),
                        );
                    }
                    if ui
                        .button(if self.sharing {
                            "Stop sharing"
                        } else {
                            "Start sharing"
                        })
                        .clicked()
                    {
                        self.sharing = !self.sharing;
                    }
                })
            });
        });
        let request = (
            (before != self.settings).then(|| self.settings.clone()),
            (sharing != self.sharing).then_some(self.sharing),
        );
        if exchange(&request, self).is_err() {
            ctx.send_viewport_cmd(egui::ViewportCommand::Close);
        }
        ctx.request_repaint_after(Duration::from_secs(1));
    }
}
fn main() {
    if std::env::args()
        .nth(1)
        .is_some_and(|v| v.starts_with("chrome-extension://"))
    {
        native_host();
        return;
    }
    if std::env::args().any(|s| s == "--settings") {
        let Some(_guard) = lifecycle::singleton(r"Local\OpenAI.Presence.Settings") else {
            return;
        };
        settings_window();
        return;
    }
    let Some(_guard) = lifecycle::singleton(r"Local\OpenAI.Presence.Companion") else {
        return;
    };
    let menu = Menu::new();
    let open = MenuItem::with_id(MenuId::new("open"), "Open settings", true, None);
    let stop = MenuItem::with_id(MenuId::new("stop"), "Stop presence", true, None);
    let quit = MenuItem::with_id(MenuId::new("quit"), "Quit", true, None);
    menu.append(&open).expect("tray menu");
    menu.append(&stop).expect("tray menu");
    menu.append(&quit).expect("tray menu");
    let icon = image::load_from_memory(include_bytes!("../artwork/chatgpt.png"))
        .ok()
        .and_then(|v| {
            let rgba = v.to_rgba8();
            Icon::from_rgba(rgba.into_raw(), v.width(), v.height()).ok()
        });
    let _tray = icon.and_then(|i| {
        TrayIconBuilder::new()
            .with_icon(i)
            .with_tooltip("OpenAI Presence")
            .with_menu(Box::new(menu))
            .build()
            .ok()
    });
    let state = Arc::new(Mutex::new((
        engine_settings(),
        true,
        None,
        String::new(),
        mode::Info::default(),
    )));
    start_runtime(state, now());
    unsafe {
        use windows::Win32::UI::WindowsAndMessaging::*;
        let mut msg = MSG::default();
        while GetMessageW(&mut msg, None, 0, 0).0 > 0 {
            let _ = TranslateMessage(&msg);
            DispatchMessageW(&msg);
        }
    }
}
fn settings_window() {
    let opts = eframe::NativeOptions {
        viewport: egui::ViewportBuilder::default().with_inner_size([690., 620.]),
        ..Default::default()
    };
    let _ = eframe::run_native(
        "OpenAI Presence",
        opts,
        Box::new(|_| Ok(Box::new(App::default()))),
    );
}

fn native_host() {
    let mut input = std::io::stdin().lock();
    loop {
        let mut header = [0u8; 4];
        if input.read_exact(&mut header).is_err() {
            break;
        }
        let length = u32::from_le_bytes(header) as usize;
        if length == 0 || length > 4096 {
            break;
        }
        let mut body = vec![0u8; length];
        if input.read_exact(&mut body).is_err() {
            break;
        }
        let Ok(value) = serde_json::from_slice::<serde_json::Value>(&body) else {
            break;
        };
        let valid = value
            .get("browser")
            .and_then(|v| v.as_str())
            .is_some_and(|v| v == "chrome" || v == "msedge")
            && value.get("active").and_then(|v| v.as_bool()).is_some()
            && value.get("action").and_then(|v| v.as_str()).is_some();
        if !valid {
            continue;
        }
        // Native messaging acknowledgement is deliberately empty. The desktop companion
        // owns the Discord connection and the browser only needs a reliable host process.
        let p = browser_signal_path();
        let t = p.with_extension("tmp");
        if let Ok(bytes) = serde_json::to_vec(&value) {
            let _ = fs::write(&t, bytes);
            let _ = fs::rename(t, p);
        }
    }
}
type Request = (Option<Settings>, Option<bool>);
type Status = (Settings, bool, Option<Mode>, String, i64, mode::Info);
fn exchange(request: &Request, app: &mut App) -> std::io::Result<()> {
    use std::io::Write;
    writeln!(std::io::stdout(), "{}", serde_json::to_string(request)?)?;
    std::io::stdout().flush()?;
    let mut line = String::new();
    std::io::stdin().read_line(&mut line)?;
    let (s, sharing, mode, status, start, info): Status = serde_json::from_str(&line)?;
    app.info = info;
    app.settings = s;
    app.sharing = sharing;
    if let Some(mode) = mode {
        app.mode = mode
    }
    app.discord = status;
    app.start = start;
    Ok(())
}
fn open_settings(state: SharedRuntime, start: i64) {
    use std::io::{BufRead, BufReader, Write};
    use std::process::{Command, Stdio};
    let Ok(exe) = std::env::current_exe() else {
        return;
    };
    let Ok(mut child) = Command::new(exe)
        .arg("--settings")
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
    else {
        return;
    };
    std::thread::Builder::new()
        .name("settings-ipc".into())
        .spawn(move || {
            let mut input = child.stdin.take().unwrap();
            for line in BufReader::new(child.stdout.take().unwrap())
                .lines()
                .map_while(Result::ok)
            {
                let Ok((settings, share)) = serde_json::from_str::<Request>(&line) else {
                    break;
                };
                let snapshot = {
                    let mut s = state.lock().unwrap();
                    if let Some(mut settings) = settings {
                        if settings.startup != s.0.startup && !startup(settings.startup) {
                            settings.startup = s.0.startup;
                        }
                        save(&settings);
                        s.0 = settings;
                    }
                    if let Some(share) = share {
                        s.1 = share;
                    }
                    (s.0.clone(), s.1, s.2, s.3.clone(), start, s.4.clone())
                };
                if writeln!(input, "{}", serde_json::to_string(&snapshot).unwrap()).is_err() {
                    break;
                }
            }
            drop(input);
            let _ = child.wait();
        })
        .expect("settings IPC");
}
fn start_runtime(state: SharedRuntime, start: i64) {
    let ctl = state.clone();
    let stop = Arc::new(AtomicBool::new(false));
    let quit = stop.clone();
    let tray_state = state.clone();
    MenuEvent::set_event_handler(Some(move |event: MenuEvent| {
        if event.id == MenuId::new("open") {
            open_settings(ctl.clone(), start)
        } else if event.id == MenuId::new("stop") {
            ctl.lock().unwrap().1 = false;
            lifecycle::log("tray stop");
        } else if event.id == MenuId::new("quit") {
            quit.store(true, Ordering::Release);
            lifecycle::log("tray quit");
            std::thread::spawn(|| {
                std::thread::sleep(Duration::from_secs(5));
                std::process::exit(42)
            });
        }
    }));
    TrayIconEvent::set_event_handler(Some(move |event| {
        if matches!(event, TrayIconEvent::DoubleClick { .. }) {
            open_settings(tray_state.clone(), start)
        }
    }));

    let (send, receive) = std::sync::mpsc::channel();
    std::thread::Builder::new()
        .name("uia-detector".into())
        .spawn(move || mode::monitor(send))
        .expect("selector");

    std::thread::Builder::new()
        .name("presence-engine".into())
        .spawn(move || {
            let mut rpc = None::<discord::Discord>;
            let mut id = String::new();
            let mut missing = 0;
            let mut previous = String::new();
            let mut last_activity =
                None::<(Mode, Option<String>, Option<String>, bool, bool, bool)>;
            let mut last_sent = std::time::Instant::now() - Duration::from_secs(15);
            let mut current = None;
            loop {
                match receive.recv_timeout(Duration::from_millis(900)) {
                    Ok(sample) => current = Some(sample),
                    Err(std::sync::mpsc::RecvTimeoutError::Disconnected) => {
                        if let Some(mut r) = rpc {
                            r.clear();
                        }
                        std::process::exit(1)
                    }
                    _ => {}
                }
                let manual = stop.load(Ordering::Acquire);
                if lifecycle::window().is_none() {
                    missing += 1
                } else {
                    missing = 0
                }
                if manual || missing >= 4 {
                    lifecycle::log("shutdown clearing activity");
                    if let Some(ref mut r) = rpc {
                        lifecycle::log(&r.clear());
                    }
                    std::process::exit(if manual { 42 } else { 0 })
                }
                if let Some((m, ref info)) = current {
                    let (s, share, _, _, _) = state.lock().unwrap().clone();
                    let next = if m == Mode::Codex {
                        &s.codex_id
                    } else {
                        &s.chat_id
                    };
                    if rpc.is_none() || id != *next {
                        if let Some(mut old) = rpc.take() {
                            lifecycle::log(&format!("clear {id}: {}", old.clear()));
                        }
                        id = next.clone();
                        lifecycle::log(&format!("selector {m:?} -> {id}; start {start}"));
                        rpc = Some(discord::Discord::new(id.clone()));
                        previous.clear();
                    }
                    let signature = (
                        m,
                        info.model.clone(),
                        info.effort.clone(),
                        info.typing,
                        info.busy,
                        info.idle,
                    );
                    let status = if last_activity.as_ref() != Some(&signature)
                        || last_sent.elapsed() >= Duration::from_secs(10)
                    {
                        last_activity = Some(signature);
                        last_sent = std::time::Instant::now();
                        let status = rpc
                            .as_mut()
                            .unwrap()
                            .set((share && !id.is_empty()).then(|| payload(&s, m, info, start)));
                        lifecycle::log(&format!(
                            "activity {:?} model={:?} effort={:?} typing={} processing={} idle={}",
                            m, info.model, info.effort, info.typing, info.busy, info.idle
                        ));
                        status
                    } else {
                        previous.clone()
                    };
                    if status != previous {
                        lifecycle::log(&format!("RPC {id} {status}"));
                        previous = status.clone();
                    }
                    let mut view = state.lock().unwrap();
                    view.2 = Some(m);
                    view.3 = status;
                    view.4 = info.clone();
                    view.4.pid = std::process::id();
                }
            }
        })
        .expect("presence engine thread");
}
#[test]
fn privacy_and_timer() {
    let mut settings = Settings {
        private: true,
        alias: "alias".into(),
        ..Default::default()
    };
    let info = mode::Info {
        model: Some("test".into()),
        busy: true,
        ..Default::default()
    };
    let v = payload(&settings, Mode::Codex, &info, 42);
    assert!(v.get("state").is_none() && v.get("timestamps").is_none());
    settings.private = false;
    for m in [Mode::ChatGPT, Mode::Codex] {
        assert_eq!(payload(&settings, m, &info, 42)["timestamps"]["start"], 42);
    }
}
