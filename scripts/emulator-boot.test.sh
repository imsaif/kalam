#!/usr/bin/env bash
# Contract tests for the emulator scripts. These check behaviour that does not
# require a running emulator, so they are safe in CI.
set -uo pipefail

fail=0
check() {
  local desc="$1"; shift
  if "$@" >/dev/null 2>&1; then
    echo "ok   - $desc"
  else
    echo "FAIL - $desc"; fail=1
  fi
}

check "emulator-boot.sh is executable" test -x scripts/emulator-boot.sh
check "emulator-net.sh is executable" test -x scripts/emulator-net.sh
check "emulator-boot.sh rejects an unknown AVD" \
  bash -c '! scripts/emulator-boot.sh __no_such_avd__ 2>/dev/null'
check "emulator-net.sh rejects an unknown subcommand" \
  bash -c '! scripts/emulator-net.sh bogus 2>/dev/null'
check "emulator-boot.sh has valid bash syntax" \
  bash -n scripts/emulator-boot.sh
check "emulator-boot.sh cold-boots (-no-snapshot-load) and does not invoke -wipe-data" \
  bash -c "grep -q -- '-no-snapshot-load' scripts/emulator-boot.sh && ! grep -v '^[[:space:]]*#' scripts/emulator-boot.sh | grep -q -- '-wipe-data'"
check "emulator-boot.sh enforces TIMEOUT_SECONDS on the boot wait (kills the waiter, not just prints a promise)" \
  bash -c "grep -q 'kill \"\$wait_pid\"' scripts/emulator-boot.sh"
check "emulator-boot.sh gates reuse on a pm health probe, not just adb devices" \
  bash -c "grep -q 'pm list packages' scripts/emulator-boot.sh"
check "emulator-boot.sh honors KALAM_FORCE_COLD and kills the running instance first (not just skips reuse)" \
  bash -c "grep -A8 'KALAM_FORCE_COLD:-0}\" = \"1\"' scripts/emulator-boot.sh | grep -q 'kill_and_wait_for_detach'"

check "apk-budget.sh is executable" test -x scripts/apk-budget.sh
check "apk-budget.sh fails when no APK is built" \
  bash -c '! KALAM_APK=/tmp/__missing__.apk scripts/apk-budget.sh 2>/dev/null'

exit "$fail"
