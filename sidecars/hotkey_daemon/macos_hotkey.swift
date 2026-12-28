import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

struct DaemonConfig: Decodable {
    var holdMs: Int?
    var captureMode: String?
    var pasteDelayMs: Int?
    var playSound: Bool?
    var saveHistory: Bool?
    var focusInputBeforePaste: Bool?
}

struct EffectiveConfig {
    var holdMs: Int = 60
    var captureMode: String = "active_window"
    var pasteDelayMs: Int = 260
    var playSound: Bool = true
    var saveHistory: Bool = true
    var focusInputBeforePaste: Bool = true
}

let args = CommandLine.arguments
let configPath = args.count > 1 ? args[1] : ""
let screenshotsDir = args.count > 2 ? args[2] : (NSTemporaryDirectory() as NSString).appendingPathComponent("quick-snap-chat")
let captureNow = args.contains("--capture-now")
let triggerChat = args.contains("--trigger-chat")

func loadConfig() -> EffectiveConfig {
    var eff = EffectiveConfig()
    guard !configPath.isEmpty,
          let data = try? Data(contentsOf: URL(fileURLWithPath: configPath)),
          let raw = try? JSONDecoder().decode(DaemonConfig.self, from: data) else {
        return eff
    }
    if let h = raw.holdMs { eff.holdMs = max(120, h) }
    if let m = raw.captureMode, !m.isEmpty { eff.captureMode = m }
    if let p = raw.pasteDelayMs { eff.pasteDelayMs = max(100, p) }
    if let s = raw.playSound { eff.playSound = s }
    if let sh = raw.saveHistory { eff.saveHistory = sh }
    if let f = raw.focusInputBeforePaste { eff.focusInputBeforePaste = f }
    return eff
}

// macOS Virtual Keycodes
let kVK_LeftOption: CGKeyCode = 58   // 0x3A
let kVK_RightOption: CGKeyCode = 61  // 0x3D
let kVK_ANSI_N: CGKeyCode = 45       // 0x2D
let kVK_ANSI_L: CGKeyCode = 37       // 0x25
let kVK_ANSI_V: CGKeyCode = 9        // 0x09

func isKeyDown(_ key: CGKeyCode) -> Bool {
    return CGEventSource.keyState(.combinedSessionState, key: key)
}

func hasDisqualifyingModifiers() -> Bool {
    let flags = CGEventSource.flagsState(.combinedSessionState)
    let forbidden: CGEventFlags = [.maskCommand, .maskControl, .maskShift]
    if !flags.intersection(forbidden).isEmpty {
        return true
    }
    // Check common keys (Tab=48, Space=49, Escape=53, Return=36)
    for vk: CGKeyCode in [36, 48, 49, 53] {
        if isKeyDown(vk) { return true }
    }
    return false
}

func frontmostWindowInfo() -> (windowID: CGWindowID?, ownerName: String) {
    let frontApp = NSWorkspace.shared.frontmostApplication
    let targetPid = frontApp?.processIdentifier ?? -1
    let owner = frontApp?.localizedName ?? ""

    guard let infoList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
        return (nil, owner)
    }

    for entry in infoList {
        guard let layer = entry[kCGWindowLayer as String] as? Int, layer == 0 else { continue }
        if targetPid > 0, let pid = entry[kCGWindowOwnerPID as String] as? pid_t, pid != targetPid {
            continue
        }
        if let bounds = entry[kCGWindowBounds as String] as? [String: CGFloat],
           let w = bounds["Width"], let h = bounds["Height"],
           w > 40 && h > 40,
           let winNum = entry[kCGWindowNumber as String] as? UInt32 {
            return (winNum, owner)
        }
    }
    return (nil, owner)
}

func captureScreen(cfg: EffectiveConfig) -> (savedPath: String, ownerName: String, ok: Bool) {
    try? FileManager.default.createDirectory(atPath: screenshotsDir, withIntermediateDirectories: true)
    let formatter = DateFormatter()
    formatter.dateFormat = "yyyyMMdd-HHmmss-SSS"
    let filePath = (screenshotsDir as NSString).appendingPathComponent("snap-\(formatter.string(from: Date())).png")

    let winInfo = frontmostWindowInfo()
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")

    if cfg.captureMode != "monitor", let wid = winInfo.windowID {
        proc.arguments = ["-l", "\(wid)", "-o", "-x", filePath]
    } else {
        proc.arguments = ["-m", "-x", filePath]
    }

    do {
        try proc.run()
        proc.waitUntilExit()
    } catch {
        fputs("screencapture launch failed: \(error)\n", stderr)
        return ("", winInfo.ownerName, false)
    }

    // Fallback to main display if window-ID capture failed (e.g. Screen Recording permission edge case)
    if !FileManager.default.fileExists(atPath: filePath) {
        let fallback = Process()
        fallback.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        fallback.arguments = ["-m", "-x", filePath]
        try? fallback.run()
        fallback.waitUntilExit()
    }

    guard let imgData = try? Data(contentsOf: URL(fileURLWithPath: filePath)) else {
        fputs("Failed to read captured screenshot; grant Screen Recording permission in macOS System Settings > Privacy & Security.\n", stderr)
        return ("", winInfo.ownerName, false)
    }

    let pb = NSPasteboard.general
    pb.clearContents()
    pb.setData(imgData, forType: .png)

    if !cfg.saveHistory && !captureNow {
        try? FileManager.default.removeItem(atPath: filePath)
        return ("(clipboard-only)", winInfo.ownerName, true)
    }
    return (filePath, winInfo.ownerName, true)
}

func postCommandShortcut(_ keyCode: CGKeyCode) {
    guard let src = CGEventSource(stateID: .hidSystemState),
          let down = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: true),
          let up = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: false) else {
        return
    }
    down.flags = .maskCommand
    up.flags = .maskCommand
    down.post(tap: .cghidEventTap)
    usleep(20_000)
    up.post(tap: .cghidEventTap)
}

func findAntigravityApp() -> NSRunningApplication? {
    for app in NSWorkspace.shared.runningApplications {
        let name = app.localizedName?.lowercased() ?? ""
        let bundle = app.bundleIdentifier?.lowercased() ?? ""
        if name == "antigravity" || name == "google antigravity" || bundle.contains("antigravity") {
            return app
        }
    }
    return nil
}

func sendToNewAntigravityChat(cfg: EffectiveConfig) -> Bool {
    guard AXIsProcessTrusted() else {
        fputs("macOS Accessibility permission required to send Cmd+N / Cmd+V. Screenshot is in clipboard.\n", stderr)
        return false
    }

    guard let agyApp = findAntigravityApp() else {
        fputs("Antigravity app is not running; screenshot remains in clipboard.\n", stderr)
        return false
    }

    agyApp.activate(options: [.activateIgnoringOtherApps])

    let deadline = Date().addingTimeInterval(1.0)
    while Date() < deadline {
        if NSWorkspace.shared.frontmostApplication?.processIdentifier == agyApp.processIdentifier {
            break
        }
        usleep(25_000)
    }

    guard NSWorkspace.shared.frontmostApplication?.processIdentifier == agyApp.processIdentifier else {
        fputs("Could not bring Antigravity to front; screenshot remains in clipboard.\n", stderr)
        return false
    }

    usleep(130_000)
    postCommandShortcut(kVK_ANSI_N) // Cmd+N -> New conversation
    usleep(UInt32(cfg.pasteDelayMs * 1000))

    guard NSWorkspace.shared.frontmostApplication?.processIdentifier == agyApp.processIdentifier else {
        return false
    }

    if cfg.focusInputBeforePaste {
        postCommandShortcut(kVK_ANSI_L) // Cmd+L -> Focus message box
        usleep(80_000)
    }

    postCommandShortcut(kVK_ANSI_V) // Cmd+V -> Paste screenshot
    return true
}

setbuf(stdout, nil)

if captureNow {
    let cfg = loadConfig()
    let res = captureScreen(cfg: cfg)
    if res.ok && triggerChat {
        _ = sendToNewAntigravityChat(cfg: cfg)
    }
    print("{\"savedPath\":\"\(res.savedPath)\",\"window\":\"\(res.ownerName)\",\"ok\":\(res.ok)}")
    exit(res.ok ? 0 : 1)
}

print("READY: macOS Left-Option + Right-Option listener active.")

enum HoldState {
    case idle
    case holding(Date)
    case waitRelease
}

var state: HoldState = .idle

while true {
    usleep(25_000) // 25ms poll
    let lOpt = isKeyDown(kVK_LeftOption)
    let rOpt = isKeyDown(kVK_RightOption)

    switch state {
    case .idle:
        if lOpt && rOpt {
            if hasDisqualifyingModifiers() {
                state = .waitRelease
            } else {
                state = .holding(Date())
            }
        }

    case .holding(let start):
        if !(lOpt && rOpt) {
            state = .idle
            continue
        }
        if hasDisqualifyingModifiers() {
            state = .waitRelease
            continue
        }

        let cfg = loadConfig()
        let elapsedMs = Int(Date().timeIntervalSince(start) * 1000.0)
        if elapsedMs >= cfg.holdMs {
            let cap = captureScreen(cfg: cfg)
            if cap.ok {
                if cfg.playSound {
                    NSSound(named: NSSound.Name("Tink"))?.play()
                }
                print("CAPTURED: app=\"\(cap.ownerName)\" file=\"\(cap.savedPath)\"")

                let waitLimit = Date().addingTimeInterval(4.0)
                while Date() < waitLimit {
                    if !isKeyDown(kVK_LeftOption) && !isKeyDown(kVK_RightOption) {
                        break
                    }
                    usleep(20_000)
                }
                usleep(60_000)

                if sendToNewAntigravityChat(cfg: cfg) {
                    print("PASTED: Opened new Antigravity chat and attached screenshot.")
                }
            }
            state = .waitRelease
        }

    case .waitRelease:
        if !lOpt && !rOpt {
            usleep(120_000)
            state = .idle
        }
    }
}
