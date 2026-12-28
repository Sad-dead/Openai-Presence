use std::{
    ffi::c_void,
    io::Write,
    os::windows::io::{FromRawHandle, OwnedHandle},
};
#[link(name = "user32")]
extern "system" {
    fn EnumWindows(cb: unsafe extern "system" fn(isize, isize) -> i32, data: isize) -> i32;
    fn GetWindowThreadProcessId(h: isize, p: *mut u32) -> u32;
    fn GetClassNameW(h: isize, b: *mut u16, n: i32) -> i32;
    fn IsWindowVisible(h: isize) -> i32;
}
#[link(name = "kernel32")]
extern "system" {
    fn OpenProcess(access: u32, inherit: i32, pid: u32) -> *mut c_void;
    fn GetPackageFamilyName(h: *mut c_void, n: *mut u32, b: *mut u16) -> i32;
    fn CloseHandle(h: *mut c_void) -> i32;
    fn CreateMutexW(attr: *const c_void, owner: i32, name: *const u16) -> *mut c_void;
    fn GetLastError() -> u32;
}
pub fn singleton(name: &str) -> Option<OwnedHandle> {
    let name: Vec<_> = name.encode_utf16().chain(Some(0)).collect();
    unsafe {
        let h = CreateMutexW(std::ptr::null(), 0, name.as_ptr());
        let exists = GetLastError() == 183;
        if h.is_null() {
            return None;
        }
        let guard = OwnedHandle::from_raw_handle(h);
        (!exists).then_some(guard)
    }
}
#[allow(dead_code)]
pub fn companion_running() -> bool {
    let name: Vec<_> = r"Local\OpenAI.Presence.Public.Companion"
        .encode_utf16()
        .chain(Some(0))
        .collect();
    unsafe {
        let h = CreateMutexW(std::ptr::null(), 0, name.as_ptr());
        let exists = GetLastError() == 183;
        if !h.is_null() {
            let _ = OwnedHandle::from_raw_handle(h);
        }
        exists
    }
}
pub fn window() -> Option<(isize, u32)> {
    unsafe extern "system" fn visit(h: isize, data: isize) -> i32 {
        unsafe {
            if IsWindowVisible(h) == 0 {
                return 1;
            }
            let mut class = [0; 64];
            let n = GetClassNameW(h, class.as_mut_ptr(), 64);
            if String::from_utf16_lossy(&class[..n as usize]) != "Chrome_WidgetWin_1" {
                return 1;
            }
            let mut pid = 0;
            GetWindowThreadProcessId(h, &mut pid);
            let p = OpenProcess(0x1000, 0, pid);
            if p.is_null() {
                return 1;
            }
            let mut family = [0; 256];
            let mut len = 256;
            let result = GetPackageFamilyName(p, &mut len, family.as_mut_ptr());
            CloseHandle(p);
            if result == 0
                && String::from_utf16_lossy(&family[..len as usize - 1])
                    == "OpenAI.Codex_2p2nqsd0c76g0"
            {
                *(data as *mut Option<(isize, u32)>) = Some((h, pid));
                return 0;
            }
            1
        }
    }
    let mut found = None;
    unsafe { EnumWindows(visit, &mut found as *mut _ as isize) };
    found
}
pub fn log(event: &str) {
    if let Some(dir) = dirs::data_local_dir() {
        let dir = dir.join("OpenAI Presence Public");
        let _ = std::fs::create_dir_all(&dir);
        if let Ok(mut f) = std::fs::OpenOptions::new()
            .create(true)
            .append(true)
            .open(dir.join("runtime.log"))
        {
            let _ = writeln!(
                f,
                "{:?} [{}] {}",
                std::time::SystemTime::now(),
                std::process::id(),
                event
            );
        }
    }
}
