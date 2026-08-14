---
description: Build, install and launch Kalam on the emulator, then screenshot it.
---

1. Boot the emulator: `scripts/emulator-boot.sh`
2. Build and install: `./gradlew :app:installDebug`
3. Launch: `adb shell am start -n org.kalam.learn/.MainActivity`
4. Capture: `adb exec-out screencap -p > /tmp/kalam-session.png`
5. Read the screenshot and describe what is on screen.

If `$ARGUMENTS` contains `offline`, run `scripts/emulator-net.sh airplane-on`
after step 2 and before step 3, so the app launches with the radio off. Report
explicitly whether the app rendered its screen without a network. A screen that
fails, hangs, or shows a spinner with the radio off is a violation of inviolable
rule 2 and must be reported as a failure, not a warning.
