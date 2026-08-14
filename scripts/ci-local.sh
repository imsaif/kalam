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

# Design spec section 9.2 requires CAMERA, RECORD_AUDIO and
# ACCESS_FINE_LOCATION to be absent from the manifest. The Claude Code hook
# at .claude/hooks/block-forbidden-permissions.sh only covers edits made
# through Claude Code's Edit/Write/MultiEdit tools; it does not see a raw
# `sed`/Bash edit, a human editing in an IDE, a merge, or a PR from a fork.
# This step checks the committed repository state itself, so the invariant
# is enforced on every push regardless of how an edit arrived. Do not delete
# this as "redundant" with the hook -- the two cover different,
# non-overlapping paths into the repo.
echo "==> manifest forbidden permissions check"
if grep -qE 'android\.permission\.(CAMERA|RECORD_AUDIO|ACCESS_(FINE|COARSE)_LOCATION|READ_CONTACTS)' \
     app/src/main/AndroidManifest.xml; then
  echo "FAIL: forbidden permission in the manifest (design spec section 9.2)" >&2
  exit 1
fi

echo "==> android unit tests"
./gradlew --no-daemon :app:testDebugUnitTest

echo "==> release build"
./gradlew --no-daemon :app:assembleRelease

echo "==> apk budget"
scripts/apk-budget.sh

echo
echo "ALL LOCAL CI STEPS PASSED"
