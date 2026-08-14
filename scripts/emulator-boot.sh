#!/usr/bin/env bash
# Boot an Android emulator headless and block until it is usable.
# Usage: scripts/emulator-boot.sh [avd-name]
set -euo pipefail

AVD="${1:-${KALAM_AVD:-Medium_Phone_API_36.0}}"
TIMEOUT_SECONDS="${KALAM_BOOT_TIMEOUT:-300}"
LOG="${TMPDIR:-/tmp}/kalam-emulator-${AVD}.log"

if ! command -v emulator >/dev/null 2>&1; then
  echo "error: 'emulator' not on PATH. Set ANDROID_HOME and add \$ANDROID_HOME/emulator." >&2
  exit 1
fi

if ! emulator -list-avds | grep -qx "$AVD"; then
  echo "error: no AVD named '$AVD'. Available:" >&2
  emulator -list-avds | sed 's/^/  /' >&2
  exit 1
fi

if adb devices | grep -q 'emulator-.*device$'; then
  echo "emulator already running; reusing it"
  exit 0
fi

# Cold boot by default (-no-snapshot-load): a restored default_boot snapshot
# can carry stale package-manager state that makes installs fail with
# START_CLASS_NOT_FOUND even though the app and manifest are correct. Cold
# boot costs ~15-20s more than a snapshot restore but keeps this harness
# deterministic. This preserves the AVD's data; it does not wipe it.
# If a cold boot still produces a broken package manager, escalate manually
# with: emulator -avd "$AVD" -wipe-data (destroys AVD data, last resort).
echo "booting $AVD (headless, cold boot, EDGE network) -> $LOG"
nohup emulator -avd "$AVD" \
  -no-window -no-boot-anim \
  -no-snapshot-load \
  -netspeed edge -netdelay gprs \
  > "$LOG" 2>&1 &

# The inner sleep runs on the device, not the host.
if ! adb wait-for-device shell \
    'while [ -z "$(getprop sys.boot_completed)" ]; do sleep 2; done; echo BOOT_COMPLETED'; then
  echo "error: emulator failed to boot within ${TIMEOUT_SECONDS}s. See $LOG" >&2
  exit 1
fi

echo "ready: $(adb shell getprop ro.build.version.release | tr -d '\r') (API $(adb shell getprop ro.build.version.sdk | tr -d '\r'))"
