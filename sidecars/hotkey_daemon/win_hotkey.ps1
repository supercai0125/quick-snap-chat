param(
    [string]$ConfigPath = "",
    [string]$ScreenshotsDir = "",
    [switch]$CaptureNow,
    [ValidateSet("active_window", "monitor", "")]
    [string]$ModeOverride = "",
    [switch]$TriggerChat
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$csharpSource = @"
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Media;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Forms;

public class SnapRuntimeConfig
{
    public int HoldMs = 60;
    public string CaptureMode = "active_window";
    public int PasteDelayMs = 260;
    public bool PlaySound = true;
    public bool SaveHistory = true;
    public bool FocusInputBeforePaste = true;
    public bool AllowDualWin = true;
    public bool DebugModifiers = false;
}

public class CaptureResult
{
    public bool Success;
    public bool ClipOk;
    public string SavedPath = "";
    public string Bounds = "";
    public string Title = "";
}

public static class QuickSnapWin32
{
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT
    {
        public int Left;
        public int Top;
        public int Right;
        public int Bottom;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct POINT
    {
        public int X;
        public int Y;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Auto)]
    public struct MONITORINFO
    {
        public int cbSize;
        public RECT rcMonitor;
        public RECT rcWork;
        public uint dwFlags;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct INPUT
    {
        public uint type;
        public InputUnion U;
    }

    [StructLayout(LayoutKind.Explicit)]
    public struct InputUnion
    {
        [FieldOffset(0)] public MOUSEINPUT mi;
        [FieldOffset(0)] public KEYBDINPUT ki;
        [FieldOffset(0)] public HARDWAREINPUT hi;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct MOUSEINPUT
    {
        public int dx;
        public int dy;
        public uint mouseData;
        public uint dwFlags;
        public uint time;
        public IntPtr dwExtraInfo;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct KEYBDINPUT
    {
        public ushort wVk;
        public ushort wScan;
        public uint dwFlags;
        public uint time;
        public IntPtr dwExtraInfo;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct HARDWAREINPUT
    {
        public uint uMsg;
        public ushort wParamL;
        public ushort wParamH;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct KBDLLHOOKSTRUCT
    {
        public uint vkCode;
        public uint scanCode;
        public uint flags;
        public uint time;
        public IntPtr dwExtraInfo;
    }

    public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);
    private delegate IntPtr LowLevelKeyboardProc(int nCode, IntPtr wParam, IntPtr lParam);

    private const int WH_KEYBOARD_LL = 13;
    private const int WM_KEYDOWN = 0x0100;
    private const int WM_KEYUP = 0x0101;
    private const int WM_SYSKEYDOWN = 0x0104;
    private const int WM_SYSKEYUP = 0x0105;
    private const uint LLKHF_EXTENDED = 0x01;
    private const uint LLKHF_INJECTED = 0x10;

    private const uint INPUT_KEYBOARD = 1;
    private const uint KEYEVENTF_KEYUP = 0x0002;
    private const int DWMWA_EXTENDED_FRAME_BOUNDS = 9;
    private const uint MONITOR_DEFAULTTONEAREST = 2;
    private const int SW_RESTORE = 9;

    public const int VK_MENU = 0x12;
    public const int VK_LMENU = 0xA4;
    public const int VK_RMENU = 0xA5;
    public const int VK_CONTROL = 0x11;
    public const int VK_LCONTROL = 0xA2;
    public const int VK_RCONTROL = 0xA3;
    public const int VK_SHIFT = 0x10;
    public const int VK_LSHIFT = 0xA0;
    public const int VK_RSHIFT = 0xA1;
    public const int VK_LWIN = 0x5B;
    public const int VK_RWIN = 0x5C;
    public const ushort VK_MENU_MASK = 0xE8;

    [DllImport("user32.dll")]
    private static extern bool SetProcessDpiAwarenessContext(IntPtr dpiContext);

    [DllImport("user32.dll")]
    private static extern bool SetProcessDPIAware();

    [DllImport("user32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    private static extern IntPtr SetWindowsHookEx(int idHook, LowLevelKeyboardProc lpfn, IntPtr hMod, uint dwThreadId);

    [DllImport("user32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    private static extern bool UnhookWindowsHookEx(IntPtr hhk);

    [DllImport("user32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    private static extern IntPtr CallNextHookEx(IntPtr hhk, int nCode, IntPtr wParam, IntPtr lParam);

    [DllImport("kernel32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    private static extern IntPtr GetModuleHandle(string lpModuleName);

    [DllImport("user32.dll")]
    public static extern short GetAsyncKeyState(int vKey);

    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    private static extern IntPtr GetDesktopWindow();

    [DllImport("user32.dll")]
    private static extern IntPtr GetShellWindow();

    [DllImport("user32.dll")]
    public static extern bool IsWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern bool IsWindowVisible(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern bool IsIconic(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern bool IsZoomed(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

    [DllImport("dwmapi.dll")]
    private static extern int DwmGetWindowAttribute(IntPtr hwnd, int dwAttribute, out RECT pvAttribute, int cbAttribute);

    [DllImport("user32.dll")]
    private static extern bool GetCursorPos(out POINT lpPoint);

    [DllImport("user32.dll")]
    private static extern IntPtr MonitorFromWindow(IntPtr hwnd, uint dwFlags);

    [DllImport("user32.dll")]
    private static extern IntPtr MonitorFromPoint(POINT pt, uint dwFlags);

    [DllImport("user32.dll", CharSet = CharSet.Auto)]
    private static extern bool GetMonitorInfo(IntPtr hMonitor, ref MONITORINFO lpmi);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern int GetWindowText(IntPtr hWnd, StringBuilder lpString, int nMaxCount);

    [DllImport("user32.dll")]
    private static extern int GetWindowTextLength(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

    [DllImport("kernel32.dll")]
    private static extern uint GetCurrentThreadId();

    [DllImport("user32.dll")]
    private static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);

    [DllImport("user32.dll")]
    private static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

    [DllImport("user32.dll")]
    private static extern bool BringWindowToTop(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern bool SetForegroundWindow(IntPtr hWnd);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern uint SendInput(uint nInputs, INPUT[] pInputs, int cbSize);

    public static string ConfigFilePath = "";
    public static string ScreenshotsFolder = "";

    private static SnapRuntimeConfig _cachedConfig = new SnapRuntimeConfig();
    private static DateTime _lastConfigLoadUtc = DateTime.MinValue;

    public static void InitDpiAwareness()
    {
        try
        {
            if (!SetProcessDpiAwarenessContext(new IntPtr(-4)))
            {
                SetProcessDPIAware();
            }
        }
        catch
        {
            try { SetProcessDPIAware(); } catch { }
        }
    }

    private static void LogInfo(string msg)
    {
        Console.WriteLine(msg);
        Console.Out.Flush();
    }

    private static void LogErr(string msg)
    {
        Console.Error.WriteLine(msg);
        Console.Error.Flush();
    }

    public static SnapRuntimeConfig LoadConfig(bool force)
    {
        if (!force && (DateTime.UtcNow - _lastConfigLoadUtc).TotalMilliseconds < 1500)
        {
            return _cachedConfig;
        }
        _lastConfigLoadUtc = DateTime.UtcNow;

        var cfg = new SnapRuntimeConfig();
        try
        {
            if (!string.IsNullOrEmpty(ConfigFilePath) && File.Exists(ConfigFilePath))
            {
                string json = File.ReadAllText(ConfigFilePath, Encoding.UTF8);
                int iv;
                bool bv;
                string sv;
                if (TryParseJsonInt(json, "holdMs", out iv)) cfg.HoldMs = Math.Max(25, iv);
                if (TryParseJsonString(json, "captureMode", out sv) && !string.IsNullOrEmpty(sv)) cfg.CaptureMode = sv;
                if (TryParseJsonInt(json, "pasteDelayMs", out iv)) cfg.PasteDelayMs = Math.Max(100, iv);
                if (TryParseJsonBool(json, "playSound", out bv)) cfg.PlaySound = bv;
                if (TryParseJsonBool(json, "saveHistory", out bv)) cfg.SaveHistory = bv;
                if (TryParseJsonBool(json, "focusInputBeforePaste", out bv)) cfg.FocusInputBeforePaste = bv;
                if (TryParseJsonBool(json, "allowDualWin", out bv)) cfg.AllowDualWin = bv;
                if (TryParseJsonBool(json, "debugModifiers", out bv)) cfg.DebugModifiers = bv;
            }
        }
        catch (Exception ex)
        {
            LogErr("Config parse warning: " + ex.Message);
        }

        _cachedConfig = cfg;
        return cfg;
    }

    private static bool TryParseJsonInt(string json, string key, out int val)
    {
        val = 0;
        var m = Regex.Match(json, "\"" + Regex.Escape(key) + "\"\\s*:\\s*(-?\\d+)");
        return m.Success && int.TryParse(m.Groups[1].Value, out val);
    }

    private static bool TryParseJsonBool(string json, string key, out bool val)
    {
        val = false;
        var m = Regex.Match(json, "\"" + Regex.Escape(key) + "\"\\s*:\\s*(true|false)", RegexOptions.IgnoreCase);
        return m.Success && bool.TryParse(m.Groups[1].Value, out val);
    }

    private static bool TryParseJsonString(string json, string key, out string val)
    {
        val = "";
        var m = Regex.Match(json, "\"" + Regex.Escape(key) + "\"\\s*:\\s*\"([^\"]*)\"");
        if (!m.Success) return false;
        val = m.Groups[1].Value;
        return true;
    }

    public static bool IsKeyDownAsync(int vKey)
    {
        return (GetAsyncKeyState(vKey) & 0x8000) != 0;
    }

    public static string GetWindowTitle(IntPtr hWnd)
    {
        if (hWnd == IntPtr.Zero) return "";
        int len = GetWindowTextLength(hWnd);
        if (len <= 0) return "";
        var sb = new StringBuilder(len + 2);
        GetWindowText(hWnd, sb, sb.Capacity);
        return sb.ToString();
    }

    public static Rectangle GetActiveCaptureBounds(IntPtr targetHwnd, bool monitorOnly)
    {
        if (!monitorOnly && targetHwnd != IntPtr.Zero && IsWindow(targetHwnd) && IsWindowVisible(targetHwnd)
            && targetHwnd != GetDesktopWindow() && targetHwnd != GetShellWindow() && !IsIconic(targetHwnd))
        {
            RECT rect;
            int hr = DwmGetWindowAttribute(targetHwnd, DWMWA_EXTENDED_FRAME_BOUNDS, out rect, Marshal.SizeOf(typeof(RECT)));
            if (hr != 0)
            {
                GetWindowRect(targetHwnd, out rect);
            }

            if (IsZoomed(targetHwnd))
            {
                IntPtr hMon = MonitorFromWindow(targetHwnd, MONITOR_DEFAULTTONEAREST);
                if (hMon != IntPtr.Zero)
                {
                    MONITORINFO mi = new MONITORINFO();
                    mi.cbSize = Marshal.SizeOf(typeof(MONITORINFO));
                    if (GetMonitorInfo(hMon, ref mi))
                    {
                        rect.Left = Math.Max(rect.Left, mi.rcMonitor.Left);
                        rect.Top = Math.Max(rect.Top, mi.rcMonitor.Top);
                        rect.Right = Math.Min(rect.Right, mi.rcMonitor.Right);
                        rect.Bottom = Math.Min(rect.Bottom, mi.rcMonitor.Bottom);
                    }
                }
            }

            int w = rect.Right - rect.Left;
            int h = rect.Bottom - rect.Top;
            if (w > 24 && h > 24)
            {
                return new Rectangle(rect.Left, rect.Top, w, h);
            }
        }

        POINT pt;
        GetCursorPos(out pt);
        IntPtr mon = MonitorFromPoint(pt, MONITOR_DEFAULTTONEAREST);
        if (mon != IntPtr.Zero)
        {
            MONITORINFO mi = new MONITORINFO();
            mi.cbSize = Marshal.SizeOf(typeof(MONITORINFO));
            if (GetMonitorInfo(mon, ref mi))
            {
                int mw = mi.rcMonitor.Right - mi.rcMonitor.Left;
                int mh = mi.rcMonitor.Bottom - mi.rcMonitor.Top;
                if (mw > 0 && mh > 0)
                {
                    return new Rectangle(mi.rcMonitor.Left, mi.rcMonitor.Top, mw, mh);
                }
            }
        }

        return Screen.PrimaryScreen.Bounds;
    }

    public static CaptureResult CaptureTargetToClipboard(IntPtr targetHwnd, SnapRuntimeConfig cfg, bool forceSave)
    {
        var result = new CaptureResult();
        bool monitorOnly = string.Equals(cfg.CaptureMode, "monitor", StringComparison.OrdinalIgnoreCase);
        result.Title = GetWindowTitle(targetHwnd);
        Rectangle bounds = GetActiveCaptureBounds(targetHwnd, monitorOnly);
        result.Bounds = string.Format("{0}x{1}@({2},{3})", bounds.Width, bounds.Height, bounds.Left, bounds.Top);

        using (Bitmap bmp = new Bitmap(bounds.Width, bounds.Height, PixelFormat.Format32bppArgb))
        {
            using (Graphics g = Graphics.FromImage(bmp))
            {
                g.CopyFromScreen(bounds.Left, bounds.Top, 0, 0, bounds.Size, CopyPixelOperation.SourceCopy);
            }

            for (int i = 0; i < 5; i++)
            {
                try
                {
                    Clipboard.SetImage(bmp);
                    result.ClipOk = true;
                    break;
                }
                catch
                {
                    Thread.Sleep(35);
                }
            }

            if (!string.IsNullOrEmpty(ScreenshotsFolder) && (cfg.SaveHistory || forceSave))
            {
                Directory.CreateDirectory(ScreenshotsFolder);
                string fileName = "snap-" + DateTime.Now.ToString("yyyyMMdd-HHmmss-fff") + ".png";
                string fullPath = Path.Combine(ScreenshotsFolder, fileName);
                bmp.Save(fullPath, ImageFormat.Png);
                result.SavedPath = fullPath;
            }
        }

        result.Success = true;
        return result;
    }

    public static void SendMenuMaskKey()
    {
        INPUT[] inputs = new INPUT[2];
        inputs[0].type = INPUT_KEYBOARD;
        inputs[0].U.ki.wVk = VK_MENU_MASK;
        inputs[1].type = INPUT_KEYBOARD;
        inputs[1].U.ki.wVk = VK_MENU_MASK;
        inputs[1].U.ki.dwFlags = KEYEVENTF_KEYUP;
        SendInput((uint)inputs.Length, inputs, Marshal.SizeOf(typeof(INPUT)));
    }

    public static void SendCtrlShortcut(ushort keyVk)
    {
        INPUT[] inputs = new INPUT[4];
        inputs[0].type = INPUT_KEYBOARD;
        inputs[0].U.ki.wVk = (ushort)VK_LCONTROL;

        inputs[1].type = INPUT_KEYBOARD;
        inputs[1].U.ki.wVk = keyVk;

        inputs[2].type = INPUT_KEYBOARD;
        inputs[2].U.ki.wVk = keyVk;
        inputs[2].U.ki.dwFlags = KEYEVENTF_KEYUP;

        inputs[3].type = INPUT_KEYBOARD;
        inputs[3].U.ki.wVk = (ushort)VK_LCONTROL;
        inputs[3].U.ki.dwFlags = KEYEVENTF_KEYUP;

        SendInput((uint)inputs.Length, inputs, Marshal.SizeOf(typeof(INPUT)));
    }

    public static IntPtr FindAntigravityWindow()
    {
        var agyPids = new HashSet<uint>();
        foreach (var proc in Process.GetProcessesByName("Antigravity"))
        {
            try { agyPids.Add((uint)proc.Id); } catch { }
            proc.Dispose();
        }
        if (agyPids.Count == 0) return IntPtr.Zero;

        IntPtr found = IntPtr.Zero;
        EnumWindows((hWnd, lParam) =>
        {
            if (!IsWindowVisible(hWnd)) return true;
            uint pid;
            GetWindowThreadProcessId(hWnd, out pid);
            if (!agyPids.Contains(pid)) return true;

            int titleLen = GetWindowTextLength(hWnd);
            if (titleLen <= 0) return true;

            RECT r;
            if (GetWindowRect(hWnd, out r))
            {
                if ((r.Right - r.Left) < 200 || (r.Bottom - r.Top) < 150) return true;
            }

            found = hWnd;
            return false;
        }, IntPtr.Zero);

        return found;
    }

    public static bool FocusWindow(IntPtr targetHwnd, int timeoutMs)
    {
        if (targetHwnd == IntPtr.Zero || !IsWindow(targetHwnd)) return false;

        if (IsIconic(targetHwnd))
        {
            ShowWindow(targetHwnd, SW_RESTORE);
            Thread.Sleep(140);
        }

        if (GetForegroundWindow() == targetHwnd) return true;

        IntPtr fg = GetForegroundWindow();
        uint pidDummy;
        uint fgThread = fg != IntPtr.Zero ? GetWindowThreadProcessId(fg, out pidDummy) : 0;
        uint targetThread = GetWindowThreadProcessId(targetHwnd, out pidDummy);
        uint curThread = GetCurrentThreadId();

        bool attachedFg = false;
        bool attachedTarget = false;
        try
        {
            if (fgThread != 0 && fgThread != curThread)
                attachedFg = AttachThreadInput(curThread, fgThread, true);
            if (targetThread != 0 && targetThread != curThread && targetThread != fgThread)
                attachedTarget = AttachThreadInput(curThread, targetThread, true);

            SendMenuMaskKey();
            BringWindowToTop(targetHwnd);
            SetForegroundWindow(targetHwnd);
        }
        finally
        {
            if (attachedTarget) AttachThreadInput(curThread, targetThread, false);
            if (attachedFg) AttachThreadInput(curThread, fgThread, false);
        }

        var sw = Stopwatch.StartNew();
        while (sw.ElapsedMilliseconds < timeoutMs)
        {
            if (GetForegroundWindow() == targetHwnd) return true;
            Thread.Sleep(20);
        }

        return GetForegroundWindow() == targetHwnd;
    }

    public static bool SendScreenshotToNewAntigravityChat(SnapRuntimeConfig cfg)
    {
        IntPtr agyHwnd = FindAntigravityWindow();
        if (agyHwnd == IntPtr.Zero)
        {
            LogErr("Antigravity window not found; screenshot remains in clipboard.");
            return false;
        }

        if (!FocusWindow(agyHwnd, 950))
        {
            LogErr("Could not bring Antigravity window to foreground; screenshot remains in clipboard.");
            return false;
        }

        Thread.Sleep(140);
        if (GetForegroundWindow() != agyHwnd)
        {
            LogErr("Antigravity lost foreground before Ctrl+N; aborted keystrokes.");
            return false;
        }

        // Ctrl+N -> New conversation
        SendCtrlShortcut(0x4E);
        Thread.Sleep(cfg.PasteDelayMs);

        if (GetForegroundWindow() != agyHwnd)
        {
            LogErr("Antigravity lost foreground before paste; aborted keystrokes.");
            return false;
        }

        if (cfg.FocusInputBeforePaste)
        {
            // Ctrl+L -> Focus message composer
            SendCtrlShortcut(0x4C);
            Thread.Sleep(85);
        }

        // Ctrl+V -> Paste screenshot from clipboard into composer
        SendCtrlShortcut(0x56);
        return true;
    }

    // =========================================================================
    // Pure-C# Low-Level Keyboard Hook + WinForms STA Loop (Zero PS Re-entrancy!)
    // =========================================================================
    private static IntPtr _hookId = IntPtr.Zero;
    private static LowLevelKeyboardProc _hookDelegate;

    private static bool _leftAltDown = false;
    private static bool _rightAltDown = false;
    private static bool _leftWinDown = false;
    private static bool _rightWinDown = false;
    private static bool _altGrSynthCtrlDown = false;
    private static bool _otherKeyDuringHold = false;
    private static bool _pendingQuickChordTrigger = false;

    // 0 = IDLE, 1 = HOLDING, 2 = CAPTURED_WAIT_RELEASE, 3 = COOLDOWN_WAIT_RELEASE
    private static int _state = 0;
    private static DateTime _holdStartUtc = DateTime.MinValue;
    private static DateTime _captureUtc = DateTime.MinValue;
    private static IntPtr _targetHwnd = IntPtr.Zero;

    private static bool IsModifierVk(uint vk)
    {
        return vk == VK_MENU || vk == VK_LMENU || vk == VK_RMENU ||
               vk == VK_CONTROL || vk == VK_LCONTROL || vk == VK_RCONTROL ||
               vk == VK_SHIFT || vk == VK_LSHIFT || vk == VK_RSHIFT ||
               vk == VK_LWIN || vk == VK_RWIN;
    }

    private static bool TargetPairHeld(SnapRuntimeConfig cfg)
    {
        if (_leftAltDown && _rightAltDown) return true;
        if (cfg.AllowDualWin && _leftWinDown && _rightWinDown) return true;
        return false;
    }

    private static IntPtr HookCallback(int nCode, IntPtr wParam, IntPtr lParam)
    {
        if (nCode >= 0)
        {
            int msg = wParam.ToInt32();
            bool isDown = (msg == WM_KEYDOWN || msg == WM_SYSKEYDOWN);
            bool isUp = (msg == WM_KEYUP || msg == WM_SYSKEYUP);

            if (isDown || isUp)
            {
                KBDLLHOOKSTRUCT kb = (KBDLLHOOKSTRUCT)Marshal.PtrToStructure(lParam, typeof(KBDLLHOOKSTRUCT));
                bool injected = (kb.flags & LLKHF_INJECTED) != 0;

                if (!injected)
                {
                    bool extended = (kb.flags & LLKHF_EXTENDED) != 0;
                    uint vk = kb.vkCode;
                    SnapRuntimeConfig cfg = LoadConfig(false);

                    if (IsModifierVk(vk) && cfg.DebugModifiers)
                    {
                        LogInfo(string.Format("MOD_EVENT: {0} vk=0x{1:X2} scan=0x{2:X} ext={3}",
                            isDown ? "DOWN" : "UP", vk, kb.scanCode, extended));
                    }

                    bool isLeftAlt = (vk == VK_LMENU) || (vk == VK_MENU && !extended);
                    bool isRightAlt = (vk == VK_RMENU) || (vk == VK_MENU && extended);
                    bool isSynthAltGrCtrl = (vk == VK_LCONTROL && kb.scanCode == 0x21D);

                    bool wasPairHeld = TargetPairHeld(cfg);

                    if (isLeftAlt) _leftAltDown = isDown;
                    else if (isRightAlt) _rightAltDown = isDown;
                    else if (vk == VK_LWIN) _leftWinDown = isDown;
                    else if (vk == VK_RWIN) _rightWinDown = isDown;
                    else if (isSynthAltGrCtrl) _altGrSynthCtrlDown = isDown;
                    else if (isDown && vk != VK_MENU_MASK)
                    {
                        _otherKeyDuringHold = true;
                    }

                    bool nowPairHeld = TargetPairHeld(cfg);

                    // Start timing immediately inside the hook the exact millisecond both keys are down!
                    if (!wasPairHeld && nowPairHeld && _state == 0 && !_otherKeyDuringHold)
                    {
                        _holdStartUtc = DateTime.UtcNow;
                        _targetHwnd = GetForegroundWindow();
                        _state = 1; // HOLDING
                    }
                    // If user did a crisp simultaneous chord tap (>= 35ms overlap) and released before timer tick when holdMs <= 80
                    else if (wasPairHeld && !nowPairHeld && _state == 1 && !_otherKeyDuringHold && cfg.HoldMs <= 80)
                    {
                        double overlapMs = (DateTime.UtcNow - _holdStartUtc).TotalMilliseconds;
                        if (overlapMs >= 30)
                        {
                            _pendingQuickChordTrigger = true;
                        }
                    }
                }
            }
        }
        return CallNextHookEx(_hookId, nCode, wParam, lParam);
    }

    private static bool AllTargetModifiersReleased()
    {
        if (_leftAltDown && !IsKeyDownAsync(VK_LMENU) && !IsKeyDownAsync(VK_MENU)) _leftAltDown = false;
        if (_rightAltDown && !IsKeyDownAsync(VK_RMENU) && !IsKeyDownAsync(VK_MENU)) _rightAltDown = false;
        if (_leftWinDown && !IsKeyDownAsync(VK_LWIN)) _leftWinDown = false;
        if (_rightWinDown && !IsKeyDownAsync(VK_RWIN)) _rightWinDown = false;
        if (_altGrSynthCtrlDown && !IsKeyDownAsync(VK_LCONTROL)) _altGrSynthCtrlDown = false;

        return !_leftAltDown && !_rightAltDown && !_leftWinDown && !_rightWinDown && !_altGrSynthCtrlDown;
    }

    private static void ExecuteCapturePhase(SnapRuntimeConfig cfg)
    {
        SendMenuMaskKey();

        IntPtr curFg = GetForegroundWindow();
        if (curFg != IntPtr.Zero) _targetHwnd = curFg;

        _captureUtc = DateTime.UtcNow;
        _state = 2; // CAPTURED_WAIT_RELEASE

        try
        {
            CaptureResult cap = CaptureTargetToClipboard(_targetHwnd, cfg, false);
            if (cfg.PlaySound)
            {
                try { SystemSounds.Asterisk.Play(); } catch { }
            }
            LogInfo(string.Format("CAPTURED: window=\"{0}\" bounds={1} clip={2} file=\"{3}\"",
                cap.Title, cap.Bounds, cap.ClipOk, cap.SavedPath));
        }
        catch (Exception ex)
        {
            LogErr("Capture error: " + ex.Message);
            _state = 3;
        }
    }

    private static void OnTimerTick(object sender, EventArgs e)
    {
        try
        {
            SnapRuntimeConfig cfg = LoadConfig(false);
            bool pairHeld = TargetPairHeld(cfg);

            if (_pendingQuickChordTrigger)
            {
                _pendingQuickChordTrigger = false;
                if (!_otherKeyDuringHold)
                {
                    cfg = LoadConfig(true);
                    ExecuteCapturePhase(cfg);
                    return;
                }
            }

            if (_state == 0) // IDLE
            {
                if (pairHeld && !_otherKeyDuringHold)
                {
                    _holdStartUtc = DateTime.UtcNow;
                    _targetHwnd = GetForegroundWindow();
                    _state = 1;
                }
                else if (AllTargetModifiersReleased())
                {
                    _otherKeyDuringHold = false;
                }
            }
            else if (_state == 1) // HOLDING
            {
                if (_otherKeyDuringHold)
                {
                    _state = 3;
                    return;
                }
                if (!pairHeld)
                {
                    _state = 0;
                    return;
                }

                double elapsed = (DateTime.UtcNow - _holdStartUtc).TotalMilliseconds;
                if (elapsed >= cfg.HoldMs)
                {
                    cfg = LoadConfig(true);
                    ExecuteCapturePhase(cfg);
                }
            }
            else if (_state == 2) // CAPTURED_WAIT_RELEASE
            {
                bool timedOut = (DateTime.UtcNow - _captureUtc).TotalMilliseconds > 4000;
                if (AllTargetModifiersReleased() || timedOut)
                {
                    _state = 3; // Cooldown while pasting
                    Thread.Sleep(55);
                    if (SendScreenshotToNewAntigravityChat(cfg))
                    {
                        LogInfo("PASTED: Opened new Antigravity chat and attached screenshot.");
                    }
                    if (AllTargetModifiersReleased())
                    {
                        _otherKeyDuringHold = false;
                        _state = 0;
                    }
                }
            }
            else if (_state == 3) // COOLDOWN_WAIT_RELEASE
            {
                if (AllTargetModifiersReleased())
                {
                    _otherKeyDuringHold = false;
                    _state = 0;
                }
            }
        }
        catch (Exception ex)
        {
            LogErr("Timer tick error: " + ex.Message);
            _state = 0;
        }
    }

    public static void RunHookLoop()
    {
        LoadConfig(true);
        _hookDelegate = new LowLevelKeyboardProc(HookCallback);
        using (Process curProcess = Process.GetCurrentProcess())
        using (ProcessModule curModule = curProcess.MainModule)
        {
            IntPtr hMod = GetModuleHandle(curModule.ModuleName);
            _hookId = SetWindowsHookEx(WH_KEYBOARD_LL, _hookDelegate, hMod, 0);
        }

        if (_hookId == IntPtr.Zero)
        {
            int err = Marshal.GetLastWin32Error();
            throw new InvalidOperationException("SetWindowsHookEx(WH_KEYBOARD_LL) failed with Win32 error " + err);
        }

        var timer = new System.Windows.Forms.Timer();
        timer.Interval = 15;
        timer.Tick += OnTimerTick;
        timer.Start();

        LogInfo(string.Format("READY: Pure-C# WH_KEYBOARD_LL hook active (holdMs={0}, mode={1}).",
            _cachedConfig.HoldMs, _cachedConfig.CaptureMode));

        try
        {
            Application.Run();
        }
        finally
        {
            timer.Stop();
            if (_hookId != IntPtr.Zero)
            {
                UnhookWindowsHookEx(_hookId);
                _hookId = IntPtr.Zero;
            }
        }
    }
}
"@

Add-Type -TypeDefinition $csharpSource -ReferencedAssemblies System.Drawing, System.Windows.Forms
[QuickSnapWin32]::InitDpiAwareness()

if (-not $ScreenshotsDir) {
    $ScreenshotsDir = Join-Path $env:TEMP "quick-snap-chat"
}

[QuickSnapWin32]::ConfigFilePath = $ConfigPath
[QuickSnapWin32]::ScreenshotsFolder = $ScreenshotsDir

if ($CaptureNow) {
    $cfg = [QuickSnapWin32]::LoadConfig($true)
    if ($ModeOverride) { $cfg.CaptureMode = $ModeOverride }
    $fg = [QuickSnapWin32]::GetForegroundWindow()
    $res = [QuickSnapWin32]::CaptureTargetToClipboard($fg, $cfg, $true)
    if ($TriggerChat) {
        $null = [QuickSnapWin32]::SendScreenshotToNewAntigravityChat($cfg)
    }
    $outObj = [pscustomobject]@{
        savedPath = $res.SavedPath
        clipboard = $res.ClipOk
        bounds    = $res.Bounds
        window    = $res.Title
    }
    [Console]::WriteLine(($outObj | ConvertTo-Json -Compress))
    [Console]::Out.Flush()
    exit 0
}

[QuickSnapWin32]::RunHookLoop()
