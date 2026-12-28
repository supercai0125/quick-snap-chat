#!/usr/bin/env node
/**
 * Quick Snap Chat - Cross-platform Sidecar Supervisor
 *
 * Manages the native OS global hotkey + active-window screenshot worker:
 *   - Windows (win32): PowerShell (-STA) + inline C# Win32 worker (win_hotkey.ps1)
 *   - macOS (darwin):  Compiled Swift CoreGraphics/AppKit worker (macos_hotkey.swift)
 *
 * Runtime data & user config live in:
 *   process.env.ANTIGRAVITY_EXECUTABLE_DATA_DIR (provided by Antigravity Sidecar host)
 *   or ~/.gemini/antigravity/sidecar_data/quick-snap-chat/hotkey_daemon/data
 */

import { spawn, spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, readdirSync, readFileSync, statSync, unlinkSync, writeFileSync } from 'node:fs';
import { homedir, platform } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = dirname(fileURLToPath(import.meta.url));

const DEFAULT_DATA_DIR = join(
  homedir(),
  '.gemini',
  'antigravity',
  'sidecar_data',
  'quick-snap-chat',
  'hotkey_daemon',
  'data'
);

const DATA_DIR = process.env.ANTIGRAVITY_EXECUTABLE_DATA_DIR
  ? resolve(process.env.ANTIGRAVITY_EXECUTABLE_DATA_DIR)
  : DEFAULT_DATA_DIR;

const SCREENSHOTS_DIR = join(DATA_DIR, 'screenshots');
const CONFIG_PATH = join(DATA_DIR, 'config.json');

const DEFAULT_CONFIG = {
  holdMs: 60,
  captureMode: 'active_window', // "active_window" | "monitor"
  pasteDelayMs: 260,
  playSound: true,
  saveHistory: true,
  maxSavedScreenshots: 30,
  focusInputBeforePaste: true,
  allowDualWin: true,
  debugModifiers: false
};

function log(level, msg) {
  const ts = new Date().toISOString();
  const line = `[${ts}] [QuickSnapChat:${level}] ${msg}`;
  if (level === 'ERROR') {
    console.error(line);
  } else {
    console.log(line);
  }
}

function ensureConfig() {
  mkdirSync(SCREENSHOTS_DIR, { recursive: true });
  if (!existsSync(CONFIG_PATH)) {
    writeFileSync(CONFIG_PATH, JSON.stringify(DEFAULT_CONFIG, null, 2) + '\n', 'utf8');
    log('INFO', `Created default config at ${CONFIG_PATH}`);
    return { ...DEFAULT_CONFIG };
  }
  try {
    const raw = JSON.parse(readFileSync(CONFIG_PATH, 'utf8'));
    const merged = { ...DEFAULT_CONFIG, ...raw };
    return merged;
  } catch (err) {
    log('WARN', `Failed to parse ${CONFIG_PATH} (${err.message}); using defaults.`);
    return { ...DEFAULT_CONFIG };
  }
}

function pruneScreenshots(maxCount) {
  if (!maxCount || maxCount < 1 || !existsSync(SCREENSHOTS_DIR)) return;
  try {
    const files = readdirSync(SCREENSHOTS_DIR)
      .filter((f) => f.toLowerCase().endsWith('.png'))
      .map((f) => {
        const full = join(SCREENSHOTS_DIR, f);
        return { full, mtimeMs: statSync(full).mtimeMs };
      })
      .sort((a, b) => b.mtimeMs - a.mtimeMs);

    for (const old of files.slice(maxCount)) {
      try {
        unlinkSync(old.full);
      } catch {
        // Ignore individual deletion failures
      }
    }
  } catch (err) {
    log('WARN', `Screenshot cleanup warning: ${err.message}`);
  }
}

function prepareMacBinary() {
  const swiftSrc = join(__dirname, 'macos_hotkey.swift');
  const binPath = join(DATA_DIR, 'macos_hotkey_worker');
  let needsCompile = !existsSync(binPath);
  if (!needsCompile) {
    try {
      needsCompile = statSync(swiftSrc).mtimeMs > statSync(binPath).mtimeMs;
    } catch {
      needsCompile = true;
    }
  }
  if (needsCompile) {
    log('INFO', 'Compiling macos_hotkey.swift with swiftc -O for low-latency execution...');
    const res = spawnSync('/usr/bin/swiftc', ['-O', swiftSrc, '-o', binPath], {
      encoding: 'utf8',
      timeout: 60000
    });
    if (res.status === 0 && existsSync(binPath)) {
      log('INFO', `Compiled macOS worker binary to ${binPath}`);
      return { command: binPath, args: [CONFIG_PATH, SCREENSHOTS_DIR] };
    }
    log('WARN', `swiftc compilation unavailable (${res.stderr || res.error?.message || res.status}); falling back to /usr/bin/swift interpreter.`);
  } else {
    return { command: binPath, args: [CONFIG_PATH, SCREENSHOTS_DIR] };
  }
  return { command: '/usr/bin/swift', args: [swiftSrc, CONFIG_PATH, SCREENSHOTS_DIR] };
}

let activeChild = null;
let shuttingDown = false;

function startWorker() {
  const cfg = ensureConfig();
  pruneScreenshots(cfg.maxSavedScreenshots);

  const os = platform();
  let command;
  let args;

  if (os === 'win32') {
    const psScript = join(__dirname, 'win_hotkey.ps1');
    command = 'powershell.exe';
    args = [
      '-NoProfile',
      '-NoLogo',
      '-STA',
      '-ExecutionPolicy',
      'Bypass',
      '-File',
      psScript,
      '-ConfigPath',
      CONFIG_PATH,
      '-ScreenshotsDir',
      SCREENSHOTS_DIR
    ];
  } else if (os === 'darwin') {
    const mac = prepareMacBinary();
    command = mac.command;
    args = mac.args;
  } else {
    log('ERROR', `Unsupported OS "${os}". Quick Snap Chat currently supports Windows (win32) and macOS (darwin).`);
    setInterval(() => {}, 60000);
    return;
  }

  log('INFO', `Starting hotkey worker on ${os} (holdMs=${cfg.holdMs}, mode=${cfg.captureMode})`);

  const child = spawn(command, args, {
    cwd: __dirname,
    stdio: ['ignore', 'pipe', 'pipe'],
    windowsHide: true
  });
  activeChild = child;

  child.stdout.setEncoding('utf8');
  child.stderr.setEncoding('utf8');

  child.stdout.on('data', (chunk) => {
    for (const line of chunk.split(/\r?\n/)) {
      const trimmed = line.trim();
      if (!trimmed) continue;
      log('INFO', trimmed);
      if (trimmed.startsWith('CAPTURED:')) {
        const latestCfg = ensureConfig();
        pruneScreenshots(latestCfg.maxSavedScreenshots);
      }
    }
  });

  child.stderr.on('data', (chunk) => {
    for (const line of chunk.split(/\r?\n/)) {
      const trimmed = line.trim();
      if (trimmed) log('ERROR', trimmed);
    }
  });

  child.on('exit', (code, signal) => {
    activeChild = null;
    if (shuttingDown) return;
    log('WARN', `Worker exited (code=${code}, signal=${signal}). Restarting in 2000ms...`);
    setTimeout(startWorker, 2000);
  });
}

function shutdown(sig) {
  if (shuttingDown) return;
  shuttingDown = true;
  log('INFO', `Received ${sig}, stopping worker...`);
  if (activeChild) {
    try {
      activeChild.kill();
    } catch {
      // ignore
    }
  }
  process.exit(0);
}

process.on('SIGINT', () => shutdown('SIGINT'));
process.on('SIGTERM', () => shutdown('SIGTERM'));

startWorker();
