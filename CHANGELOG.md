# Changelog

## 2.0.1 — Stability and public release

- Check the exact event commit on Windows, including repositories using Git SHA-256.
- Build a per-user installer and a portable ZIP with the same payload and named SHA-256 checksums.
- Isolate public settings, processes, startup registration, shortcut and native host from earlier shared installations.
- Preserve the public startup preference on upgrade. Stop the watcher before replacing or removing the engine.
- Add Discord Application ID fields to Settings. Use an allowlisted browser signal with per-host ownership and expiry.
- Refresh the visible mode selector when accessibility events are missed, preserving the session timestamp across mode changes.
- Clear stale activity, validate composer metadata and bound writes to the Discord pipe.
- Browser presence publishes generic activity only, with no DOM text reads or model/effort extraction.

## 2.0.0

Initial public Rust companion, UI Automation detector, tray, watcher and browser native host.
