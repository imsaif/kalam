#!/usr/bin/env bash
# PreToolUse tripwire. Kalam must never ship camera, microphone or location
# permissions: they are absent from the manifest by design, not merely unused.
# See the safeguarding section of the design spec.
#
# Exit 2 blocks the tool call and shows stderr to Claude. Exit 0 allows it.
set -uo pipefail

payload=$(cat)

file_path=$(printf '%s' "$payload" | node -e '
  let s=""; process.stdin.on("data",d=>s+=d).on("end",()=>{
    try { const j = JSON.parse(s); process.stdout.write(j?.tool_input?.file_path ?? ""); }
    catch { process.stdout.write(""); }
  });
')

# Only guard manifests.
case "$file_path" in
  *AndroidManifest.xml) ;;
  *) exit 0 ;;
esac

# Candidate content can arrive via Edit/Write (content, new_string, new_str) or
# via MultiEdit, whose changes live in tool_input.edits[], each entry carrying
# its own new_string (and possibly new_str). Walk the whole array: a forbidden
# permission smuggled into any edit entry, not just the first, must be caught.
content=$(printf '%s' "$payload" | node -e '
  let s=""; process.stdin.on("data",d=>s+=d).on("end",()=>{
    try {
      const t = JSON.parse(s)?.tool_input ?? {};
      const parts = [t.content, t.new_string, t.new_str];
      if (Array.isArray(t.edits)) {
        for (const e of t.edits) {
          parts.push(e?.new_string);
          parts.push(e?.new_str);
        }
      }
      process.stdout.write(parts.filter(Boolean).join("\n"));
    } catch { process.stdout.write(""); }
  });
')

for perm in CAMERA RECORD_AUDIO ACCESS_FINE_LOCATION ACCESS_COARSE_LOCATION READ_CONTACTS; do
  if printf '%s' "$content" | grep -q "android.permission.$perm"; then
    cat >&2 <<EOF
BLOCKED: this edit adds android.permission.$perm to $file_path.

Kalam is a children's app under Google Play Families policy and India's DPDP
Act. Camera, microphone, location and contacts permissions must be ABSENT from
the manifest, not merely unrequested. This is one of the project's inviolable
rules (see CLAUDE.md and the safeguarding section of the design spec).

If a feature genuinely needs one of these, that is a spec change and a new
consent flow, not a manifest edit. Stop and raise it with the user.
EOF
    exit 2
  fi
done

exit 0
