#!/usr/bin/env bash
# PostToolUse hook. Any write under content/activities/ must satisfy the
# activity schema, or the write is reported back to Claude as a failure.
#
# NOTE: this validates the WHOLE directory, not just the edited file, and that
# is deliberate. Two of the validator's checks are inherently directory-wide:
# duplicate ids across files, and filename-must-equal-id. Narrowing this to the
# single edited file would silently drop both. The cost is that one pre-existing
# invalid activity blocks edits to every other activity until it is fixed, which
# is the intended failure mode: a broken bank should be loud, not deferred.
set -uo pipefail

payload=$(cat)

file_path=$(printf '%s' "$payload" | node -e '
  let s=""; process.stdin.on("data",d=>s+=d).on("end",()=>{
    try { const j = JSON.parse(s); process.stdout.write(j?.tool_input?.file_path ?? ""); }
    catch { process.stdout.write(""); }
  });
')

case "$file_path" in
  *content/activities/*.json) ;;
  *) exit 0 ;;
esac

repo_root=$(git rev-parse --show-toplevel 2>/dev/null || pwd)

if ! output=$(node "$repo_root/tools/validate-activities.mjs" "$repo_root/content/activities" 2>&1); then
  {
    echo "BLOCKED: the activity bank no longer validates."
    echo
    echo "$output"
    echo
    echo "Fix the activity JSON. Rules are in content/CLAUDE.md and the schema is"
    echo "tools/activity-schema.json. Remember: audio and teenScript are"
    echo "human-authored and must never be model-generated."
  } >&2
  exit 2
fi

exit 0
