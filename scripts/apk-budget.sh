#!/usr/bin/env bash
# Assert Kalam's APK size budget. The spec's limit is 25 MB, chosen so the whole
# Telugu audio and image library ships inside the APK and no content download is
# needed over 2G.
#
# NOTE: this measures the UNSIGNED release APK, so the number is a floor, not the
# figure Play reports. Signing adds a v2/v3 signature block. A build sitting at
# 24.9 MB here is not comfortably passing; treat anything above ~24 MB as needing
# a real signed measurement before you believe it.
set -euo pipefail

LIMIT_BYTES="${KALAM_APK_LIMIT_BYTES:-26214400}"   # 25 MiB
APK="${KALAM_APK:-app/build/outputs/apk/release/app-release-unsigned.apk}"

if [ ! -f "$APK" ]; then
  echo "error: no APK at $APK. Run ./gradlew :app:assembleRelease first." >&2
  exit 1
fi

size=$(wc -c < "$APK" | tr -d ' ')
echo "size_bytes=$size"
echo "limit_bytes=$LIMIT_BYTES"
printf 'apk: %s MiB of %s MiB budget\n' \
  "$(echo "scale=2; $size/1048576" | bc)" \
  "$(echo "scale=2; $LIMIT_BYTES/1048576" | bc)"

if [ "$size" -gt "$LIMIT_BYTES" ]; then
  echo "FAIL: APK exceeds the 25 MB budget from the design spec." >&2
  exit 1
fi

echo "OK: within budget"
