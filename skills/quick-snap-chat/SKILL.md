---
name: quick-snap-chat
description: Capture the active window or screen, read recent dual-Alt/Command hotkey screenshots, adjust Quick Snap Chat hotkey configuration (hold duration, active-window vs full-monitor capture, sound), or check daemon status.
---

# Quick Snap Chat Skill

This skill accompanies the **Quick Snap Chat** (`quick-snap-chat`) plugin, which runs a background sidecar (`quick-snap-chat/hotkey_daemon`) that listens for holding both **Left Alt + Right Alt** (Windows) or **Left Command + Right Command** (macOS) to capture the active window, open a new Antigravity chat, and paste the screenshot into the message composer.

## Paths

- **Plugin directory**: `~/.gemini/config/plugins/quick-snap-chat` (`%USERPROFILE%\.gemini\config\plugins\quick-snap-chat` on Windows)
- **Sidecar runtime data directory**: `~/.gemini/antigravity/sidecar_data/quick-snap-chat/hotkey_daemon`
  - **User config**: `data/config.json` (hot-reloaded automatically on every trigger — no restart needed!)
  - **Saved screenshots**: `data/screenshots/snap-*.png`
  - **Daemon logs**: `logs/`

## Common Operations

### 1. Capture the Active Window or Screen On Demand

When the user asks in chat to capture the current window or screen right now and analyze it:

- **Windows (PowerShell)**:
  ```powershell
  powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "$env:USERPROFILE\.gemini\config\plugins\quick-snap-chat\sidecars\hotkey_daemon\win_hotkey.ps1" -CaptureNow
  ```
  (Pass `-ModeOverride monitor` if the user specifically asked for the full screen instead of the active window.)
- **macOS (Bash)**:
  ```bash
  /usr/bin/swift "$HOME/.gemini/config/plugins/quick-snap-chat/sidecars/hotkey_daemon/macos_hotkey.swift" "$HOME/.gemini/antigravity/sidecar_data/quick-snap-chat/hotkey_daemon/data/config.json" "$HOME/.gemini/antigravity/sidecar_data/quick-snap-chat/hotkey_daemon/data/screenshots" --capture-now
  ```
- Parse `savedPath` from the JSON output and call `read_file` on that `.png` path to inspect the image.

### 2. Inspect the Latest Hotkey Screenshot

List `data/screenshots/snap-*.png` sorted by last modified time descending, then call `read_file` on the newest file.

### 3. Update Hotkey & Capture Settings (`data/config.json`)

Edit `~/.gemini/antigravity/sidecar_data/quick-snap-chat/hotkey_daemon/data/config.json` (create parent directories if missing). Supported keys:

```json
{
  "holdMs": 60,
  "captureMode": "active_window",
  "pasteDelayMs": 260,
  "playSound": true,
  "saveHistory": true,
  "maxSavedScreenshots": 30,
  "focusInputBeforePaste": true
}
```

- `holdMs` (`number`, min `20`, default `60`): How many milliseconds both `Alt` / `Command` keys must be held simultaneously to trigger capture.
- `captureMode` (`"active_window"` | `"monitor"`): Capture the active foreground window (DWM border-trimmed, DPI-aware) or the entire monitor under the cursor.
- `pasteDelayMs` (`number`, default `260`): Delay after `Ctrl+N` / `Cmd+N` before pasting the screenshot into the new conversation's composer. Increase to `400`–`500` on slower machines if paste fires before the new chat composer mounts.
- `playSound` (`boolean`, default `true`): Play a subtle system chime as soon as the screenshot is captured so the user knows they can release the keys.
- `saveHistory` (`boolean`, default `true`): Keep recent PNG files in `data/screenshots/`.
- `maxSavedScreenshots` (`number`, default `30`): Maximum PNG files retained before old ones are pruned.

### 4. Troubleshooting

- **Plugin / Sidecar status**: Direct the user to `[Quick Snap Chat](customization://quick-snap-chat)` or the **Automations** page in Antigravity App to verify `Quick Snap Hotkey Daemon` is running, and check `logs/` under the sidecar runtime directory.
- **macOS permissions**: On macOS, **Screen Recording** (录屏与系统录音) and **Accessibility** (辅助功能, required to send `Cmd+N` and `Cmd+V`) must be granted to Antigravity in **System Settings > Privacy & Security**.
- **Windows UAC elevation**: If the foreground window belongs to a process running as Administrator while Antigravity runs un-elevated, Windows UIPI still allows `CopyFromScreen` to capture the window visually; only simulated keystrokes into elevated apps are restricted (and keystrokes are sent only to Antigravity itself).
