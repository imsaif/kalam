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

kill_and_wait_for_detach() {
  adb emu kill >/dev/null 2>&1 || true
  SECONDS=0
  detach_timeout=30
  while adb devices | grep -q 'emulator-.*device$'; do
    if [ "$SECONDS" -ge "$detach_timeout" ]; then
      echo "warning: emulator did not detach within ${detach_timeout}s of being killed; proceeding anyway" >&2
      break
    fi
    sleep 1
  done
}

device_running=false
if adb devices | grep -q 'emulator-.*device$'; then
  device_running=true
fi

if $device_running && [ "${KALAM_FORCE_COLD:-0}" = "1" ]; then
  # Starting a second `emulator` process for the same AVD while one is
  # already running fails outright ("Running multiple emulators with the
  # same AVD is an experimental feature"), and adb would then just reattach
  # to the still-running old instance -- silently defeating this escape
  # hatch. So the running instance must actually be killed first, exactly
  # like the wedged-pm path below, not merely skipped over.
  echo "KALAM_FORCE_COLD=1 set; killing running emulator and cold-booting"
  kill_and_wait_for_detach
elif $device_running; then
  # A wedged package manager -- not a dead transport -- is the actual Task 2
  # failure mode: a restored default_boot snapshot can carry stale pm state
  # that makes installs fail with START_CLASS_NOT_FOUND even though `adb
  # devices` reports the device as healthy (it only checks that adb's
  # transport to the device is alive, not that anything on the device
  # actually works). So probe `pm` directly before trusting reuse, rather
  # than relying on a generic liveness check.
  packages="$(adb shell pm list packages 2>/dev/null || true)"
  if [ -n "$packages" ]; then
    echo "emulator already running; reusing it (pm healthy)"
    exit 0
  fi
  echo "running emulator's package manager looks wedged (pm list packages returned nothing); killing it and cold-booting instead" >&2
  kill_and_wait_for_detach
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

# Wait for boot_completed, bounded by TIMEOUT_SECONDS. `adb wait-for-device`
# has no built-in timeout and `timeout(1)` isn't available by default on
# macOS, so this runs the wait in the background and polls a deadline built
# from the bash SECONDS counter, killing the waiter if it's exceeded. The
# inner sleep runs on the device, not the host.
adb wait-for-device shell \
    'while [ -z "$(getprop sys.boot_completed)" ]; do sleep 2; done; echo BOOT_COMPLETED' &
wait_pid=$!

SECONDS=0
while kill -0 "$wait_pid" 2>/dev/null; do
  if [ "$SECONDS" -ge "$TIMEOUT_SECONDS" ]; then
    kill "$wait_pid" 2>/dev/null || true
    wait "$wait_pid" 2>/dev/null || true
    echo "error: emulator failed to boot within ${TIMEOUT_SECONDS}s. See $LOG" >&2
    exit 1
  fi
  sleep 1
done

if ! wait "$wait_pid"; then
  echo "error: emulator failed to boot within ${TIMEOUT_SECONDS}s. See $LOG" >&2
  exit 1
fi

echo "ready: $(adb shell getprop ro.build.version.release | tr -d '\r') (API $(adb shell getprop ro.build.version.sdk | tr -d '\r'))"
