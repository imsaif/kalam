---
name: new-activity
description: Use when adding an activity to the Kalam activity bank. Scaffolds the JSON entry, the audio recording script and the image spec, and runs the validator.
---

# New activity

An activity is one step of a 20-minute session, runnable by an untrained
15-year-old with five children around one phone.

## Before you write anything

Read `content/CLAUDE.md`. The rule that catches people out: **`audio` and
`teenScript` are human-authored.** You may draft a proposal for a person to
review and record. You must never write model-generated text into
`content/activities/` and treat it as final, because that text reaches a
six-year-old through the teen's mouth or the speaker.

## Procedure

1. **Pick the id.** Dotted lowercase. `tel.` for literacy, `num.` for numeracy,
   then skill, then the specific target: `tel.akshara.ka.trace`.
2. **Check it does not already exist.** `ls content/activities | grep <id>`
3. **Write the JSON** at `content/activities/<id>.json`. The filename must equal
   the id plus `.json`. Every field in `tools/activity-schema.json` is required.
4. **Draft the Telugu `teenScript`** as a proposal. Mark it clearly in your
   summary as needing a native-speaker review. Keep it to two or three short
   sentences that the teen reads aloud verbatim.
5. **Write the audio recording line** into `content/recording-script.md`, keyed
   by the audio filename, so the studio session has one list to work from.
6. **Note the image spec**: what the illustration shows, in one sentence. WebP,
   roughly 15 KB.
7. **Validate.** `node tools/validate-activities.mjs content/activities`
8. **Get it reviewed.** Dispatch the `pedagogy-reviewer` subagent for level and
   age fit, and `telugu-reviewer` for register and script.

## Design constraints to respect

- `durationMin` above 8 is very hard to schedule, because a plan holds 4 to 6
  activities summing to 20 minutes or fewer.
- All five children take part. If the activity only works for one child at a
  time while four wait, redesign it.
- The child never types or reads. Everything reaches them as speech or picture.
