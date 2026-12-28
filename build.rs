fn main() {
    println!("cargo:rerun-if-changed=artwork/presence.ico");
    winresource::WindowsResource::new()
        .set_icon("artwork/presence.ico")
        .set("ProductName", "OpenAI Presence Public")
        .set(
            "FileDescription",
            "OpenAI Presence public Windows companion",
        )
        .compile()
        .expect("Windows SDK resource compiler required");
}
