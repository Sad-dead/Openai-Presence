use crate::{lifecycle, mode, settings_path, Mode};
use serde::{Deserialize, Serialize};
use std::{
    fs,
    io::Read,
    path::Path,
    time::{Duration, SystemTime},
};

const TTL: Duration = Duration::from_secs(9);

#[derive(Deserialize, Serialize)]
#[serde(deny_unknown_fields)]
struct Signal {
    browser: String,
    active: bool,
    model: String,
    effort: String,
    action: String,
}

impl Signal {
    fn parse(bytes: &[u8]) -> Option<Self> {
        let s: Self = serde_json::from_slice(bytes).ok()?;
        (s.active
            && matches!(s.browser.as_str(), "chrome" | "msedge")
            && (s.model.is_empty() || mode::valid_model(&s.model))
            && (s.effort.is_empty() || mode::valid_effort(&s.effort))
            && matches!(
                s.action.as_str(),
                "Using ChatGPT"
                    | "Chatting"
                    | "Exploring GPTs"
                    | "In settings"
                    | "Generating a response"
            ))
        .then_some(s)
    }
}

fn newest(dir: &Path, now: SystemTime) -> Option<(Mode, mode::Info)> {
    let (_, s) = fs::read_dir(dir)
        .ok()?
        .flatten()
        .filter_map(|entry| {
            let path = entry.path();
            if path.extension()? != "json" || path.file_stem()?.to_str()?.parse::<u32>().is_err() {
                return None;
            }
            let meta = entry.metadata().ok()?;
            let time = meta.modified().ok()?;
            if meta.len() > 4096 || now.duration_since(time).ok()? > TTL {
                return None;
            }
            Some((time, Signal::parse(&fs::read(path).ok()?)?))
        })
        .max_by_key(|(time, _)| *time)?;
    let busy = s.action == "Generating a response";
    Some((
        Mode::ChatGPT,
        mode::Info {
            model: (!s.model.is_empty()).then_some(s.model),
            effort: (!s.effort.is_empty()).then_some(s.effort),
            browser_action: (!busy).then_some(s.action),
            busy,
            ..Default::default()
        },
    ))
}

pub fn current() -> Option<(Mode, mode::Info)> {
    newest(
        &settings_path().with_file_name("browser"),
        SystemTime::now(),
    )
}

pub fn native_host() {
    let dir = settings_path().with_file_name("browser");
    if fs::create_dir_all(&dir).is_err() {
        return;
    }
    let path = dir.join(format!("{}.json", std::process::id()));
    let tmp = path.with_extension("tmp");
    let mut input = std::io::stdin().lock();
    let mut first = true;
    let mut header = [0; 4];
    while input.read_exact(&mut header).is_ok() {
        let size = u32::from_le_bytes(header) as usize;
        if !(1..=4096).contains(&size) {
            break;
        }
        let mut body = vec![0; size];
        if input.read_exact(&mut body).is_err() {
            break;
        }
        let Some(signal) = Signal::parse(&body) else {
            break;
        };
        if fs::write(&tmp, serde_json::to_vec(&signal).unwrap())
            .and_then(|_| fs::rename(&tmp, &path))
            .is_err()
        {
            break;
        }
        if first && !lifecycle::companion_running() {
            if let Ok(exe) = std::env::current_exe() {
                let _ = std::process::Command::new(exe).arg("--engine").spawn();
            }
        }
        first = false;
    }
    let _ = fs::remove_file(path);
    let _ = fs::remove_file(tmp);
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;
    #[test]
    fn focused_host_lifetime_and_allowlist() {
        let dir = std::env::temp_dir().join(format!("op-signal-test-{}", std::process::id()));
        fs::create_dir(&dir).unwrap();
        let mut msg = json!({"browser":"chrome","active":true,"action":"Chatting","model":"GPT-5.2","effort":"High"});
        let first = dir.join("1.json");
        fs::write(&first, msg.to_string()).unwrap();
        let when = fs::metadata(&first).unwrap().modified().unwrap();
        assert_eq!(
            newest(&dir, when).unwrap().1.model.as_deref(),
            Some("GPT-5.2")
        );
        assert!(newest(&dir, when + TTL + Duration::from_secs(1)).is_none());
        msg["model"] = json!("o3");
        let second = dir.join("2.json");
        fs::write(&second, msg.to_string()).unwrap();
        fs::remove_file(&first).unwrap();
        assert_eq!(
            newest(&dir, SystemTime::now()).unwrap().1.model.as_deref(),
            Some("o3")
        );
        for (key, value) in [
            ("title", json!("unknown")),
            ("action", json!("unlisted")),
            ("effort", json!("other")),
            ("active", json!(false)),
            ("model", json!("private/123")),
        ] {
            let mut invalid = msg.clone();
            invalid[key] = value;
            assert!(Signal::parse(invalid.to_string().as_bytes()).is_none());
        }
        fs::remove_file(second).unwrap();
        fs::remove_dir(dir).unwrap();
    }
}
