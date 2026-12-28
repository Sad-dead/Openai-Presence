use serde_json::{json, Value};
use std::{
    fs::OpenOptions,
    io::{Read, Write},
};
pub struct Discord {
    pipe: Option<std::fs::File>,
    id: String,
    last: Option<String>,
    pid: u32,
}
impl Discord {
    pub fn new(id: String) -> Self {
        Self {
            pipe: None,
            id,
            last: None,
            pid: std::process::id(),
        }
    }
    fn connect(&mut self) -> std::io::Result<()> {
        for n in 0..10 {
            let path = format!(r"\\.\pipe\discord-ipc-{n}");
            if let Ok(f) = OpenOptions::new().read(true).write(true).open(path) {
                use std::os::windows::io::AsRawHandle;
                use windows::Win32::{
                    Foundation::HANDLE,
                    System::Pipes::{SetNamedPipeHandleState, PIPE_NOWAIT},
                };
                unsafe {
                    SetNamedPipeHandleState(
                        HANDLE(f.as_raw_handle()),
                        Some(&PIPE_NOWAIT),
                        None,
                        None,
                    )?;
                }
                self.pipe = Some(f);
                break;
            }
        }
        let p = self.pipe.as_mut().ok_or_else(|| {
            std::io::Error::new(std::io::ErrorKind::NotConnected, "Discord offline")
        })?;
        write_frame(p, 0, &json!({"v":1,"client_id":self.id}))?;
        let (_, ready) = read_frame(p)?;
        if ready["evt"] != "READY" {
            return Err(std::io::Error::other("Handshake rejected"));
        }
        Ok(())
    }
    pub fn set(&mut self, activity: Option<Value>) -> String {
        let body = activity.as_ref().map(Value::to_string);
        if self.pipe.as_ref().is_some_and(|p| available(p).is_err()) {
            self.pipe = None;
            self.last = None;
        }
        if body.is_none() && self.last.is_none() {
            return "Standby".into();
        }
        if self.pipe.is_some() && body == self.last {
            return "Connected".into();
        }
        if self.pipe.is_none() && self.connect().is_err() {
            self.pipe = None;
            self.last = None;
            return "Discord offline".into();
        }
        let p = match self.pipe.as_mut() {
            Some(p) => p,
            None => return "Discord offline".into(),
        };
        static COUNTER: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(0);
        let nonce = COUNTER
            .fetch_add(1, std::sync::atomic::Ordering::Relaxed)
            .to_string();
        let payload =
            json!({"cmd":"SET_ACTIVITY","args":{"pid":self.pid,"activity":activity},"nonce":nonce});
        if write_frame(p, 1, &payload).is_err() {
            self.pipe = None;
            self.last = None;
            return "Discord reconnecting".into();
        }
        match acknowledgement(p, &nonce, activity.is_some().then_some(self.id.as_str())) {
            Ok(false) => "Discord rejected activity".into(),
            Ok(_) => {
                self.last = body;
                "Connected".into()
            }
            Err(_) => {
                self.pipe = None;
                self.last = None;
                "Discord reconnecting".into()
            }
        }
    }
    pub fn clear(&mut self) -> String {
        self.set(None)
    }
}
fn write_frame(p: &mut std::fs::File, op: i32, v: &Value) -> std::io::Result<()> {
    let b = serde_json::to_vec(v)?;
    let mut frame = Vec::with_capacity(8 + b.len());
    frame.extend(op.to_le_bytes());
    frame.extend((b.len() as i32).to_le_bytes());
    frame.extend(b);
    if p.write(&frame)? == frame.len() {
        Ok(())
    } else {
        Err(std::io::ErrorKind::WriteZero.into())
    }
}
fn read_frame(p: &mut std::fs::File) -> std::io::Result<(u32, Value)> {
    let mut h = [0u8; 8];
    wait_bytes(p, 8)?;
    p.read_exact(&mut h)?;
    let n = i32::from_le_bytes(h[4..8].try_into().unwrap());
    if !(1..=65536).contains(&n) {
        return Err(std::io::Error::new(
            std::io::ErrorKind::InvalidData,
            "frame",
        ));
    }
    let mut b = vec![0; n as usize];
    wait_bytes(p, b.len() as u32)?;
    p.read_exact(&mut b)?;
    Ok((
        u32::from_le_bytes(h[..4].try_into().unwrap()),
        serde_json::from_slice(&b)?,
    ))
}
fn available(p: &std::fs::File) -> std::io::Result<u32> {
    use std::os::windows::io::AsRawHandle;
    let mut n = 0;
    unsafe {
        windows::Win32::System::Pipes::PeekNamedPipe(
            windows::Win32::Foundation::HANDLE(p.as_raw_handle()),
            None,
            0,
            None,
            Some(&mut n),
            None,
        )?;
    }
    Ok(n)
}
fn wait_bytes(p: &std::fs::File, n: u32) -> std::io::Result<()> {
    let start = std::time::Instant::now();
    while available(p)? < n {
        if start.elapsed().as_secs() >= 2 {
            return Err(std::io::ErrorKind::TimedOut.into());
        }
        std::thread::sleep(std::time::Duration::from_millis(10));
    }
    Ok(())
}
fn acknowledgement(p: &mut std::fs::File, nonce: &str, id: Option<&str>) -> std::io::Result<bool> {
    for _ in 0..8 {
        let (op, v) = read_frame(p)?;
        match op {
            3 => write_frame(p, 4, &v)?,
            1 if v["nonce"] == nonce => {
                return Ok(v["cmd"] == "SET_ACTIVITY"
                    && v["evt"].is_null()
                    && id.is_none_or(|id| v["data"]["application_id"] == id))
            }
            2 => break,
            _ => {}
        }
    }
    Err(std::io::Error::other("Missing acknowledgement"))
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn fresh_client_clear_is_idle() {
        let mut rpc = Discord::new(String::new());
        assert_eq!(rpc.clear(), "Standby");
    }
    #[test]
    #[ignore = "Publishes briefly to the local Discord desktop client"]
    fn live_acknowledged_switch() {
        let start = crate::now();
        // Local verification only. IDs arrive over stdin and never enter the repository or settings.
        let ids: [String; 2] = serde_json::from_reader(std::io::stdin().lock())
            .expect("two verification IDs on stdin");
        for (product, id) in [
            ("ChatGPT", &ids[0]),
            ("Codex", &ids[1]),
            ("ChatGPT", &ids[0]),
        ] {
            let mut rpc = Discord::new(id.to_string());
            assert_eq!(
                rpc.set(Some(
                    json!({"details":format!("Verifying {product} presence"),"timestamps":{"start":start}})
                )),
                "Connected"
            );
            if let Ok(seconds) = std::env::var("PRESENCE_VERIFY_HOLD_SECONDS") {
                println!("Discord acknowledged {product}");
                std::thread::sleep(std::time::Duration::from_secs(
                    seconds.parse::<u64>().unwrap_or(0).min(120),
                ));
            }
            assert_eq!(rpc.clear(), "Connected");
        }
    }
}
