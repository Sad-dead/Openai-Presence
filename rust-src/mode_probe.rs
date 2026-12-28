#[allow(dead_code)]
mod lifecycle;
mod mode;
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Mode {
    ChatGPT,
    Codex,
}
fn main() {
    let (tx, rx) = std::sync::mpsc::channel();
    std::thread::spawn(move || mode::monitor(tx));
    for data in rx {
        println!("{data:?}");
    }
}
