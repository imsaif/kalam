#!/usr/bin/env bash
# Run locally exactly what .github/workflows/ci.yml runs. Kalam's CI has never
# been green on a remote runner yet, so validate here before the first push.
#
# Ordering note: `tools` dependencies (ajv) are installed FIRST. Two of the
# hook contract tests shell out to tools/validate-activities.mjs, which
# imports ajv, so the hook tests would fail on a clean runner if they ran
# before `npm ci`. Installing once up front avoids that and avoids a second
# `npm ci`.
set -euo pipefail

echo "==> install tools dependencies"
(cd tools && npm ci --silent)

echo "==> hook contract tests"
bash .claude/hooks/hooks.test.sh

echo "==> script contract tests"
bash scripts/emulator-boot.test.sh

echo "==> activity schema validator tests"
(cd tools && node --test)

echo "==> activity bank validation"
node tools/validate-activities.mjs content/activities

echo "==> android unit tests"
./gradlew --no-daemon :app:testDebugUnitTest

echo "==> release build"
./gradlew --no-daemon :app:assembleRelease

echo "==> apk budget"
scripts/apk-budget.sh

echo
echo "ALL LOCAL CI STEPS PASSED"
