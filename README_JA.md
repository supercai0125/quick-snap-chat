<p align="center">
  <img src="assets/logo.svg" width="88" height="88" alt="Quick Snap Chat Logo" />
</p>

<h1 align="center">Quick Snap Chat (<code>quick-snap-chat</code>)</h1>

<p align="center">
  <strong>Google Antigravity App 向けの Codex 風デュアル Alt / デュアル Command 即時ウィンドウ撮影＆新規チャット添付プラグイン</strong>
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
  <a href="README_CN.md">简体中文</a> ·
  <strong>日本語</strong> ·
  <a href="README_KO.md">한국어</a>
</p>

---

**左 `Alt` + 右 `Alt`**（Windows）または **左 `Command` + 右 `Command`**（macOS）を同時に押すだけで、アクティブウィンドウを瞬時に撮影し、**Antigravity App** を前面に表示して新規チャットを作成、スクリーンショットを入力欄へ自動貼り付けします。

---

## 🤖 ワンプロンプトで導入（AI エージェントに貼り付け）

Antigravity（または Claude Code / Codex / Cursor）に次の文を送信するだけで導入できます：

> **GitHub から Google Antigravity プラグイン `supercai0125/quick-snap-chat` をインストールしてください。**

ターミナルから 1 行でインストールすることも可能です：
- **Antigravity CLI**：`agy plugin install https://github.com/supercai0125/quick-snap-chat`
- **Windows PowerShell**：`irm https://raw.githubusercontent.com/supercai0125/quick-snap-chat/main/scripts/install.ps1 | iex`
- **macOS Terminal**：`curl -fsSL https://raw.githubusercontent.com/supercai0125/quick-snap-chat/main/scripts/install.sh | bash`

> **macOS 初回利用時の注意**：**システム設定 → プライバシーとセキュリティ** で **Antigravity** に **画面収録（Screen Recording）** と **アクセシビリティ（Accessibility）** の権限を付与してください。

---

## ✨ 主な機能

- **両側同時押しトリガー（誤操作防止・アイドル時低負荷）**
  - **Windows**：ネイティブ C# `WH_KEYBOARD_LL` グローバルフック + 専用 STA メッセージループで **左 `Alt` + 右 `Alt`** を検知（デフォルト `60ms`）。`AltGr` 合成キーや Mac 配列メカニカルキーボード（両 `Win` キー）にも対応し、`vkE8` マスクによりメニューバー誤起動を防止します。
  - **macOS**：初回起動時に `swiftc -O` でネイティブバイナリへ自動コンパイル。イベント駆動の **`CGEventTap` + `CFRunLoop`**（**待機時 CPU 0%**、メモリ約 10 MB）で **左 `Command` + 右 `Command`** を監視します。
- **高 DPI 対応・枠なしアクティブウィンドウ撮影**
  - **Windows**：`Per-Monitor DPI Awareness V2` 対応（4K / 125% / 150% / 200% スケーリング対応）。`DwmGetWindowAttribute(DWMWA_EXTENDED_FRAME_BOUNDS)` で透明な影枠を除去し、最大化ウィンドウも対象ディスプレイ内に自動クリッピングします。
  - **macOS**：最前面アプリの `CGWindowID` を特定し、`/usr/sbin/screencapture` で影なしウィンドウ撮影を実行します。
- **Antigravity 自動前面化 → 新規チャット作成 → 画像貼り付け**
  - クリップボードへのコピーと同時に効果音を鳴らし、キー離上後に **Antigravity** を前面化（macOS 14+ の `open -b` にも対応）。最前面ウィンドウを検証した上で `Ctrl/Cmd+N` → `Ctrl/Cmd+L` → `Ctrl/Cmd+V` を送信します。
- **チャットスキル連携（`/quick-snap-chat`）**
  - チャット上から任意のタイミングでウィンドウ撮影、直近スクリーンショットの読み込み、設定のホットリロード変更が可能です。

---

## ⚙️ 設定（ホットリロード対応・再起動不要）

初回起動時に自動生成されます：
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

| 項目 | デフォルト | 説明 |
| :--- | :--- | :--- |
| `holdMs` | `60` | 左右 `Alt` / `Command` 同時押しの発火時間（ミリ秒。長押しにしたい場合は `350` 等に変更） |
| `captureMode` | `"active_window"` | `"active_window"` はアクティブウィンドウ、`"monitor"` はカーソル所在ディスプレイ全体 |
| `pasteDelayMs` | `260` | 新規チャット作成後、画像を貼り付けるまでの待機時間（ミリ秒） |
| `playSound` | `true` | 撮影完了時に効果音を再生 |
| `saveHistory` | `true` | `data/screenshots/` に PNG 履歴を保存 |
| `maxSavedScreenshots` | `30` | 保持する履歴 PNG の最大件数（超過分は自動削除） |
| `allowDualWin` | `true` | Windows で Mac 配列キーボードの両 `Win` キー同時押しも許可 |

---

## 📄 License

MIT
