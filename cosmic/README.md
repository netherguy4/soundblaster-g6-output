# COSMIC panel applet

Native COSMIC 1.8 frontend for the `g6-output` CLI. Left-click the **G6** panel indicator to toggle headphones/speakers; right-click (or press Shift+F10 while focused) to choose an output explicitly or switch Direct Mode. The icon reflects the actual device reply: the applet reads `g6-output status --json`, which never falls back to a cached output. Errors appear in the popup. Commands run asynchronously, one at a time, with a three-second deadline. Device connection/output is checked quietly every five seconds. Background reads keep controls enabled and preserve the displayed output; a click during a read is queued until it finishes. Only a user-requested switch displays progress.

The CLI is looked up in `~/.local/bin` first and then on `PATH`.

Release archives contain a built applet. To build and install it from source:

```sh
unset APPIMAGE APPDIR LD_LIBRARY_PATH
cargo test --locked --release --jobs 2
cargo build --locked --release --jobs 2
../install.sh --widget cosmic
```

Add **Sound Blaster G6 Output** in COSMIC panel settings. The applet needs no new system service or root access. `Cargo.lock` pins libcosmic and cosmic-config together at COSMIC 1.8 commit `d4d71fd53e5ed6bd3a430089114dffa2da3cd498`.
