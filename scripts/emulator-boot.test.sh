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

exit "$fail"
