# Kalam: Design Spec

**Date:** 2026-08-13
**Status:** Approved, ready for implementation planning
**Name:** Kalam, meaning "pen" in Telugu, Hindi and Urdu
**Android application ID:** `org.kalam.learn`

> **Naming rationale.** The name had to work for Muslim, Christian and Dalit
> families and for secular NGO or government partners, so a deity name was ruled
> out. "Kalam" is religiously neutral, reads the same across the three languages
> most relevant to expansion, and carries the association with A.P.J. Abdul
> Kalam, a figure loved across communities and synonymous with Indian education.
> Accepted risk: that association is to a real person the project does not
> control. Mitigation is to never imply endorsement, and to keep the pen, not the
> person, as the visual identity.

---

## 1. One sentence

An offline-first Android app that turns an untrained literate teenager into an
effective foundational literacy and numeracy tutor for five out-of-school
children, by giving them an AI-planned, step-by-step 20-minute session script
each day.

## 2. Who this is for

| Actor | Age | Sees | Must read? |
|---|---|---|---|
| **Child** | 6 to 10, little or no literacy | Pictures, large tap targets, spoken Telugu prompts | No |
| **Teen tutor** | 13 to 16, literate | Today's session script: what to say, what to do next, who is struggling | Yes |
| **NGO supervisor** | Adult | Center roster, attendance, progress, consent records | Yes |

The child is the beneficiary. The teen is the operator. The supervisor is the
accountable adult.

## 3. Chosen approach: A+C hybrid

Four models were considered. The chosen one is **A (teen tutor) piloted via C
(NGO partner)**.

- **A, teen tutor.** The facilitator is an older sibling or village teenager who
  can read. Not hired, not trained, not paid. The app tells them exactly what to
  say and do, one step at a time. The AI plans lessons for the teen rather than
  conversing with the child.
- **C, partner first.** The first deployment happens inside one existing NGO's
  learning centers rather than by cold-starting a village.

**Why both are required.** A produces good learning per rupee but is *not*
independently scalable, because a 15-year-old cannot be the DPDP consent-giver
for other minors, cannot be the accountable adult for safeguarding, and cannot
be the payer. C supplies all three. The teen is a pedagogical unit operating
under an NGO umbrella, never a substitute for one.

**Rejected: B, child-alone voice loop.** No adult in the room, app teaches the
child directly. Rejected because Google Read Along already occupies this space
for free, offline, in Telugu, with far greater resources, and because
unsupervised AI output in front of small children is the highest-risk
configuration for both safeguarding and compliance.

## 4. Constraints

| Constraint | Value | Consequence |
|---|---|---|
| Price signal | Rs 5 per child per month | Accessibility signal, not a break-even target. Founder subsidises. |
| Connectivity | Intermittent 2G/3G, online briefly most days | Offline-first. Sync payload under 8 KB per group per day each way. |
| Device | Shared center Android, 2 to 4 GB RAM | APK under 25 MB, cold start under 2s. |
| Language | Telugu only in v1 | All strings, audio and lesson templates live in a swappable language pack. |
| AI spend | **$25/month hard cap** | Above the cap, deterministic local planning takes over. No session ever breaks. |

**On the Rs 5.** It exists so the product is reachable by anyone, not so the
project breaks even. This is explicitly not a business. Cost discipline still
applies, because an uncapped bug billing a single founder is a real risk, hence
the hard cap.

## 5. The daily loop

1. Teen opens the app and taps their group. Today's plan has already synced
   during whatever brief signal the phone found.
2. The app walks the teen through roughly 6 activities, one card at a time.
   Child-facing prompts play through the speaker. Teen-facing instructions sit
   above them.
3. After each activity the teen taps one of three buttons per child: **got it /
   needs practice / struggled**. That is the only data entry in the product. No
   typing, and no literacy demand on the child.
4. The session ends. Results queue locally.
5. When signal next appears, results upload and tomorrow's plan comes down.

## 6. Architecture

### 6.1 Client

Native **Kotlin + Jetpack Compose**, `minSdk 24`. Not Flutter or React Native:
on a 2 GB handset, APK size, cold start and battery all favour native.

- **Room** for all local state (roster, plans, results). The app is fully
  functional with the radio off.
- **WorkManager** for sync. The UI never waits on a network call.
- **MediaPlayer** over pre-bundled OGG/Opus audio. No runtime TTS.

Budgets: APK under 25 MB, cold start under 2 seconds on a 2 GB device.

### 6.2 Backend

**Next.js API routes on Vercel + Neon Postgres.** Chosen because it is a stack
already in daily use in this workspace, costs approximately nothing at pilot
scale, and has known failure modes.

```
POST /api/sync/results   upload queued session results
GET  /api/sync/plan      today's plan for each group on this device
GET  /api/sync/roster    children, groups, consent status
```

**Sync contract.** Device-generated UUIDs, idempotent writes, last-write-wins
per session. A result uploaded twice is a no-op. Under 8 KB per group per day in
each direction, roughly 3 seconds on 2G.

### 6.3 Plan generation

Plans are generated by a **nightly cron job**, not on demand. By the time a
teen's phone finds signal, tomorrow's plan is already in Postgres. No child ever
waits on an LLM, and no session fails because an API was slow.

## 7. The AI layer

### 7.1 The safety-defining rule

**The AI never generates text that reaches a child.** It receives yesterday's
results and emits a JSON array of activity IDs drawn from a fixed,
human-reviewed bank:

```json
{
  "group": "g_41",
  "activities": [
    { "id": "tel.akshara.ka.trace", "for": ["c_3", "c_7"], "minutes": 4 },
    { "id": "num.count.1to5.stones", "for": "all", "minutes": 5 }
  ]
}
```

Every word a six-year-old hears was written and recorded by a human. The AI
decides sequence and targeting only. This collapses the entire class of "the
model said something wrong to a child" risks into a schema-validation problem.
If an ID is not in the bank, the response is rejected and yesterday's plan
repeats. Safety by construction, not by filtering.

This rule is independent of cost and survives any budget change.

### 7.2 Two-tier model use

| Tier | Model | Frequency | Purpose |
|---|---|---|---|
| Daily | Claude Haiku 4.5 | 1 per group per day | Tomorrow's session plan |
| Weekly | Claude Sonnet 5 | ~4 per group per month | Per-child deep diagnosis, supervisor summary |

Haiku is the cheapest model that reliably honours a structured-output schema.
Sonnet is reserved for the low-volume calls where reasoning quality is visible.

### 7.3 Cost model

Priced against the scale-out unit, which is a **session group of 5 children**,
not a 30-child center.

| Component | Tokens | Cost per group per day |
|---|---:|---:|
| Pedagogy rubric + activity bank (prompt-cached) | ~6,000 @ 0.1x | $0.0006 |
| Yesterday's results | ~400 | $0.0004 |
| Plan output | ~600 | $0.0030 |
| **Daily total** | | **~$0.004** |

Prompt caching is what makes this fit: the rubric and activity bank are large
and static, and paying 10% for them is the difference between fitting and not.

At about $0.12 per group per month, a 300-child pilot costs roughly **$7/month**.
Per child that is about Rs 2 per month, already under the Rs 5 signal.

### 7.4 Spend cap

A **$25/month hard cap** is enforced server-side. Approaching the cap emits an
alert. Crossing it disables LLM calls and the system falls back to the
deterministic planner. Sessions continue uninterrupted; only planning quality
degrades.

### 7.5 Failure fallback

If no plan has synced, the client falls back to a deterministic local rule:
repeat yesterday's plan, drop activities marked mastered, promote activities
marked struggled. **The session always runs, with or without a server.**

## 8. Content

### 8.1 Pedagogy

**Teaching at the Right Level.** Children are grouped by current ability, not
age. A 9-year-old who cannot recognise aksharas sits at the same level as a
6-year-old. Structure: level, then skill, then activity.

Two strands in v1: Telugu foundational literacy (akshara recognition, blending,
early sight words) and foundational numeracy (number sense 1 to 9, place value,
early operations).

### 8.2 Activity bank schema

```json
{
  "id": "tel.akshara.ka.trace",
  "level": 2,
  "skill": "akshara-recognition",
  "audio": "te/akshara_ka_trace.ogg",
  "teenScript": "...",
  "visual": "img/akshara_ka.webp",
  "durationMin": 4,
  "successCriteria": "3 of 4 correct"
}
```

`audio` is what the child hears. `teenScript` is Telugu text the teen reads
aloud. Both are human-authored.

### 8.3 Audio and assets ship inside the APK

Telugu prompts encode as **Opus in OGG, 24 kbps mono**, roughly 3 KB per second.
300 prompts averaging 5 seconds is about **4.5 MB**. Illustrations as WebP at
roughly 15 KB each add another 4.5 MB.

The entire content library therefore ships in the APK. No content download, no
CDN, no first-run wait on 2G, no Play Asset Delivery. The 2G constraint that
shapes sync does not apply to content, because content is static and it fits.

### 8.4 Human voice, not TTS

A six-year-old disengages from a synthetic voice long before a warm human one,
and low-end Telugu TTS coverage is unverified. Since audio fits in the APK, TTS
buys nothing.

The largest genuine cost in this project is recording several hundred Telugu
prompts with a native speaker who is good with children. Founder subsidy is
better spent there than on tokens.

### 8.5 Distribution

Play Store, plus a **sideloadable APK** on USB stick or SD card for centers
where a 25 MB download over 2G is unreasonable. Sideload is a first-class
requirement, not a fallback.

## 9. Safeguarding and DPDP

The strategy is data minimisation. Almost nothing is collected.

| Never collected | Collected |
|---|---|
| Photos, video, or voice recordings of children | Child first name + center-local ID (device only) |
| Location, contacts, device identifiers | Three-state activity result per child |
| Free text typed by anyone | Attendance |
| Any teen PII beyond a role ID | Consent record: guardian name and date |

The server sees **pseudonymous IDs only**. There is no child account, no login,
no phone number, no email address anywhere in the system.

### 9.1 Consent chain

Guardian signs paper, NGO supervisor records the fact of consent in the
supervisor view, the child ID activates. The **NGO is the accountable data
fiduciary**; this project is the processor. This is what makes the model legal
under India's DPDP Act, and it is why approach C is not optional.

### 9.2 Rules enforced in code

- **No messaging of any kind.** No chat, no comments, no free-text input field
  anywhere in the app. Designed out entirely rather than moderated.
- **No `CAMERA`, `RECORD_AUDIO`, or `ACCESS_FINE_LOCATION` in the manifest.** Not
  requested-and-unused, absent. A PreToolUse hook blocks any edit adding them.
- The teen is never the accountable adult. Each center has a named supervisor.
- AI output reaching a child is schema-constrained to human-written IDs.

### 9.3 Play policy

The app targets children, so Google Play Families policy applies: no ads, no
in-app purchases, published privacy policy, content rating submission. The data
minimisation posture makes all of these straightforward to satisfy.

## 10. Explicitly out of scope for v1

- **All payments.** With an NGO entry path, seats are invoiced offline. No UPI,
  no Play Billing, no purchase consent flow. Family-paid Rs 5 is a post-pilot
  question.
- **The content generation pipeline.** Gets its own spec. v1 authors the
  activity bank by hand.
- **Languages other than Telugu.** Architected for swap, not shipped.
- **Speech recognition of children.** Would require new consent and new audio
  handling. Deliberately deferred.

## 11. Development harness

Scoped to this repo's recurring work.

**`CLAUDE.md`** at root: stack, commands, layout, and three inviolable rules
stated at the top. *No AI-generated text reaches a child. Every feature works
with the radio off. No child PII leaves the device.* A nested
`content/CLAUDE.md` holds activity-authoring rules.

**Skills** (`.claude/skills/`)
- `new-activity` scaffolds a bank entry, audio script, image spec and test
- `planner-eval` runs the planner prompt against golden fixtures and scores plan
  quality, so prompt changes are measured rather than guessed
- `offline-check` drives the emulator with the radio off and verifies a feature

**Subagents** (`.claude/agents/`)
- `pedagogy-reviewer`, read-only, checks an activity against the TaRL rubric
- `telugu-reviewer` checks Telugu register, script correctness and child
  appropriateness of every string and audio script
- `apk-budget-auditor` checks a build against the 25 MB / 2s budget

**Hooks** (`.claude/settings.json`)
- `PostToolUse` on `content/activities/*.json`: schema validator, blocks on fail
- `PreToolUse`: blocks any manifest edit adding camera, microphone or location
  permission. The safeguarding tripwire.
- `Stop`: reminder to run detekt and unit tests

**Commands** `/session-run` launches a full session in the emulator.
`/cost-report` shows yesterday's spend against the $25 cap.

**MCPs** Neon/Postgres for database inspection, Figma for child-facing UI work.
Nothing that will not be used.

**CI** GitHub Actions: assemble, unit tests, activity schema validation, APK
size gate. The workflow is dry-run locally before its first push.

## 12. Testing

TDD throughout.

- **Unit:** sync queue, idempotency, deterministic fallback planner, activity
  schema validation, spend-cap logic.
- **Instrumented:** the full session flow on an emulator, including airplane
  mode.
- **Evals:** golden-fixture scoring of the lesson-planner prompt. A prompt change
  that lowers the score does not ship.

## 13. Open risks

| ID | Risk | Mitigation / test |
|---|---|---|
| R1 | Telugu TTS availability on low-end Android is unverified | Run `TextToSpeech.isLanguageAvailable(Locale("te","IN"))` on a real budget handset. Not needed for v1, but if present it becomes a cheap path to prototyping activities before recording them. |
| R2 | No NGO partner secured yet | Approach C blocks the pilot, not the build. Engineering proceeds; partner search runs in parallel. |
| R3 | Teen tutor turnover | Sessions are fully scripted, so handover cost is near zero by design. Measure during pilot. |
| R4 | Recording several hundred Telugu prompts is the largest real cost | Budget founder subsidy here first. Script all prompts before booking studio time. |
| R5 | Cold start and frame times on a 2 GB device are unproven | `apk-budget-auditor` gates every build. Test on real hardware, not only the emulator. |
| R6 | "Kalam" evokes a real person the project does not control | Never imply endorsement. Visual identity is a pen, not a portrait. Confirm no trademark conflict before Play submission. |

## 14. Success criteria for the pilot

1. 20 groups (roughly 100 children) run at least 40 sessions each.
2. Median session completion above 80 percent, measured as activities finished
   over activities planned.
3. Measurable level advancement on the TaRL ladder for at least half of enrolled
   children.
4. Teen tutors need no live support after their first two sessions.
5. Total AI spend stays under the $25/month cap.
