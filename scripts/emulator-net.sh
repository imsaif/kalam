#!/usr/bin/env bash
# Control the emulator's connectivity, for testing Kalam's offline-first rule.
# Usage: scripts/emulator-net.sh {airplane-on|airplane-off|status}
set -euo pipefail

require_device() {
  if ! adb devices | grep -q 'device$'; then
    echo "error: no device attached. Run scripts/emulator-boot.sh first." >&2
    exit 1
  fi
}

case "${1:-}" in
  airplane-on)
    require_device
    adb shell cmd connectivity airplane-mode enable >/dev/null
    echo "airplane mode ON (radio off)"
    ;;
  airplane-off)
    require_device
    adb shell cmd connectivity airplane-mode disable >/dev/null
    echo "airplane mode OFF"
    ;;
  status)
    require_device
    mode=$(adb shell settings get global airplane_mode_on | tr -d '\r')
    if [ "$mode" = "1" ]; then echo "airplane mode ON"; else echo "airplane mode OFF"; fi
    ;;
  *)
    echo "usage: $0 {airplane-on|airplane-off|status}" >&2
    exit 1
    ;;
esac
