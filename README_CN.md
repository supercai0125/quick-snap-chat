<p align="center">
  <img src="assets/logo.svg" width="88" height="88" alt="Quick Snap Chat Logo" />
</p>

<h1 align="center">Quick Snap Chat (<code>quick-snap-chat</code>)</h1>

<p align="center">
  <strong>参考 Codex 桌面端双键快捷交互，为 Google Antigravity App 打造的全局瞬时截屏 + 自动新建对话并上传图片插件</strong>
</p>

<p align="center">
  <a href="https://github.com/biTQ-m/awesome-antigravity-plugins">
    <img src="https://img.shields.io/badge/Awesome-Antigravity%20Plugins-6366f1?logo=google&logoColor=white" alt="Mentioned in Awesome Antigravity Plugins" />
  </a>
  <img src="https://img.shields.io/badge/Platform-Windows%20%7C%20macOS-0ea5e9" alt="Platform: Windows | macOS" />
  <img src="https://img.shields.io/badge/License-MIT-22c55e" alt="License: MIT" />
</p>

<p align="center">
  <a href="README.md">English</a> ·
  <strong>简体中文</strong> ·
  <a href="README_JA.md">日本語</a> ·
  <a href="README_KO.md">한국어</a>
</p>

---

同时按下 **左 `Alt` + 右 `Alt`**（Windows）或 **左 `Command` + 右 `Command`**（macOS），即可瞬间截取当前活动窗口、自动唤醒 **Antigravity App**、新建一条对话并将截图直接粘贴到输入框中，随时输入你的提示词。

---

## 🤖 一键让 AI 帮你安装（复制发给任意 AI Agent）

直接把下面这句话发给你的 Antigravity（或 Claude Code / Codex / Cursor）：

> **帮我从 GitHub 安装 `supercai0125/quick-snap-chat` 这个 Antigravity 插件**

也可以直接在终端一行命令安装：
- **Antigravity CLI**：`agy plugin install https://github.com/supercai0125/quick-snap-chat`
- **Windows PowerShell**：`irm https://raw.githubusercontent.com/supercai0125/quick-snap-chat/main/scripts/install.ps1 | iex`
- **macOS Terminal**：`curl -fsSL https://raw.githubusercontent.com/supercai0125/quick-snap-chat/main/scripts/install.sh | bash`

> **macOS 首次使用提醒**：请在 **系统设置 → 隐私与安全性** 中为 **Antigravity** 开启 **录屏与系统录音**（Screen Recording）和 **辅助功能**（Accessibility）权限。

---

## ✨ 功能亮点

- **双键齐按即截（防误触 + 零空闲耗电）**
  - **Windows**：基于原生纯 C# `WH_KEYBOARD_LL` 底层全局键盘钩子 + 独立 STA 消息循环，同时按下 **左 `Alt` + 右 `Alt`**（默认 `60ms` 触发，轻点或长按均可），兼容 `AltGr` 合成键码与机械键盘 Mac 模式（双 `Win` 键），并自动注入 `vkE8` 掩码防止松开 `Alt` 时误激活菜单栏。
  - **macOS**：首次启动自动通过 `swiftc -O` 编译为原生低延迟二进制，基于事件驱动的 **`CGEventTap` + `CFRunLoop`**（**空闲 0% CPU**、约 10 MB 内存）监听 **左 `Command` + 右 `Command`**。
- **高分屏无边框活动窗口截图**
  - **Windows**：开启 `Per-Monitor DPI Awareness V2`（完美支持 4K / 125% / 150% / 200% 缩放），通过 `DwmGetWindowAttribute(DWMWA_EXTENDED_FRAME_BOUNDS)` 剔除 Win10/11 透明阴影边框；最大化窗口自动裁剪至当前显示器边界不串屏；桌面空白处自动回退至鼠标所在显示器全屏。
  - **macOS**：精准识别前台应用顶层 `CGWindowID`，调用原生 `/usr/sbin/screencapture` 执行无阴影窗口截图。
- **自动唤醒 Antigravity → 新建对话 → 粘贴截图至草稿框**
  - 截图写入系统剪贴板并播放轻柔提示音，松开按键后自动置顶 **Antigravity** 窗口（兼容 macOS 14+ `open -b` 唤醒），发送 `Ctrl+N` / `Cmd+N`（新建会话）→ `Ctrl+L` / `Cmd+L`（聚焦输入框）→ `Ctrl+V` / `Cmd+V`（上传截图），发送前严格校验前台窗口句柄，绝不误发到其他应用。
- **配套对话 Skill（`/quick-snap-chat`）**
  - 支持直接在对话中让 AI 按需截取当前窗口、读取最近一次快捷键截图，或热修改触发参数。

---

## ⚙️ 自定义配置（支持热更新，无需重启）

首次运行后自动生成配置文件：
- **Windows**：`%USERPROFILE%\.gemini\antigravity\sidecar_data\quick-snap-chat\hotkey_daemon\data\config.json`
- **macOS**：`~/.gemini/antigravity/sidecar_data/quick-snap-chat/hotkey_daemon/data/config.json`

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

| 字段 | 默认值 | 说明 |
| :--- | :--- | :--- |
| `holdMs` | `60` | 同时按下左右 `Alt` / `Command` 的触发毫秒数（设大如 `350` 可改为长按触发） |
| `captureMode` | `"active_window"` | `"active_window"` 截取当前活动窗口；`"monitor"` 截取鼠标所在显示器全屏 |
| `pasteDelayMs` | `260` | 新建对话后等待输入框挂载再粘贴图片的延迟毫秒数 |
| `playSound` | `true` | 截图完成瞬间播放提示音 |
| `saveHistory` | `true` | 是否在 `data/screenshots/` 保存最近截图 PNG 备份 |
| `maxSavedScreenshots` | `30` | 最多保留的历史截图数量，超出自动清理 |
| `allowDualWin` | `true` | Windows 下同时兼容机械键盘 Mac 模式的双 `Option`（映射为左右 `Win` 键） |

---

## 📁 目录结构

```text
quick-snap-chat/
├── plugin.json                         # Antigravity 插件清单 (Schema v1)
├── README.md                           # English documentation
├── README_CN.md                        # 简体中文文档
├── README_JA.md                        # 日本語ドキュメント
├── README_KO.md                        # 한국어 문서
├── LICENSE                             # MIT 开源协议
├── assets/
│   └── logo.svg                        # 插件矢量图标
├── scripts/
│   ├── install.ps1                     # Windows 一键安装脚本
│   └── install.sh                      # macOS 一键安装脚本
├── sidecars/
│   └── hotkey_daemon/
│       ├── sidecar.json                # Antigravity Sidecar 守护配置
│       ├── daemon.mjs                  # 跨平台 Node 守护与历史清理
│       ├── win_hotkey.ps1              # Windows 纯 C# WH_KEYBOARD_LL 实现
│       └── macos_hotkey.swift          # macOS Swift CGEventTap + AppKit 实现
└── skills/
    └── quick-snap-chat/
        └── SKILL.md                    # 配套对话技能
```

## 📄 License

MIT
