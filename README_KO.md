<p align="center">
  <img src="assets/logo.svg" width="88" height="88" alt="Quick Snap Chat Logo" />
</p>

<h1 align="center">Quick Snap Chat (<code>quick-snap-chat</code>)</h1>

<p align="center">
  <strong>Google Antigravity App을 위한 Codex 스타일 듀얼 Alt / 듀얼 Command 즉시 창 캡처 및 새 채팅 자동 첨부 플러그인</strong>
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
  <a href="README_JA.md">日本語</a> ·
  <strong>한국어</strong>
</p>

---

**왼쪽 `Alt` + 오른쪽 `Alt`**(Windows) 또는 **왼쪽 `Command` + 오른쪽 `Command`**(macOS)를 동시에 누르면 현재 활성 창을 즉시 캡처하고 **Antigravity App**을 전면으로 불러와 새 대화를 연 뒤 스크린샷을 입력창에 바로 붙여넣습니다.

---

## 🤖 원프롬프트 설치 (AI 에이전트에 복사해서 붙여넣기)

Antigravity(또는 Claude Code / Codex / Cursor)에 아래 문장을 보내세요:

> **GitHub에서 Google Antigravity 플러그인 `supercai0125/quick-snap-chat`을 설치해 줘.**

터미널에서 한 줄 명령으로 바로 설치할 수도 있습니다:
- **Antigravity CLI**: `agy plugin install https://github.com/supercai0125/quick-snap-chat`
- **Windows PowerShell**: `irm https://raw.githubusercontent.com/supercai0125/quick-snap-chat/main/scripts/install.ps1 | iex`
- **macOS Terminal**: `curl -fsSL https://raw.githubusercontent.com/supercai0125/quick-snap-chat/main/scripts/install.sh | bash`

> **macOS 최초 실행 안내**: **시스템 설정 → 개인정보 보호 및 보안**에서 **Antigravity**에 **화면 기록(Screen Recording)** 및 **손쉬운 사용(Accessibility)** 권한을 허용해 주세요.

---

## ✨ 주요 기능

- **양쪽 키 동시 입력 트리거 (오작동 방지 및 유휴 전력 최소화)**
  - **Windows**: 네이티브 C# `WH_KEYBOARD_LL` 전역 키보드 훅과 전용 STA 메시지 루프로 **왼쪽 `Alt` + 오른쪽 `Alt`**를 감지(기본 `60ms`)합니다. `AltGr` 합성 키코드와 Mac 배열 기계식 키보드(양쪽 `Win` 키)를 지원하며 `vkE8` 마스킹으로 메뉴바 오작동을 방지합니다.
  - **macOS**: 첫 실행 시 `swiftc -O`로 네이티브 바이너리를 자동 컴파일하며, 이벤트 기반 **`CGEventTap` + `CFRunLoop`**(**유휴 CPU 0%**, 메모리 약 10 MB)로 **왼쪽 `Command` + 오른쪽 `Command`**를 감지합니다.
- **고해상도(HiDPI) 테두리 없는 활성 창 캡처**
  - **Windows**: `Per-Monitor DPI Awareness V2`(4K / 125% / 150% / 200% 배율) 지원, `DwmGetWindowAttribute(DWMWA_EXTENDED_FRAME_BOUNDS)`로 그림자 테두리를 제거하며 최대화 창은 현재 모니터 영역으로 자동 자릅니다.
  - **macOS**: 전면 앱의 최상위 `CGWindowID`를 식별해 `/usr/sbin/screencapture`로 그림자 없이 깔끔하게 캡처합니다.
- **Antigravity 자동 활성화 → 새 대화 생성 → 스크린샷 붙여넣기**
  - 클립보드 복사 및 알림음 재생 후 키를 떼면 **Antigravity**를 전면으로 전환(macOS 14+ `open -b` 지원)하고, 전면 창을 검증한 뒤 `Ctrl/Cmd+N` → `Ctrl/Cmd+L` → `Ctrl/Cmd+V`를 순서대로 전송합니다.
- **전용 대화 스킬 (`/quick-snap-chat`)**
  - 대화창에서 바로 현재 창 캡처, 최근 단축키 스크린샷 확인, 설정 핫 리로드 변경을 요청할 수 있습니다.

---

## ⚙️ 설정 (핫 리로드 지원, 재시작 불필요)

첫 실행 시 자동 생성됩니다:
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

| 항목 | 기본값 | 설명 |
| :--- | :--- | :--- |
| `holdMs` | `60` | 양쪽 `Alt` / `Command` 동시 유지 시간(ms). 길게 누르기로 바꾸려면 `350` 등으로 조정 |
| `captureMode` | `"active_window"` | `"active_window"`는 현재 활성 창, `"monitor"`는 커서가 위치한 모니터 전체 캡처 |
| `pasteDelayMs` | `260` | 새 대화 생성 후 이미지를 붙여넣기까지의 대기 시간(ms) |
| `playSound` | `true` | 캡처 완료 시 알림음 재생 |
| `saveHistory` | `true` | `data/screenshots/`에 PNG 백업 저장 여부 |
| `maxSavedScreenshots` | `30` | 보관할 최대 히스토리 PNG 개수(초과 시 오래된 파일 자동 삭제) |
| `allowDualWin` | `true` | Windows에서 Mac 배열 키보드의 양쪽 `Win` 키 동시 입력 허용 |

---

## 📄 License

MIT
