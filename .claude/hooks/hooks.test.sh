#!/usr/bin/env bash
# Contract tests for the Kalam hooks. Each feeds a synthetic hook payload on
# stdin and asserts the exit code. Exit 2 means "block"; exit 0 means "allow".
#
# Must be run with cwd = repo root (the amendment-2 check below relies on
# relative paths matching what git rev-parse --show-toplevel resolves to).
set -uo pipefail

HOOKS=".claude/hooks"
fail=0

expect_exit() {
  local desc="$1" want="$2" script="$3" payload="$4"
  echo "$payload" | bash "$script" >/dev/null 2>&1
  local got=$?
  if [ "$got" = "$want" ]; then
    echo "ok   - $desc (exit $got)"
  else
    echo "FAIL - $desc (want exit $want, got $got)"; fail=1
  fi
}

expect_exit "blocks CAMERA in the manifest" 2 \
  "$HOOKS/block-forbidden-permissions.sh" \
  '{"tool_name":"Edit","tool_input":{"file_path":"app/src/main/AndroidManifest.xml","new_string":"<uses-permission android:name=\"android.permission.CAMERA\" />"}}'

expect_exit "blocks RECORD_AUDIO in the manifest" 2 \
  "$HOOKS/block-forbidden-permissions.sh" \
  '{"tool_name":"Write","tool_input":{"file_path":"app/src/main/AndroidManifest.xml","content":"<uses-permission android:name=\"android.permission.RECORD_AUDIO\" />"}}'

expect_exit "blocks ACCESS_FINE_LOCATION in the manifest" 2 \
  "$HOOKS/block-forbidden-permissions.sh" \
  '{"tool_name":"Edit","tool_input":{"file_path":"app/src/main/AndroidManifest.xml","new_string":"android.permission.ACCESS_FINE_LOCATION"}}'

expect_exit "allows INTERNET in the manifest" 0 \
  "$HOOKS/block-forbidden-permissions.sh" \
  '{"tool_name":"Edit","tool_input":{"file_path":"app/src/main/AndroidManifest.xml","new_string":"<uses-permission android:name=\"android.permission.INTERNET\" />"}}'

expect_exit "ignores non-manifest files mentioning CAMERA" 0 \
  "$HOOKS/block-forbidden-permissions.sh" \
  '{"tool_name":"Edit","tool_input":{"file_path":"docs/notes.md","new_string":"we deliberately do not use android.permission.CAMERA"}}'

expect_exit "ignores files outside content/activities" 0 \
  "$HOOKS/validate-activity-json.sh" \
  '{"tool_name":"Write","tool_input":{"file_path":"README.md"}}'

# --- Amendment 1: MultiEdit carries its changes in edits[], not new_string/content/new_str. ---
# A naive extractor that only looks at those three keys never sees a forbidden
# permission smuggled in via MultiEdit. These prove the extractor walks the
# whole edits[] array, not just the first element.

expect_exit "blocks CAMERA added via MultiEdit (first edit entry)" 2 \
  "$HOOKS/block-forbidden-permissions.sh" \
  '{"tool_name":"MultiEdit","tool_input":{"file_path":"app/src/main/AndroidManifest.xml","edits":[{"old_string":"<application","new_string":"<uses-permission android:name=\"android.permission.CAMERA\" />\n<application"}]}}'

expect_exit "blocks a forbidden permission added via MultiEdit (third edit entry, not the first)" 2 \
  "$HOOKS/block-forbidden-permissions.sh" \
  '{"tool_name":"MultiEdit","tool_input":{"file_path":"app/src/main/AndroidManifest.xml","edits":[{"old_string":"<manifest","new_string":"<manifest xmlns:tools=\"http://schemas.android.com/tools\""},{"old_string":"<application","new_string":"<application android:label=\"Kalam\""},{"old_string":"</application>","new_string":"<uses-permission android:name=\"android.permission.ACCESS_FINE_LOCATION\" />\n</application>"}]}}'

expect_exit "allows a benign MultiEdit on the manifest" 0 \
  "$HOOKS/block-forbidden-permissions.sh" \
  '{"tool_name":"MultiEdit","tool_input":{"file_path":"app/src/main/AndroidManifest.xml","edits":[{"old_string":"<application","new_string":"<uses-permission android:name=\"android.permission.INTERNET\" />\n<application"}]}}'

# --- Amendment 2: the activity hook's blocking path (exit 2) had no test at all. ---
# validate-activity-json.sh resolves the repo root with `git rev-parse
# --show-toplevel` and validates the WHOLE content/activities directory, so we
# cannot fail it just by naming a bogus file in the payload: we have to make
# the real bank invalid for the duration of one check. We back it up first and
# restore it via an EXIT trap (idempotent, so it is safe whether we reach the
# manual restore call below or the test script exits early/abnormally) so the
# real activity bank can never be left corrupted, even if this check itself
# errors out.

expect_exit "allows writes under content/activities when the bank is valid" 0 \
  "$HOOKS/validate-activity-json.sh" \
  '{"tool_name":"Write","tool_input":{"file_path":"content/activities/tel.akshara.ka.trace.json"}}'

activity_dir="content/activities"
backup_dir=""

restore_activities() {
  if [ -n "$backup_dir" ] && [ -d "$backup_dir" ]; then
    rm -rf "$activity_dir"
    mkdir -p "$activity_dir"
    cp -R "$backup_dir/." "$activity_dir/"
    rm -rf "$backup_dir"
    backup_dir=""
  fi
}
trap restore_activities EXIT

if [ -d "$activity_dir" ]; then
  backup_dir=$(mktemp -d)
  cp -R "$activity_dir/." "$backup_dir/"

  # Corrupt the one real activity file with unparseable JSON.
  printf '{ this is not valid json' > "$activity_dir/tel.akshara.ka.trace.json"

  expect_exit "blocks writes under content/activities when the bank is invalid" 2 \
    "$HOOKS/validate-activity-json.sh" \
    '{"tool_name":"Write","tool_input":{"file_path":"content/activities/tel.akshara.ka.trace.json"}}'

  restore_activities
else
  echo "FAIL - blocks writes under content/activities when the bank is invalid (content/activities missing)"; fail=1
fi

exit "$fail"
