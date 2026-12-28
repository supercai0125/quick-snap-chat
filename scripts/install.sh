#!/usr/bin/env bash
set -euo pipefail

REPO_URL="${1:-https://github.com/supercai0125/quick-snap-chat.git}"
TARGET_DIR="${HOME}/.gemini/config/plugins/quick-snap-chat"
mkdir -p "$(dirname "${TARGET_DIR}")"

if [[ -n "${BASH_SOURCE[0]:-}" ]]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  LOCAL_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
  if [[ -f "${LOCAL_ROOT}/plugin.json" ]]; then
    rm -rf "${TARGET_DIR}"
    cp -R "${LOCAL_ROOT}" "${TARGET_DIR}"
    rm -rf "${TARGET_DIR}/.git"
    echo "[Quick Snap Chat] Installed successfully to ${TARGET_DIR}"
    exit 0
  fi
fi

if command -v agy >/dev/null 2>&1; then
  agy plugin install "https://github.com/supercai0125/quick-snap-chat"
  exit 0
fi

rm -rf "${TARGET_DIR}"
git clone --depth 1 "${REPO_URL}" "${TARGET_DIR}"
rm -rf "${TARGET_DIR}/.git"
echo "[Quick Snap Chat] Installed successfully to ${TARGET_DIR}"
