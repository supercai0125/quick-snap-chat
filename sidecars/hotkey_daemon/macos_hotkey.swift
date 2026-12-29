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
    var debugModifiers: Bool?
}

struct EffectiveConfig {
    var holdMs: Int = 60
    var captureMode: String = "active_window"
    var pasteDelayMs: Int = 260
    var playSound: Bool = true
    var saveHistory: Bool = true
    var focusInputBeforePaste: Bool = true
    var debugModifiers: Bool = false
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
    if let h = raw.holdMs { eff.holdMs = max(20, h) }
    if let m = raw.captureMode, !m.isEmpty { eff.captureMode = m }
    if let p = raw.pasteDelayMs { eff.pasteDelayMs = max(100, p) }
    if let s = raw.playSound { eff.playSound = s }
    if let sh = raw.saveHistory { eff.saveHistory = sh }
    if let f = raw.focusInputBeforePaste { eff.focusInputBeforePaste = f }
    if let d = raw.debugModifiers { eff.debugModifiers = d }
    return eff
}

// macOS Virtual Keycodes & device-dependent Command masks (IOKit/hidsystem/IOLLEvent.h)
let kVK_LeftCommand: CGKeyCode = 55  // 0x37
let kVK_RightCommand: CGKeyCode = 54 // 0x36
let kNX_DeviceLCmdMask: UInt64 = 0x00000008
let kNX_DeviceRCmdMask: UInt64 = 0x00000010
let kVK_ANSI_N: CGKeyCode = 45       // 0x2D
let kVK_ANSI_L: CGKeyCode = 37       // 0x25
let kVK_ANSI_V: CGKeyCode = 9        // 0x09

func isKeyDown(_ key: CGKeyCode) -> Bool {
    return CGEventSource.keyState(.hidSystemState, key: key)
        || CGEventSource.keyState(.combinedSessionState, key: key)
}

func commandKeysDown() -> (left: Bool, right: Bool) {
    let flags = CGEventSource.flagsState(.hidSystemState).rawValue
        | CGEventSource.flagsState(.combinedSessionState).rawValue
    let left = isKeyDown(kVK_LeftCommand) || ((flags & kNX_DeviceLCmdMask) != 0)
    let right = isKeyDown(kVK_RightCommand) || ((flags & kNX_DeviceRCmdMask) != 0)
    return (left, right)
}

func hasDisqualifyingModifiers() -> Bool {
    let flags = CGEventSource.flagsState(.combinedSessionState)
    let forbidden: CGEventFlags = [.maskAlternate, .maskControl, .maskShift]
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
        guard app.activationPolicy == .regular else { continue }
        let name = app.localizedName?.lowercased() ?? ""
        let bundle = app.bundleIdentifier?.lowercased() ?? ""
        if name == "antigravity" || name == "google antigravity" || bundle.contains("antigravity") {
            return app
        }
    }
    return nil
}

func isFrontmostPid(_ pid: pid_t) -> Bool {
    RunLoop.current.run(until: Date().addingTimeInterval(0.01))
    if NSWorkspace.shared.frontmostApplication?.processIdentifier == pid {
        return true
    }
    if let infoList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] {
        for entry in infoList {
            guard let layer = entry[kCGWindowLayer as String] as? Int, layer == 0,
                  let bounds = entry[kCGWindowBounds as String] as? [String: CGFloat],
                  let w = bounds["Width"], let h = bounds["Height"], w > 40 && h > 40,
                  let ownerPid = entry[kCGWindowOwnerPID as String] as? pid_t else { continue }
            return ownerPid == pid
        }
    }
    return false
}

func activateAppReliably(_ app: NSRunningApplication) {
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    if let bundleId = app.bundleIdentifier, !bundleId.isEmpty {
        proc.arguments = ["-b", bundleId]
    } else if let url = app.bundleURL {
        proc.arguments = [url.path]
    } else {
        proc.arguments = ["-a", app.localizedName ?? "Antigravity"]
    }
    try? proc.run()
    proc.waitUntilExit()
    app.activate()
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

    activateAppReliably(agyApp)

    let deadline = Date().addingTimeInterval(2.0)
    while Date() < deadline {
        if isFrontmostPid(agyApp.processIdentifier) {
            break
        }
        usleep(25_000)
    }

    guard isFrontmostPid(agyApp.processIdentifier) else {
        fputs("Could not bring Antigravity to front; screenshot remains in clipboard.\n", stderr)
        return false
    }

    usleep(130_000)
    postCommandShortcut(kVK_ANSI_N) // Cmd+N -> New conversation
    usleep(UInt32(cfg.pasteDelayMs * 1000))

    guard isFrontmostPid(agyApp.processIdentifier) else {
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

enum HoldState {
    case idle
    case holding
    case waitRelease
}

var state: HoldState = .idle
var pendingTrigger: DispatchWorkItem?
var eventTapRef: CFMachPort?
let captureQueue = DispatchQueue(label: "quick-snap-chat.capture")

func triggerCaptureAndPaste(cfg: EffectiveConfig) {
    captureQueue.async {
        let cap = captureScreen(cfg: cfg)
        guard cap.ok else { return }
        if cfg.playSound {
            DispatchQueue.main.async {
                NSSound(named: NSSound.Name("Tink"))?.play()
            }
        }
        print("CAPTURED: app=\"\(cap.ownerName)\" file=\"\(cap.savedPath)\"")

        let waitLimit = Date().addingTimeInterval(4.0)
        while Date() < waitLimit {
            let (lStill, rStill) = commandKeysDown()
            if !lStill && !rStill {
                break
            }
            usleep(20_000)
        }
        usleep(60_000)

        if sendToNewAntigravityChat(cfg: cfg) {
            print("PASTED: Opened new Antigravity chat and attached screenshot.")
        }
    }
}

func handleEvent(type: CGEventType, event: CGEvent) {
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        if let tap = eventTapRef {
            CGEvent.tapEnable(tap: tap, enable: true)
        }
        return
    }

    if type == .keyDown {
        if state == .holding {
            pendingTrigger?.cancel()
            pendingTrigger = nil
            state = .waitRelease
        }
        return
    }

    guard type == .flagsChanged else { return }

    let rawFlags = event.flags.rawValue
    let lCmd = ((rawFlags & kNX_DeviceLCmdMask) != 0) || CGEventSource.keyState(.hidSystemState, key: kVK_LeftCommand)
    let rCmd = ((rawFlags & kNX_DeviceRCmdMask) != 0) || CGEventSource.keyState(.hidSystemState, key: kVK_RightCommand)
    let forbidden: CGEventFlags = [.maskAlternate, .maskControl, .maskShift]
    let disqualified = !event.flags.intersection(forbidden).isEmpty

    switch state {
    case .idle:
        if lCmd && rCmd {
            if disqualified {
                state = .waitRelease
                return
            }
            let cfg = loadConfig()
            state = .holding
            let item = DispatchWorkItem {
                guard state == .holding else { return }
                let (lNow, rNow) = commandKeysDown()
                if lNow && rNow && !hasDisqualifyingModifiers() {
                    state = .waitRelease
                    pendingTrigger = nil
                    triggerCaptureAndPaste(cfg: cfg)
                } else {
                    state = (lNow || rNow) ? .waitRelease : .idle
                    pendingTrigger = nil
                }
            }
            pendingTrigger = item
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(cfg.holdMs), execute: item)
        }

    case .holding:
        if !(lCmd && rCmd) || disqualified {
            pendingTrigger?.cancel()
            pendingTrigger = nil
            state = (!lCmd && !rCmd) ? .idle : .waitRelease
        }

    case .waitRelease:
        if !lCmd && !rCmd {
            state = .idle
        }
    }
}

let eventMask = (CGEventMask(1) << CGEventType.flagsChanged.rawValue)
    | (CGEventMask(1) << CGEventType.keyDown.rawValue)

guard let tap = CGEvent.tapCreate(
    tap: .cgSessionEventTap,
    place: .headInsertEventTap,
    options: .listenOnly,
    eventsOfInterest: eventMask,
    callback: { _, type, event, _ in
        handleEvent(type: type, event: event)
        return Unmanaged.passUnretained(event)
    },
    userInfo: nil
) else {
    fputs("Failed to create CGEventTap; grant Accessibility & Input Monitoring permissions to Antigravity.\n", stderr)
    exit(1)
}

eventTapRef = tap
let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
CGEvent.tapEnable(tap: tap, enable: true)

print("READY: macOS Left-Command + Right-Command event-tap active. (ax=\(AXIsProcessTrusted()), listen=\(CGPreflightListenEventAccess()), screen=\(CGPreflightScreenCaptureAccess()))")

CFRunLoopRun()
