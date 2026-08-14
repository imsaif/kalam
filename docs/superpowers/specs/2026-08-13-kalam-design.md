# Kalam: Design Spec

**Date:** 2026-08-13
**Status:** Approved, ready for implementation planning
**Name:** Kalam, meaning "pen" in Telugu, Hindi and Urdu
**Android application ID:** `org.kalam.learn` *(provisional, see R6)*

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

An Android app, set up online and then usable indefinitely without a
connection, that turns an untrained literate teenager into an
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
| Connectivity | Intermittent 2G/3G, online briefly most days | **Setup may require a connection; sessions never do.** Once a centre is set up, it runs indefinitely offline and syncs opportunistically. Sync payload under 8 KB per group per day each way, plus content deltas of roughly 30 KB per new activity. |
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
2. The app walks the teen through 4 to 6 activities, one card at a time.
   Child-facing prompts play through the speaker. Teen-facing instructions sit
   above them.

   **All five children take part in every activity.** There is one phone and one
   teen, so activities are never run for a subset while the others wait.
   Differentiation happens *inside* a shared activity: the planner names which
   children get the harder turn, the longer turn, or the first attempt. A card
   might read "everyone claps the syllables; ask Ravi and Sita to say the word
   alone first." This is the only interaction model that works with one device.

3. **The session is 20 minutes and the planner must fit inside it.** Total
   session minutes is the fixed invariant; the number of activities is what
   varies. The planner chooses 4 to 6 activities whose durations sum to 20
   minutes or fewer, and the output schema enforces `sum(minutes) <= 20`. A plan
   that violates it is rejected and yesterday's plan repeats.
4. After each activity the teen taps one of three buttons per child: **got it /
   needs practice / struggled**. That is the only data entry in the product. No
   typing, and no literacy demand on the child.
5. The session ends. Results queue locally.
6. When signal next appears, results upload and tomorrow's plan comes down.

## 6. Architecture

### 6.1 Client

Native **Kotlin + Jetpack Compose**, `minSdk 24`. Not Flutter or React Native:
on a 2 GB handset, APK size, cold start and battery all favour native.

- **Room** for all local state (roster, plans, results, content index). Once a
  centre is set up, every session runs from local state alone.
- **WorkManager** for sync, both session data and content deltas. The UI never
  waits on a network call, and no session ever blocks on one.
- **MediaPlayer** over OGG/Opus audio held on device, whether bundled in the APK
  or synced later. No runtime TTS.
- **First run may require a connection**, to fetch the roster and any content
  beyond the bundled starter pack. This is the one point where the app is allowed
  to need the network, and it is a supervised setup step rather than something a
  teen encounters mid-session.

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

**Every group is planned in a single batched run, inside one cache window.**
This is a design requirement, not a scheduling preference. The default prompt
cache TTL is 5 minutes: the first call in a window pays a cache *write* at 1.25x
base price, and only subsequent calls within the window read at 0.1x. A cron
that trickled group plans out over an hour would pay the write premium on almost
every call, roughly tripling cost. The run therefore iterates all groups back to
back. If the run cannot finish inside 5 minutes at scale, switch the rubric
block to the 1-hour TTL (2x write, one write per hour) rather than letting the
window lapse.

## 7. The AI layer

### 7.1 The safety-defining rule

**The AI never generates text that reaches a child.** It receives yesterday's
results and emits a JSON array of activity IDs drawn from a fixed,
human-reviewed bank:

```json
{
  "group": "g_41",
  "activities": [
    { "id": "tel.akshara.ka.trace", "focus": ["c_3", "c_7"], "minutes": 4 },
    { "id": "num.count.1to5.stones", "focus": [], "minutes": 5 }
  ]
}
```

**`focus` never excludes anyone.** All five children do every activity; `focus`
names the children who get the harder turn, the extra repetition, or the first
attempt within that shared activity. An empty array means undifferentiated. This
is what makes the plan runnable on one phone with one teen.

The schema also enforces `sum(minutes) <= 20` and 4 to 6 activities per plan.

Every word a six-year-old hears was written and recorded by a human. The AI
decides sequence, pacing and emphasis only. This collapses the entire class of "the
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

Claude Haiku 4.5 is priced at $1 per million input tokens and $5 per million
output tokens.

| Component | Tokens | Cost per group per day |
|---|---:|---:|
| Pedagogy rubric + activity bank (cache **read**, 0.1x) | ~6,000 | $0.0006 |
| Yesterday's results | ~400 | $0.0004 |
| Plan output | ~600 | $0.0030 |
| **Daily total, per group** | | **~$0.004** |

Plus **one** cache write per nightly run, shared across every group in that run:
~6,000 tokens at 1.25x is $0.0075 (5-minute TTL), or $0.012 at the 1-hour TTL.

A 300-child pilot is 60 groups. One batched run per night:

| Line | Cost per night |
|---|---:|
| 1 cache write | $0.008 |
| 59 cache reads | $0.035 |
| 60 x (results + plan output) | $0.204 |
| **Total** | **~$0.25/night** |

That is about **$7.40/month** for 300 children, or roughly Rs 2 per child per
month, already under the Rs 5 signal.

**Caching is what makes this fit, and it fails silently if mishandled.** Two
constraints follow:

1. The batching requirement in section 6.3. Without it, most calls pay the
   write premium instead of the read price.
2. **The cached block must stay above 4,096 tokens.** That is Claude Haiku 4.5's
   minimum cacheable prefix, the highest of any current model. Below it nothing
   caches, no error is raised, and `cache_creation_input_tokens` simply returns
   0 while every call bills at full price. The rubric plus activity bank sits at
   roughly 6,000 tokens, so the margin is only about 1.5x. Trimming the activity
   bank could cross the floor without any visible failure. See R7.

Verify caching is live by asserting `cache_read_input_tokens > 0` on the second
and subsequent calls of every run. Treat a zero there as a build failure.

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

### 8.3 A bundled starter pack, then incremental sync

Telugu prompts encode as **Opus in OGG, 24 kbps mono**, roughly 3 KB per second.
300 prompts averaging 5 seconds is about **4.5 MB**. Illustrations as WebP at
roughly 15 KB each add another 4.5 MB.

**The APK ships a starter pack; everything after that arrives as deltas.**

An earlier version of this spec shipped the entire library inside the APK and
forbade content downloads outright. That was wrong, and the arithmetic shows why.
Content is the product here: activities get added continuously, and that is the
main ongoing work of the project. If the library lives only in the APK, every new
activity requires a Play Store release and a full re-download.

| Unit | Size | Time on EDGE at ~5 KB/s |
|---|---:|---:|
| One activity (5s Opus + one WebP) | ~30 KB | ~10 seconds |
| Ten activities | ~300 KB | ~1 minute |
| Full APK re-download | ~10 MB | ~35 minutes |

Per-activity sync is trivially cheap on 2G. Whole-app updates are not. Bundling
everything therefore made routine content updates effectively impossible for
exactly the users the offline constraint was meant to protect.

The design is therefore:

- **Bundled in the APK:** enough activities for a centre's first weeks, so a
  device that has never had a connection is still usable on day one. Measured
  app size is 0.62 MB against a 25 MB budget, so this costs almost nothing.
- **Synced as deltas:** every activity added afterwards, fetched per activity
  with its audio and image, resumable across a flaky link, verified by checksum.
- **Never required mid-session:** content the current plan references is
  guaranteed present before a session starts, or that activity is not planned.

### 8.4 Human voice, not TTS

A six-year-old disengages from a synthetic voice long before a warm human one,
and low-end Telugu TTS coverage is unverified. Recorded audio is small enough to
bundle and to sync incrementally, so TTS buys nothing.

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
  schema validation, spend-cap logic, plan-schema validation (`sum(minutes) <=
  20`, 4 to 6 activities, every `focus` ID present in the group).
- **Instrumented:** the full session flow on an emulator, including airplane
  mode.
- **Evals:** golden-fixture scoring of the lesson-planner prompt. A prompt change
  that lowers the score does not ship. Fixtures assert the schema constraints
  above, so a plan that overruns 20 minutes fails the eval rather than reaching
  a session.
- **Cost regression:** the nightly run asserts `cache_read_input_tokens > 0`
  after its first call, and a test fails if the rendered rubric plus activity
  bank drops below 5,000 tokens (R7).

## 13. Open risks

| ID | Risk | Mitigation / test |
|---|---|---|
| R1 | Telugu TTS availability on low-end Android is unverified | Run `TextToSpeech.isLanguageAvailable(Locale("te","IN"))` on a real budget handset. Not needed for v1, but if present it becomes a cheap path to prototyping activities before recording them. |
| R2 | No NGO partner secured yet | Partially blocking, and the split matters. **Unblocked:** the Android client, the session loop, the planner, sync, and the activity bank. Those depend on pedagogy and the device, not on the partner. **Blocked:** the supervisor surface (roster, consent records, attendance and progress views), whose requirements come from the partner's actual operating model, and every success criterion in section 14. Build the supervisor surface **last**, after a partner exists, so it is not built to imagined requirements. Partner search runs in parallel with client engineering. |
| R3 | Teen tutor turnover | Sessions are fully scripted, so handover cost is near zero by design. Measure during pilot. |
| R4 | Recording several hundred Telugu prompts is the largest real cost | Budget founder subsidy here first. Script all prompts before booking studio time. |
| R5 | Cold start and frame times on a 2 GB device are unproven | `apk-budget-auditor` gates every build. Test on real hardware, not only the emulator. |
| R6 | "Kalam" evokes a real person the project does not control, and `org.kalam.learn` asserts a domain the project does not own | Never imply endorsement; visual identity is a pen, not a portrait. Before the application ID is fixed, verify three things: `kalam.org` (or an alternative reverse-DNS domain actually owned), Play Store name collisions, and any existing Indian ed-tech product called Kalam. A published Android application ID cannot be changed, so treat `org.kalam.learn` as provisional until those checks pass. |
| R8 | **Setup now requires a connection.** A centre with no usable signal on setup day cannot be onboarded, where the previous all-in-the-APK design could be sideloaded and run cold. | Accepted deliberately: it buys per-activity content updates, which the bundled-only design made effectively impossible over 2G. Mitigations: the bundled starter pack means only the roster is strictly required at first run, so setup needs minutes of signal rather than an hour; and the sideload path stays a first-class requirement, so a supervisor can carry a configured device to a centre that has none. Watch during the pilot for centres that cannot be set up at all. |
| R9 | Content deltas over a flaky 2G link can arrive corrupt or half-written, and a session that references a half-synced activity would fail in front of five children | Fetch per activity, not per batch; verify each by checksum before marking it available; never plan an activity whose assets are not verified present. A partially synced bank must be indistinguishable from a smaller bank, never from a broken one. |
| R7 | Prompt caching silently stops working if the cached block drops below 4,096 tokens (Claude Haiku 4.5's minimum cacheable prefix) | No error is raised; cost roughly triples with no visible symptom. Assert `cache_read_input_tokens > 0` on every run after the first call, and add a test that fails if the rendered rubric plus activity bank falls below 5,000 tokens. See section 7.3. |

## 14. Success criteria for the pilot

1. 20 groups (roughly 100 children) run at least 40 sessions each.
2. Median session completion above 80 percent, measured as activities finished
   over activities planned.
3. Measurable level advancement on the TaRL ladder for at least half of enrolled
   children.
4. Teen tutors need no live support after their first two sessions.
5. Total AI spend stays under the $25/month cap.
