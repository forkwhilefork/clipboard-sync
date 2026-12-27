# clipboard-sync

Sync images from the **macOS clipboard** to a **remote headless Linux VM**, so a
terminal program on that VM (e.g. an AI coding agent) can paste them with Ctrl+V.
Text is ignored — images only.

## How it works

```
macOS: copy image
  → clipwatch (watches NSPasteboard)
    → ssh <host> clipboard-recv   (pipes PNG over stdin)
      → VM: clipboard-recv validates the PNG, writes /var/lib/clipboard-sync/latest.png,
        and serves it on the headless X clipboard (DISPLAY :98) via xclip
```

In an SSH session, Cmd+V can be made to fall through to the remote so the remote
program receives the paste (see the Ghostty tip below).

## Mac side

Build (needs Xcode Command Line Tools):

```sh
swiftc -O -o ~/bin/clipwatch mac/clipwatch.swift
~/bin/clipwatch root@YOUR_VM      # pushes the clipboard to ONE host
```

Autostart with launchd: edit `mac/local.clipwatch.plist` — set the binary path and
your host — then:

```sh
cp mac/local.clipwatch.plist ~/Library/LaunchAgents/
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/local.clipwatch.plist
# stop:   launchctl bootout gui/$(id -u)/local.clipwatch
# status: launchctl list | grep clipwatch   (log: /tmp/clipwatch.log)
```

> **Note:** clipwatch pushes to exactly **one** host (its argument). It does not
> follow whichever host you happen to SSH into. For several VMs, run one instance
> per host.

### Ghostty paste passthrough (optional)

`~/.config/ghostty/config`, reload with Cmd+Shift+comma:

```
keybind = performable:super+v=paste_from_clipboard
```

`performable:` pastes locally when possible, otherwise passes Cmd+V through to the
program running in the terminal (e.g. over SSH).

## VM side (per host)

A fresh VM needs:

1. `vm/clipboard-recv` installed at `/usr/local/bin/clipboard-recv` (chmod +x).
2. `xclip` installed.
3. A headless X server on `DISPLAY=:98`, e.g.
   `Xvfb :98 -screen 0 64x64x24 -nolisten tcp -noreset` (run it as a service).
4. Directory `/var/lib/clipboard-sync` writable by the SSH user.
5. Passwordless (key-based) SSH from the Mac to the host.

`DISPLAY`, the storage dir, and the Xvfb geometry are just defaults — change them
in `clipboard-recv` to taste.

## License

MIT — see LICENSE.
