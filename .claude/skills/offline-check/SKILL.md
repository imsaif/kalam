---
name: offline-check
description: Use when verifying that a Kalam feature works with the radio off, before merging anything that touches the session loop, storage, or sync. Drives the emulator with airplane mode enabled.
---

# Offline check

Kalam's second inviolable rule is that a session, once started, never depends on
the network.

Scope note: setup is exempt. First run may legitimately require a connection to
fetch the roster and any content beyond the bundled starter pack. What must never
require one is a session already underway, or a session starting on a device that
was set up days or weeks ago. Test the latter, not the former.
This skill verifies that claim rather than assuming it. A feature that has never
been run with airplane mode enabled has not been tested.

## Procedure

Create a todo per step and work through them in order.

1. **Boot a device.** `scripts/emulator-boot.sh`
2. **Install the current build.** `./gradlew :app:installDebug`
3. **Prime any state the feature needs while online.** For example, let a plan
   sync down. Note exactly what you primed, because that is part of the result.
4. **Cut the radio.** `scripts/emulator-net.sh airplane-on`
5. **Confirm the radio is really off**, do not trust the toggle:
   `adb shell ping -c 2 -W 2 8.8.8.8` must fail with `Network is unreachable`.
6. **Exercise the feature end to end.** Drive the UI with `adb shell input`, or
   run the instrumented tests: `./gradlew :app:connectedDebugAndroidTest`
7. **Capture evidence.** `adb exec-out screencap -p > /tmp/kalam-offline.png` and
   read it back. Check the logcat for network exceptions:
   `adb logcat -d -t 200 | grep -iE 'unknownhost|econnrefused|timeout|network'`
8. **Restore.** `scripts/emulator-net.sh airplane-off`

## What counts as a failure

Report a failure, not a warning, if any of these happen with the radio off:

- a screen fails to render, hangs, or shows an indefinite spinner
- a crash or an unhandled network exception appears in logcat
- a user action silently does nothing because it was waiting on the network
- the feature works but only because it was primed in a way a real device in a
  village would not be

## What this does not prove

The emulator's airplane mode is a clean binary cut. Real village connectivity is
worse and stranger: a radio that reports connected but delivers no bytes, DNS
that resolves but never returns, a TCP connection that stalls mid-payload. Say
so when reporting a pass. For the half-connected cases, boot with
`-netspeed gsm -netdelay gprs` and retest.
