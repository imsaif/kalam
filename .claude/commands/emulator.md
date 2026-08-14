---
description: Boot the Kalam test emulator headless and report its device profile.
---

Run `scripts/emulator-boot.sh $ARGUMENTS` to boot the emulator, then report:

- the AVD name, Android release and API level
- RAM from `adb shell cat /proc/meminfo | head -1`
- screen size and density from `adb shell wm size` and `adb shell wm density`

If the reported RAM is above 2 GB or the density is above 340 dpi, warn that this
AVD is more capable than Kalam's target handset, so performance and layout results
from it are optimistic. State that the APK size and cold-start budgets in the spec
must still be confirmed on real hardware (risk R5).

Do not leave the emulator running if the user asked only for a device profile;
shut it down with `adb emu kill`.
