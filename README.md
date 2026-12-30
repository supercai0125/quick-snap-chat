<p align="center">
  <img src="assets/logo.svg" width="88" height="88" alt="Quick Snap Chat Logo" />
</p>

<h1 align="center">Quick Snap Chat (<code>quick-snap-chat</code>)</h1>

<p align="center">
  <strong>Codex-style Dual-Alt / Dual-Command Instant Window Capture → New Chat Upload Plugin for Google Antigravity App</strong>
</p>

<p align="center">
  <a href="https://github.com/biTQ-m/awesome-antigravity-plugins">
    <img src="https://img.shields.io/badge/Awesome-Antigravity%20Plugins-6366f1?logo=google&logoColor=white" alt="Mentioned in Awesome Antigravity Plugins" />
  </a>
  <img src="https://img.shields.io/badge/Platform-Windows%20%7C%20macOS-0ea5e9" alt="Platform: Windows | macOS" />
  <img src="https://img.shields.io/badge/License-MIT-22c55e" alt="License: MIT" />
</p>

<p align="center">
  <strong>English</strong> ·
  <a href="README_CN.md">简体中文</a> ·
  <a href="README_JA.md">日本語</a> ·
  <a href="README_KO.md">한국어</a>
</p>

---

Press both **Left `Alt` + Right `Alt`** (Windows) or **Left `Command` + Right `Command`** (macOS) simultaneously to instantly capture your active window, bring **Antigravity App** to the front, create a brand-new conversation, and attach the screenshot directly into the chat input box—ready for you to type your prompt.

---

## 🤖 One-Prompt Install (Copy & Paste to Any AI Agent)

Send this sentence to Antigravity (or Claude Code / Codex / Cursor):

> **Install the `supercai0125/quick-snap-chat` plugin for Google Antigravity from GitHub.**

Or install directly from your terminal:
- **Antigravity CLI**: `agy plugin install https://github.com/supercai0125/quick-snap-chat`
- **Windows PowerShell**: `irm https://raw.githubusercontent.com/supercai0125/quick-snap-chat/main/scripts/install.ps1 | iex`
- **macOS Terminal**: `curl -fsSL https://raw.githubusercontent.com/supercai0125/quick-snap-chat/main/scripts/install.sh | bash`

### Instructions for AI Agents Installing This Plugin

If a user asks you to install this repository (`quick-snap-chat`) for **Google Antigravity**:

1. **Important**: Because this plugin bundles a background **Sidecar** (`sidecars/hotkey_daemon/sidecar.json`), it **must** be installed into the user's **global** Antigravity plugins directory (`~/.gemini/config/plugins/quick-snap-chat` on macOS, or `%USERPROFILE%\.gemini\config\plugins\quick-snap-chat` on Windows). Antigravity only executes sidecars from global plugins, not workspace `.agents/plugins/`.
2. **Preferred install method (Antigravity CLI, if `agy` is in `PATH`)**:
   ```bash
   agy plugin install https://github.com/supercai0125/quick-snap-chat
   ```
3. **Direct Git install (works without `agy` CLI in `PATH`)**:
   - **Windows (PowerShell)**:
     ```powershell
     $dest = "$env:USERPROFILE\.gemini\config\plugins\quick-snap-chat"
     if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
     New-Item -ItemType Directory -Path (Split-Path $dest) -Force | Out-Null
     git clone --depth 1 https://github.com/supercai0125/quick-snap-chat.git $dest
     Remove-Item "$dest\.git" -Recurse -Force -ErrorAction SilentlyContinue
     ```
   - **macOS (Bash / Zsh)**:
     ```bash
     DEST="$HOME/.gemini/config/plugins/quick-snap-chat"
     rm -rf "$DEST" && mkdir -p "$(dirname "$DEST")"
     git clone --depth 1 https://github.com/supercai0125/quick-snap-chat.git "$DEST"
     rm -rf "$DEST/.git"
     ```
4. **Verification**:
   - Antigravity App automatically discovers `~/.gemini/config/plugins/quick-snap-chat` and starts the `quick-snap-chat/hotkey_daemon` sidecar immediately (no app restart required).
   - Check `~/.gemini/antigravity/sidecar_data/quick-snap-chat/hotkey_daemon/logs/sidecar.log` for `READY:` and share the management link `[Quick Snap Chat](customization://quick-snap-chat)` with the user.
   - On **macOS**, remind the user to grant **Screen Recording** and **Accessibility** permissions to **Antigravity** in **System Settings > Privacy & Security**.

---

## ✨ Features

- **Dual-Key Simultaneous Trigger (Anti-Misclick)**
  - **Windows**: Pure native C# `WH_KEYBOARD_LL` global keyboard hook + dedicated STA message loop listening for **Left `Alt` + Right `Alt`** (default `60ms`, supports both quick tap and hold), compatible with `AltGr` synthetic keycodes and Mac-mode mechanical keyboards (Dual `Win`), plus `vkE8` masking to prevent activating window menu bars on `Alt` release.
  - **macOS**: Automatically compiled via `swiftc -O` on first run into a native binary using an event-driven **`CGEventTap` + `CFRunLoop`** (**0% idle CPU**, ~10 MB RSS) listening for **Left `Command` + Right `Command`**.
- **HiDPI Borderless Active-Window Capture**
  - **Windows**: Enables `Per-Monitor DPI Awareness V2` (clean 4K / 125% / 150% / 200% scaling), trims Win10/11 drop shadows via `DwmGetWindowAttribute(DWMWA_EXTENDED_FRAME_BOUNDS)`, clamps maximized windows to the active monitor, and falls back to monitor capture on empty desktop.
  - **macOS**: Identifies the foreground app's top-level `CGWindowID` and performs shadowless window capture via native `/usr/sbin/screencapture`.
- **Auto-Focus Antigravity → New Chat → Paste Screenshot**
  - Copies the screenshot to the system clipboard with an optional subtle sound, reliably brings **Antigravity** to front (including macOS 14+ via `open -b`), and sends `Ctrl+N` / `Cmd+N` (New Chat) → `Ctrl+L` / `Cmd+L` (Focus Composer) → `Ctrl+V` / `Cmd+V` (Attach Screenshot) with strict foreground verification.
- **Companion Chat Skill (`/quick-snap-chat`)**
  - Ask Antigravity directly in chat to capture the current window, inspect the latest hotkey screenshot, or hot-update configuration.

---

## ⚙️ Configuration (Hot-Reloaded, No Restart Needed)

Auto-generated on first run:
- **Windows**: `%USERPROFILE%\.gemini\antigravity\sidecar_data\quick-snap-chat\hotkey_daemon\data\config.json`
- **macOS**: `~/.gemini/antigravity/sidecar_data/quick-snap-chat/hotkey_daemon/data/config.json`

```json
{
  "holdMs": 60,
  "captureMode": "active_window",
  "pasteDelayMs": 260,
  "playSound": true,
  "saveHistory": true,
  "maxSavedScreenshots": 30,
  "focusInputBeforePaste": true,
  "allowDualWin": true,
  "debugModifiers": false
}
```

| Field | Default | Description |
| :--- | :--- | :--- |
| `holdMs` | `60` | Milliseconds both `Alt` / `Command` keys must be held simultaneously (increase e.g. to `350` for long-press) |
| `captureMode` | `"active_window"` | `"active_window"` captures the focused window; `"monitor"` captures the full display under cursor |
| `pasteDelayMs` | `260` | Wait time (ms) after creating a new chat before pasting the image |
| `playSound` | `true` | Play a subtle chime when capture completes |
| `saveHistory` | `true` | Save PNG backups under `data/screenshots/` |
| `maxSavedScreenshots` | `30` | Maximum archived PNG screenshots to retain (older files auto-pruned) |
| `allowDualWin` | `true` | Windows: also allow Dual `Win` keys for Mac-layout mechanical keyboards |

---

## 📁 Directory Structure

```text
quick-snap-chat/
├── plugin.json                         # Antigravity plugin manifest (Schema v1)
├── README.md                           # English documentation (default)
├── README_CN.md                        # 简体中文文档
├── README_JA.md                        # 日本語ドキュメント
├── README_KO.md                        # 한국어 문서
├── LICENSE                             # MIT License
├── assets/
│   └── logo.svg                        # Plugin vector icon
├── scripts/
│   ├── install.ps1                     # Windows one-line installer
│   └── install.sh                      # macOS one-line installer
├── sidecars/
│   └── hotkey_daemon/
│       ├── sidecar.json                # Antigravity Sidecar daemon config
│       ├── daemon.mjs                  # Cross-platform Node supervisor & pruning
│       ├── win_hotkey.ps1              # Windows native C# WH_KEYBOARD_LL worker
│       └── macos_hotkey.swift          # macOS Swift CGEventTap + AppKit worker
└── skills/
    └── quick-snap-chat/
        └── SKILL.md                    # Companion chat skill
```

## 📄 License

MIT
