# Activity bank authoring rules

Every file in `activities/` is one activity. The filename must be `<id>.json`.

## Hard rules

- **`audio` and `teenScript` are human-authored. Never generate either with a model.**
  A model may draft a *proposal* for a human to record and approve, but nothing
  reaches `activities/` until a person has written and recorded it.
- `audio` paths are Telugu only in v1: `te/<name>.ogg`, Opus at 24 kbps mono.
- `visual` paths are WebP, roughly 15 KB each, so the whole bank fits in the APK.
- `durationMin` is 1 to 20. A plan holds 4 to 6 activities summing to 20 minutes
  or fewer, so anything above 8 minutes is very hard to schedule.
- `id` is dotted lowercase. Prefix `tel.` for literacy, `num.` for numeracy.

## Pedagogy

Activities are grouped by level, not age (Teaching at the Right Level). An
activity must be runnable by an untrained 15-year-old reading `teenScript`
aloud, with five children around one phone. If it needs the teen to improvise or
to judge something subtle, rewrite it.

All five children take part in every activity. Differentiation is which child
gets the harder turn, never which children are excluded.

## Before committing

Run `node ../tools/validate-activities.mjs .` from this directory. The
PostToolUse hook runs it automatically on edits, but run it yourself before a
commit that touches several files.
