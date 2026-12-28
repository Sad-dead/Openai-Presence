use crate::Mode;
use uiautomation::{
    events::{CustomPropertyChangedEventHandlerFn, UIPropertyChangedEventHandler},
    UIElement,
};
use uiautomation::{
    types::{ControlType, TreeScope, UIProperty},
    UIAutomation,
};
fn selector(a: &UIAutomation) -> Option<(UIElement, UIElement)> {
    let (h, _) = crate::lifecycle::window()?;

    let root = a.element_from_handle(h.into()).ok()?;
    let named = |s: &str| a.create_property_condition(UIProperty::Name, s.into(), None);
    let names = a
        .create_or_condition(
            named("Switch mode, current mode: ChatGPT").ok()?,
            named("Switch mode, current mode: Codex").ok()?,
        )
        .ok()?;
    let condition = a
        .create_and_condition(
            names,
            a.create_property_condition(
                UIProperty::ControlType,
                (ControlType::Button as i32).into(),
                None,
            )
            .ok()?,
        )
        .ok()?;
    let button = root.find_first(TreeScope::Descendants, &condition).ok()?;
    Some((root, button))
}
fn read(button: &UIElement) -> Option<Mode> {
    selected_mode(&button.get_name().ok()?)
}
fn selected_mode(label: &str) -> Option<Mode> {
    match label {
        "Switch mode, current mode: ChatGPT" => Some(Mode::ChatGPT),
        "Switch mode, current mode: Codex" => Some(Mode::Codex),
        _ => None,
    }
}
use std::time::Duration;
#[derive(Default, Clone, Debug, PartialEq, serde::Serialize, serde::Deserialize)]
pub struct Info {
    pub pid: u32,
    pub read_ms: u64,
    pub model: Option<String>,
    pub effort: Option<String>,
    pub busy: bool,
    pub typing: bool,
    pub idle: bool,
    pub browser_action: Option<String>,
}
pub fn valid_model(label: &str) -> bool {
    if !label.is_ascii() || label.len() > 48 {
        return false;
    }
    let normalized = label.to_ascii_lowercase().replace(' ', "-");
    let Some(version) = normalized
        .strip_prefix("gpt-")
        .or_else(|| normalized.strip_prefix("gpt"))
        .or_else(|| normalized.strip_prefix('o'))
    else {
        return false;
    };
    let mut parts = version.split('-');
    let number = parts.next().unwrap_or_default();
    number
        .split('.')
        .all(|s| !s.is_empty() && s.len() <= 3 && s.bytes().all(|b| b.is_ascii_digit()))
        && parts.all(|s| {
            matches!(
                s,
                "mini"
                    | "nano"
                    | "pro"
                    | "codex"
                    | "thinking"
                    | "instant"
                    | "luna"
                    | "astra"
                    | "sol"
            )
        })
}
pub fn valid_effort(label: &str) -> bool {
    matches!(
        label.to_ascii_lowercase().as_str(),
        "low" | "medium" | "high" | "extra high" | "xhigh" | "light"
    )
}
fn controls(a: &UIAutomation, root: &UIElement) -> Vec<UIElement> {
    let Ok(condition) = a.create_property_condition(
        UIProperty::ControlType,
        (ControlType::Button as i32).into(),
        None,
    ) else {
        return vec![];
    };
    root.find_all(TreeScope::Descendants, &condition)
        .unwrap_or_default()
        .into_iter()
        .filter(|b| {
            b.get_classname()
                .is_ok_and(|c| c.contains("token-button-composer"))
        })
        .collect()
}
fn metadata(a: &UIAutomation, buttons: &[UIElement]) -> Info {
    let mut info = Info::default();
    for b in buttons {
        if b.is_offscreen().unwrap_or(true) {
            continue;
        }
        let class = b.get_classname().unwrap_or_default();
        if class.contains("token-button-composer") && !class.contains("size-token-button-composer")
        {
            let Ok(text) = a.create_property_condition(
                UIProperty::ControlType,
                (ControlType::Text as i32).into(),
                None,
            ) else {
                continue;
            };
            let fields = b
                .find_all(TreeScope::Children, &text)
                .unwrap_or_default()
                .into_iter()
                .filter_map(|t| t.get_name().ok())
                .map(|s| s.trim().to_owned())
                .filter(|s| !s.is_empty())
                .collect::<Vec<_>>();
            if (1..=2).contains(&fields.len())
                && fields.iter().all(|s| {
                    s.len() <= 64
                        && s.chars()
                            .all(|c| c.is_alphanumeric() || " .-_+/()".contains(c))
                })
            {
                let candidate = fields.first().cloned().unwrap_or_default();
                if valid_model(&candidate) {
                    info.model = Some(candidate);
                    info.effort = fields.get(1).filter(|v| valid_effort(v)).cloned();
                }
            }
        } else if class
            .split_whitespace()
            .any(|t| t == "size-token-button-composer")
        {
            if let Ok("Stop" | "Stop generating" | "Stop streaming") = b.get_name().as_deref() {
                info.busy = true;
            }
        }
    }
    info
}
use uiautomation::events::{CustomEventHandlerFn, UIEventHandler, UIEventType};
fn editors(a: &UIAutomation, root: &UIElement) -> Vec<UIElement> {
    let Ok(c) = a.create_property_condition(
        UIProperty::ControlType,
        (ControlType::Edit as i32).into(),
        None,
    ) else {
        return vec![];
    };
    root.find_all(TreeScope::Descendants, &c)
        .unwrap_or_default()
        .into_iter()
        .filter(|e| {
            e.get_classname()
                .is_ok_and(|s| s.split_whitespace().any(|c| c == "ProseMirror"))
                && !e.is_offscreen().unwrap_or(true)
        })
        .collect()
}
pub fn monitor(send: std::sync::mpsc::Sender<Option<(Mode, Info)>>) {
    let Ok(a) = UIAutomation::new() else { return };
    let mut delay = 200;
    loop {
        let Some((root, button)) = selector(&a) else {
            std::thread::sleep(Duration::from_millis(delay));
            delay = (delay * 2).min(3000);
            continue;
        };
        delay = 200;
        let (wake, events) = std::sync::mpsc::sync_channel(1);
        let callback: Box<CustomPropertyChangedEventHandlerFn> = Box::new(move |_, _, _| {
            let _ = wake.try_send(());
            Ok(())
        });
        let handler = UIPropertyChangedEventHandler::from(callback);
        let subscribed = a
            .add_property_changed_event_handler(
                &button,
                TreeScope::Element,
                None,
                &handler,
                &[UIProperty::Name],
            )
            .is_ok();
        crate::lifecycle::log(&format!("selector events {subscribed}"));
        let typed = std::sync::Arc::new(std::sync::Mutex::new(None::<std::time::Instant>));
        let stamp = typed.clone();
        let cb: Box<CustomEventHandlerFn> = Box::new(move |sender, _| {
            if sender.has_keyboard_focus().unwrap_or(false) {
                *stamp.lock().unwrap() = Some(std::time::Instant::now());
            }
            Ok(())
        });
        let typing_handler = UIEventHandler::from(cb);
        let mut bound = Vec::new();
        let mut last = None;
        let mut buttons = Vec::new();
        let mut refresh = std::time::Instant::now();
        let mut info = Info::default();
        let mut interval = 150;
        loop {
            let clock = std::time::Instant::now();
            let Some(mode) = read(&button) else { break };
            let elapsed = clock.elapsed();
            if last.as_ref().map(|(m, _)| *m) != Some(mode) {
                info = Info::default();
                if send.send(Some((mode, info.clone()))).is_err() {
                    return;
                }
                refresh = std::time::Instant::now();
                interval = 150;
            }
            if refresh <= std::time::Instant::now() {
                for e in bound.drain(..) {
                    let _ = a.remove_automation_event_handler(
                        UIEventType::Text_TextChanged,
                        &e,
                        &typing_handler,
                    );
                }
                bound = editors(&a, &root);
                for e in &bound {
                    let _ = a.add_automation_event_handler(
                        UIEventType::Text_TextChanged,
                        e,
                        TreeScope::Element,
                        None,
                        &typing_handler,
                    );
                }
                buttons = controls(&a, &root);
                refresh = std::time::Instant::now() + Duration::from_secs(12);
            }
            if interval >= 400 || last.is_none() {
                info = metadata(&a, &buttons);
                info.typing = !info.busy
                    && typed
                        .lock()
                        .unwrap()
                        .is_some_and(|t| t.elapsed() < Duration::from_secs(3));
                info.read_ms = elapsed.as_millis() as u64
            }
            if last.as_ref().is_none_or(|(m, i): &(Mode, Info)| {
                *m != mode
                    || i.model != info.model
                    || i.typing != info.typing
                    || i.idle != info.idle
                    || i.busy != info.busy
                    || i.effort != info.effort
            }) {
                last = Some((mode, info.clone()));
                if send.send(Some((mode, info.clone()))).is_err() {
                    return;
                }
            }
            interval = if events.recv_timeout(Duration::from_millis(interval)).is_ok() {
                150
            } else {
                (interval + 150).min(if subscribed { 650 } else { 450 })
            };
        }
        if send.send(None).is_err() {
            return;
        }
        for e in bound {
            let _ = a.remove_automation_event_handler(
                UIEventType::Text_TextChanged,
                &e,
                &typing_handler,
            );
        }
        let _ = a.remove_property_changed_event_handler(&button, &handler);
    }
}

#[cfg(test)]
mod selector_tests {
    use super::*;
    #[test]
    fn current_selector_supersedes_origin() {
        let chat = "Switch mode, current mode: ChatGPT";
        let code = "Switch mode, current mode: Codex";
        for origin in [chat, code] {
            assert!(selected_mode(origin).is_some());
            for (current, expected) in [(chat, Mode::ChatGPT), (code, Mode::Codex)] {
                assert_eq!(selected_mode(current), Some(expected));
            }
        }
        assert_eq!(selected_mode("unknown"), None);
    }
    #[test]
    fn known_model_and_effort_labels() {
        for label in [
            "GPT-5.6 Luna",
            "GPT-6.2 Astra",
            "GPT-6.2 Sol",
            "GPT-5.2",
            "o3",
        ] {
            assert!(valid_model(label), "valid model: {label}");
        }
        for label in ["Light", "High", "Extra high"] {
            assert!(valid_effort(label), "valid effort: {label}");
        }
        for label in ["my prompt", "GPT-5.6 Luna private text", "GPT-5.6/secret"] {
            assert!(!valid_model(label));
        }
        assert!(!valid_effort("private text"));
    }
}
