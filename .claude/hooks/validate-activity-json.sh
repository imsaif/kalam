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

# Fail CLOSED on a genuine JSON parse failure: if we cannot read the payload
# at all, we do not know which file was written, so we must not wave it
# through. The node process exits 1 (distinguishable from a successful parse
# that simply has no file_path) precisely when JSON.parse throws.
file_path=$(printf '%s' "$payload" | node -e '
  let s=""; process.stdin.on("data",d=>s+=d).on("end",()=>{
    try { const j = JSON.parse(s); process.stdout.write(j?.tool_input?.file_path ?? ""); }
    catch { process.exit(1); }
  });
')
parse_rc=$?

if [ "$parse_rc" -ne 0 ]; then
  cat >&2 <<'EOF'
BLOCKED: validate-activity-json.sh could not parse its input payload as JSON.

This most likely means Claude Code's tool-call payload format changed, not
that any activity file is actually invalid. This hook decides whether to
validate the activity bank by reading tool_input.file_path from the payload;
if it cannot parse the payload it cannot tell whether an activity file was
touched, so it fails closed rather than silently skipping validation.

To fix: dump the raw stdin this hook received, compare it against what
.claude/hooks/validate-activity-json.sh expects (tool_input.file_path), and
update the extractor to match the new shape.
EOF
  exit 2
fi

# A payload that parsed fine but has no file_path (or one outside
# content/activities/) is not a parse failure and is legitimately allowed
# through by the case statement below.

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
