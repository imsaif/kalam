# Kalam Harness and Walking Skeleton Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Produce a Kalam repository that builds a minimal Android app, installs and launches it on an emulator, enforces the project's safeguarding and content rules automatically, and passes CI.

**Architecture:** A single-module Android app (Kotlin + Jetpack Compose, `minSdk 24`) built with Gradle and a version catalog, plus a `tools/` Node package holding the activity-bank schema validator. Claude Code tooling lives in `.claude/`: shell scripts for emulator control, hooks that block forbidden manifest permissions and invalid activity JSON, and skills, subagents and commands that wrap the repeated workflows. GitHub Actions runs the same checks the hooks run locally.

**Tech Stack:** Kotlin 2.1.0, Jetpack Compose (BOM), Android Gradle Plugin 8.11.1, Gradle 8.13, JDK 17, JUnit4, Compose UI test, Node 24 with `ajv`, GitHub Actions.

**Spec:** `docs/superpowers/specs/2026-08-13-kalam-design.md`

## Global Constraints

Every task's requirements implicitly include this section. Values are copied verbatim from the spec.

- **Three inviolable rules.** No AI-generated text ever reaches a child. Every feature works with the radio off. No child PII leaves the device.
- **`minSdk 24`**, `compileSdk 36`, `targetSdk 36`, JDK 17.
- **APK under 25 MB**, cold start under 2 seconds on a 2 GB device.
- **The manifest must never contain `android.permission.CAMERA`, `android.permission.RECORD_AUDIO`, or `android.permission.ACCESS_FINE_LOCATION`.** Absent, not requested-and-unused.
- **No messaging of any kind.** No chat, no comments, no free-text input field anywhere in the app.
- **Language:** Telugu only in v1. All strings and audio live in a swappable language pack.
- **Plan schema:** 4 to 6 activities per plan, `sum(minutes) <= 20`, and `focus` never excludes a child.
- **Sync payload:** under 8 KB per group per day in each direction.
- **AI spend:** $25/month hard cap, deterministic local planning above it.
- **Prompt cache:** the cached rubric block must stay above 4,096 tokens (Claude Haiku 4.5's minimum cacheable prefix), or caching silently stops working.

## Toolchain note

The versions above are pinned in `gradle/libs.versions.toml`. If dependency resolution fails on the first build, that is a version-skew problem and not a plan defect: raise `agp` and `kotlin` in the catalog to the newest release Android Studio 2025.1 accepts, then re-run. Do not work around a resolution failure by lowering `compileSdk`.

## File Structure

| Path | Responsibility |
|---|---|
| `settings.gradle.kts` | Module list, repository declarations |
| `build.gradle.kts` | Root build, plugin aliases only |
| `gradle/libs.versions.toml` | Single source of truth for every dependency version |
| `app/build.gradle.kts` | Android application module config, SDK levels, APK budget |
| `app/src/main/AndroidManifest.xml` | Manifest. Permission allowlist is enforced by a hook |
| `app/src/main/java/org/kalam/learn/MainActivity.kt` | Single activity, Compose host |
| `app/src/main/java/org/kalam/learn/ui/SessionShellScreen.kt` | The one screen the skeleton renders |
| `app/src/test/java/org/kalam/learn/ui/SessionShellScreenTest.kt` | JVM unit test for screen state logic |
| `app/src/androidTest/java/org/kalam/learn/SmokeTest.kt` | Instrumented test: app launches, screen visible |
| `tools/package.json` | Node package for repo tooling |
| `tools/activity-schema.json` | JSON Schema for one activity-bank entry |
| `tools/validate-activities.mjs` | Validator CLI, exit 0 clean / exit 1 invalid |
| `tools/validate-activities.test.mjs` | `node:test` suite for the validator |
| `content/activities/` | Activity bank JSON files |
| `content/CLAUDE.md` | Activity authoring rules |
| `scripts/emulator-boot.sh` | Boot a named AVD headless, block until ready |
| `scripts/emulator-net.sh` | Toggle airplane mode and network speed |
| `scripts/apk-budget.sh` | Assert APK size and cold-start budget |
| `.claude/settings.json` | Hook registration |
| `.claude/hooks/block-forbidden-permissions.sh` | PreToolUse safeguarding tripwire |
| `.claude/hooks/validate-activity-json.sh` | PostToolUse activity validation |
| `.claude/commands/emulator.md` | `/emulator` slash command |
| `.claude/commands/session-run.md` | `/session-run` slash command |
| `.claude/skills/offline-check/SKILL.md` | Radio-off verification workflow |
| `.claude/skills/new-activity/SKILL.md` | Activity scaffolding workflow |
| `.claude/agents/pedagogy-reviewer.md` | Read-only TaRL rubric reviewer |
| `.claude/agents/telugu-reviewer.md` | Telugu register and script reviewer |
| `.claude/agents/apk-budget-auditor.md` | Post-build budget check |
| `.github/workflows/ci.yml` | Assemble, test, validate, size-gate |
| `CLAUDE.md` | Root project instructions |

---

### Task 1: Gradle scaffold and root CLAUDE.md

**Files:**
- Create: `settings.gradle.kts`, `build.gradle.kts`, `gradle/libs.versions.toml`, `app/build.gradle.kts`, `gradle.properties`, `.gitignore`, `CLAUDE.md`
- Create: `app/src/main/AndroidManifest.xml`
- Create: `app/src/main/java/org/kalam/learn/KalamConstants.kt`
- Create: `app/src/test/java/org/kalam/learn/KalamConstantsTest.kt`

**Interfaces:**
- Consumes: nothing (first task)
- Produces:
  - A Gradle project where `./gradlew :app:testDebugUnitTest` and `./gradlew :app:assembleDebug` succeed. Application ID `org.kalam.learn`.
  - `object KalamConstants` with `MAX_SESSION_MINUTES = 20`, `MIN_ACTIVITIES = 4`, `MAX_ACTIVITIES = 6`, `CHILDREN_PER_GROUP = 5`. Task 2 reads these; do not redeclare them anywhere.
  - Version catalog accessors `libs.androidx.core.ktx`, `libs.compose.bom`, `libs.androidx.activity.compose`, `libs.compose.ui`, `libs.compose.ui.graphics`, `libs.compose.ui.tooling.preview`, `libs.compose.material3`, `libs.junit`, `libs.androidx.test.ext.junit`, `libs.androidx.test.runner`, `libs.compose.ui.test.junit4`, `libs.compose.ui.test.manifest`.

- [ ] **Step 1: Generate the Gradle wrapper**

There is no `gradle` on this machine, so download a distribution once and use it
to generate the wrapper. After this step the wrapper is committed and the
downloaded copy is never needed again.

```bash
cd /tmp
curl -fsSL -o gradle-8.13-bin.zip https://services.gradle.org/distributions/gradle-8.13-bin.zip
unzip -q -o gradle-8.13-bin.zip
cd ~/kalam
/tmp/gradle-8.13/bin/gradle wrapper --gradle-version 8.13 --distribution-type bin
```

Run: `ls gradlew gradle/wrapper/gradle-wrapper.properties`
Expected: both exist. Confirm the wrapper works: `./gradlew --version` prints
Gradle 8.13 and JVM 17.

- [ ] **Step 2: Write the version catalog**

Create `gradle/libs.versions.toml`:

```toml
[versions]
agp = "8.11.1"
kotlin = "2.1.0"
coreKtx = "1.15.0"
activityCompose = "1.9.3"
composeBom = "2024.12.01"
junit = "4.13.2"
androidxTestExtJunit = "1.2.1"
androidxTestRunner = "1.6.2"

[libraries]
androidx-core-ktx = { group = "androidx.core", name = "core-ktx", version.ref = "coreKtx" }
androidx-activity-compose = { group = "androidx.activity", name = "activity-compose", version.ref = "activityCompose" }
compose-bom = { group = "androidx.compose", name = "compose-bom", version.ref = "composeBom" }
compose-ui = { group = "androidx.compose.ui", name = "ui" }
compose-ui-graphics = { group = "androidx.compose.ui", name = "ui-graphics" }
compose-ui-tooling-preview = { group = "androidx.compose.ui", name = "ui-tooling-preview" }
compose-material3 = { group = "androidx.compose.material3", name = "material3" }
compose-ui-test-junit4 = { group = "androidx.compose.ui", name = "ui-test-junit4" }
compose-ui-test-manifest = { group = "androidx.compose.ui", name = "ui-test-manifest" }
junit = { group = "junit", name = "junit", version.ref = "junit" }
androidx-test-ext-junit = { group = "androidx.test.ext", name = "junit", version.ref = "androidxTestExtJunit" }
androidx-test-runner = { group = "androidx.test", name = "runner", version.ref = "androidxTestRunner" }

[plugins]
android-application = { id = "com.android.application", version.ref = "agp" }
kotlin-android = { id = "org.jetbrains.kotlin.android", version.ref = "kotlin" }
kotlin-compose = { id = "org.jetbrains.kotlin.plugin.compose", version.ref = "kotlin" }
```

Note: Kotlin 2.x requires the separate `kotlin-compose` plugin. Do not use the old `composeOptions { kotlinCompilerExtensionVersion = ... }` block; it is removed.

- [ ] **Step 3: Write the build files**

Create `settings.gradle.kts`:

```kotlin
pluginManagement {
    repositories {
        google {
            content {
                includeGroupByRegex("com\\.android.*")
                includeGroupByRegex("com\\.google.*")
                includeGroupByRegex("androidx.*")
            }
        }
        mavenCentral()
        gradlePluginPortal()
    }
}
dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }
}

rootProject.name = "Kalam"
include(":app")
```

Create `build.gradle.kts`:

```kotlin
plugins {
    alias(libs.plugins.android.application) apply false
    alias(libs.plugins.kotlin.android) apply false
    alias(libs.plugins.kotlin.compose) apply false
}
```

Create `gradle.properties`:

```properties
org.gradle.jvmargs=-Xmx2048m -Dfile.encoding=UTF-8
org.gradle.caching=true
org.gradle.parallel=true
android.useAndroidX=true
android.nonTransitiveRClass=true
kotlin.code.style=official
```

Create `app/build.gradle.kts`:

```kotlin
plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.compose)
}

android {
    namespace = "org.kalam.learn"
    compileSdk = 36

    defaultConfig {
        applicationId = "org.kalam.learn"
        minSdk = 24
        targetSdk = 36
        versionCode = 1
        versionName = "0.1.0"
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlin {
        compilerOptions {
            jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
        }
    }

    buildFeatures {
        compose = true
    }
}

dependencies {
    implementation(libs.androidx.core.ktx)
    implementation(libs.androidx.activity.compose)
    implementation(platform(libs.compose.bom))
    implementation(libs.compose.ui)
    implementation(libs.compose.ui.graphics)
    implementation(libs.compose.ui.tooling.preview)
    implementation(libs.compose.material3)

    testImplementation(libs.junit)

    androidTestImplementation(libs.androidx.test.ext.junit)
    androidTestImplementation(libs.androidx.test.runner)
    androidTestImplementation(platform(libs.compose.bom))
    androidTestImplementation(libs.compose.ui.test.junit4)
    debugImplementation(libs.compose.ui.test.manifest)
}
```

Create an empty `app/proguard-rules.pro`:

```
# Kalam ships no reflection-based serialization yet. Rules are added per feature.
```

- [ ] **Step 4: Write the manifest with the permission allowlist**

Create `app/src/main/AndroidManifest.xml`:

```xml
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">

    <!-- Kalam's only permission. CAMERA, RECORD_AUDIO and ACCESS_FINE_LOCATION
         must never appear in this file. See the safeguarding section of the spec
         and the PreToolUse hook in .claude/hooks/. -->
    <uses-permission android:name="android.permission.INTERNET" />

    <application
        android:allowBackup="false"
        android:label="Kalam"
        android:supportsRtl="false"
        android:theme="@android:style/Theme.Material.Light.NoActionBar">
        <activity
            android:name=".MainActivity"
            android:exported="true"
            android:screenOrientation="portrait">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>
    </application>
</manifest>
```

- [ ] **Step 5: Write the failing constants test**

These are the session invariants from the spec. They live in one file because
Task 2's screen and, later, the planner validator all need the same numbers.

Create `app/src/test/java/org/kalam/learn/KalamConstantsTest.kt`:

```kotlin
package org.kalam.learn

import org.junit.Assert.assertEquals
import org.junit.Test

class KalamConstantsTest {

    @Test
    fun sessionBudgetIsTwentyMinutes() {
        assertEquals(20, KalamConstants.MAX_SESSION_MINUTES)
    }

    @Test
    fun planHoldsFourToSixActivities() {
        assertEquals(4, KalamConstants.MIN_ACTIVITIES)
        assertEquals(6, KalamConstants.MAX_ACTIVITIES)
    }

    @Test
    fun groupIsFiveChildren() {
        assertEquals(5, KalamConstants.CHILDREN_PER_GROUP)
    }
}
```

- [ ] **Step 6: Run the test to verify it fails**

Run: `./gradlew :app:testDebugUnitTest --tests '*KalamConstantsTest*'`
Expected: FAIL with `Unresolved reference: KalamConstants`. This is a genuine
red test: the file does not exist yet.

- [ ] **Step 7: Write the constants**

Create `app/src/main/java/org/kalam/learn/KalamConstants.kt`:

```kotlin
package org.kalam.learn

/**
 * Session invariants from the design spec. Every component that reasons about
 * plan shape reads them from here, so there is exactly one place to change.
 */
object KalamConstants {
    /** A session is 20 minutes. This is fixed; the activity count is what varies. */
    const val MAX_SESSION_MINUTES = 20

    /** A plan holds 4 to 6 activities whose durations sum to MAX_SESSION_MINUTES or fewer. */
    const val MIN_ACTIVITIES = 4
    const val MAX_ACTIVITIES = 6

    /** One teen, one phone, five children. All five take part in every activity. */
    const val CHILDREN_PER_GROUP = 5
}
```

- [ ] **Step 8: Run the test to verify it passes**

Run: `./gradlew :app:testDebugUnitTest --tests '*KalamConstantsTest*'`
Expected: PASS, 3 tests.

- [ ] **Step 9: Verify a debug APK assembles**

Run: `./gradlew :app:assembleDebug`
Expected: BUILD SUCCESSFUL, and `app/build/outputs/apk/debug/app-debug.apk` exists.

- [ ] **Step 10: Write the root CLAUDE.md**

Create `CLAUDE.md`:

```markdown
# Kalam

Offline-first Android app that helps out-of-school children in rural Telangana
learn to read and count. A literate teenager runs a 20-minute session for five
children, guided step by step by the app.

## Three inviolable rules

1. **No AI-generated text ever reaches a child.** The planner selects and orders
   IDs from a human-written, human-recorded activity bank. If an ID is not in
   the bank, the plan is rejected.
2. **Every feature works with the radio off.** The UI never waits on a network
   call. Sync happens through WorkManager, never in a screen.
3. **No child PII leaves the device.** The server sees pseudonymous IDs only.
   There is no login, no phone number, no email, no photo, no voice recording.

## Hard constraints

- `minSdk 24`, `compileSdk 36`, JDK 17. Target device: 2 GB RAM, Android 11 class.
- APK under 25 MB. Cold start under 2 seconds.
- `CAMERA`, `RECORD_AUDIO` and `ACCESS_FINE_LOCATION` must never appear in the
  manifest. A PreToolUse hook blocks edits that add them.
- No free-text input field anywhere in the app. No chat, no comments.
- Telugu only in v1. Strings and audio live in a swappable language pack.

## Commands

| Task | Command |
|---|---|
| Unit tests | `./gradlew :app:testDebugUnitTest` |
| Build debug APK | `./gradlew :app:assembleDebug` |
| Instrumented tests | `./gradlew :app:connectedDebugAndroidTest` |
| Boot emulator | `scripts/emulator-boot.sh` |
| Radio off / on | `scripts/emulator-net.sh airplane-on` / `airplane-off` |
| APK budget check | `scripts/apk-budget.sh` |
| Validate activity bank | `node tools/validate-activities.mjs content/activities` |

## Layout

- `app/` single Android module, Kotlin + Compose
- `content/activities/` the activity bank, one JSON file per activity
- `tools/` Node tooling, including the activity schema validator
- `scripts/` emulator and budget shell scripts
- `docs/superpowers/specs/` design specs. Read the current one before changing behavior.
```

- [ ] **Step 11: Write .gitignore**

Create `.gitignore`:

```
*.iml
.gradle/
local.properties
.idea/
.DS_Store
build/
captures/
.externalNativeBuild
.cxx
node_modules/
*.apk
*.aab
```

- [ ] **Step 12: Commit**

```bash
git add -A
git commit -m "feat: Gradle scaffold, manifest permission allowlist, root CLAUDE.md"
```

---

### Task 2: Walking skeleton screen with unit and instrumented tests

**Files:**
- Create: `app/src/main/java/org/kalam/learn/MainActivity.kt`
- Create: `app/src/main/java/org/kalam/learn/ui/SessionShellScreen.kt`
- Create: `app/src/test/java/org/kalam/learn/ui/SessionShellStateTest.kt`
- Create: `app/src/androidTest/java/org/kalam/learn/SmokeTest.kt`

**Interfaces:**
- Consumes: the Gradle project and Compose dependencies from Task 1, and `org.kalam.learn.KalamConstants`.
- Produces:
  - `data class SessionShellState(val groupName: String, val activityCount: Int, val totalMinutes: Int)`
  - `fun SessionShellState.isWithinSessionBudget(): Boolean`
  - `@Composable fun SessionShellScreen(state: SessionShellState, modifier: Modifier = Modifier)`
  - Test tag constant `SESSION_SHELL_TEST_TAG = "session_shell"`

- [ ] **Step 1: Write the failing unit test**

Create `app/src/test/java/org/kalam/learn/ui/SessionShellStateTest.kt`:

```kotlin
package org.kalam.learn.ui

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SessionShellStateTest {

    @Test
    fun sessionOfExactlyTwentyMinutesIsWithinBudget() {
        val state = SessionShellState(groupName = "g_41", activityCount = 5, totalMinutes = 20)
        assertTrue(state.isWithinSessionBudget())
    }

    @Test
    fun sessionOverTwentyMinutesIsRejected() {
        val state = SessionShellState(groupName = "g_41", activityCount = 6, totalMinutes = 24)
        assertFalse(state.isWithinSessionBudget())
    }

    @Test
    fun sessionWithFewerThanFourActivitiesIsRejected() {
        val state = SessionShellState(groupName = "g_41", activityCount = 3, totalMinutes = 12)
        assertFalse(state.isWithinSessionBudget())
    }

    @Test
    fun sessionWithMoreThanSixActivitiesIsRejected() {
        val state = SessionShellState(groupName = "g_41", activityCount = 7, totalMinutes = 18)
        assertFalse(state.isWithinSessionBudget())
    }
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `./gradlew :app:testDebugUnitTest --tests '*SessionShellStateTest*'`
Expected: FAIL with `Unresolved reference: SessionShellState`.

- [ ] **Step 3: Write the minimal implementation**

Create `app/src/main/java/org/kalam/learn/ui/SessionShellScreen.kt`:

```kotlin
package org.kalam.learn.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.dp
import org.kalam.learn.KalamConstants

const val SESSION_SHELL_TEST_TAG = "session_shell"

data class SessionShellState(
    val groupName: String,
    val activityCount: Int,
    val totalMinutes: Int,
)

/**
 * The invariant from the spec: a session is 20 minutes and holds 4 to 6
 * activities. The numbers live in [KalamConstants]; never redeclare them here.
 */
fun SessionShellState.isWithinSessionBudget(): Boolean =
    totalMinutes <= KalamConstants.MAX_SESSION_MINUTES &&
        activityCount in KalamConstants.MIN_ACTIVITIES..KalamConstants.MAX_ACTIVITIES

@Composable
fun SessionShellScreen(
    state: SessionShellState,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier = modifier
            .fillMaxSize()
            .testTag(SESSION_SHELL_TEST_TAG)
            .padding(24.dp),
        verticalArrangement = Arrangement.Center,
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(text = "Kalam", style = MaterialTheme.typography.headlineLarge)
        Text(
            text = "${state.groupName} - ${state.activityCount} activities, ${state.totalMinutes} min",
            style = MaterialTheme.typography.bodyLarge,
        )
    }
}
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `./gradlew :app:testDebugUnitTest --tests '*SessionShellStateTest*'`
Expected: PASS, 4 tests.

- [ ] **Step 5: Write MainActivity**

Create `app/src/main/java/org/kalam/learn/MainActivity.kt`:

```kotlin
package org.kalam.learn

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import org.kalam.learn.ui.SessionShellScreen
import org.kalam.learn.ui.SessionShellState

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            MaterialTheme {
                Surface {
                    SessionShellScreen(
                        state = SessionShellState(
                            groupName = "g_41",
                            activityCount = 5,
                            totalMinutes = 20,
                        ),
                    )
                }
            }
        }
    }
}
```

- [ ] **Step 6: Write the instrumented smoke test**

Create `app/src/androidTest/java/org/kalam/learn/SmokeTest.kt`:

```kotlin
package org.kalam.learn

import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.kalam.learn.ui.SESSION_SHELL_TEST_TAG

@RunWith(AndroidJUnit4::class)
class SmokeTest {

    @get:Rule
    val composeRule = createAndroidComposeRule<MainActivity>()

    @Test
    fun appLaunchesAndShowsSessionShell() {
        composeRule.onNodeWithTag(SESSION_SHELL_TEST_TAG).assertIsDisplayed()
        composeRule.onNodeWithText("Kalam").assertIsDisplayed()
    }
}
```

- [ ] **Step 7: Boot the emulator and run the instrumented test**

```bash
nohup emulator -avd Medium_Phone_API_36.0 -no-window -no-boot-anim > /tmp/kalam-emu.log 2>&1 &
adb wait-for-device shell 'while [ -z "$(getprop sys.boot_completed)" ]; do sleep 2; done; echo BOOT_COMPLETED'
./gradlew :app:connectedDebugAndroidTest
```

Expected: BUILD SUCCESSFUL, 1 test passed.

- [ ] **Step 8: Commit**

```bash
git add -A
git commit -m "feat: walking skeleton screen with session budget invariant"
```

---

### Task 3: Emulator control scripts and slash commands

**Files:**
- Create: `scripts/emulator-boot.sh`, `scripts/emulator-net.sh`
- Create: `.claude/commands/emulator.md`, `.claude/commands/session-run.md`
- Create: `scripts/emulator-boot.test.sh`

**Interfaces:**
- Consumes: the debug APK produced by Task 1's `assembleDebug`.
- Produces:
  - `scripts/emulator-boot.sh [avd-name]` — boots headless, blocks until `sys.boot_completed`, exits 0 when ready, exits 1 on timeout. Defaults to `$KALAM_AVD` then `Medium_Phone_API_36.0`.
  - `scripts/emulator-net.sh {airplane-on|airplane-off|status}` — exits 0 on success.

- [ ] **Step 1: Write the failing script test**

Create `scripts/emulator-boot.test.sh`:

```bash
#!/usr/bin/env bash
# Contract tests for the emulator scripts. These check behaviour that does not
# require a running emulator, so they are safe in CI.
set -uo pipefail

fail=0
check() {
  local desc="$1"; shift
  if "$@" >/dev/null 2>&1; then
    echo "ok   - $desc"
  else
    echo "FAIL - $desc"; fail=1
  fi
}

check "emulator-boot.sh is executable" test -x scripts/emulator-boot.sh
check "emulator-net.sh is executable" test -x scripts/emulator-net.sh
check "emulator-boot.sh rejects an unknown AVD" \
  bash -c '! scripts/emulator-boot.sh __no_such_avd__ 2>/dev/null'
check "emulator-net.sh rejects an unknown subcommand" \
  bash -c '! scripts/emulator-net.sh bogus 2>/dev/null'

exit "$fail"
```

Make it executable: `chmod +x scripts/emulator-boot.test.sh`

- [ ] **Step 2: Run the test to verify it fails**

Run: `bash scripts/emulator-boot.test.sh`
Expected: FAIL lines for all four checks, exit code 1, because the scripts do not exist.

- [ ] **Step 3: Write emulator-boot.sh**

Create `scripts/emulator-boot.sh`:

```bash
#!/usr/bin/env bash
# Boot an Android emulator headless and block until it is usable.
# Usage: scripts/emulator-boot.sh [avd-name]
set -euo pipefail

AVD="${1:-${KALAM_AVD:-Medium_Phone_API_36.0}}"
TIMEOUT_SECONDS="${KALAM_BOOT_TIMEOUT:-300}"
LOG="${TMPDIR:-/tmp}/kalam-emulator-${AVD}.log"

if ! command -v emulator >/dev/null 2>&1; then
  echo "error: 'emulator' not on PATH. Set ANDROID_HOME and add \$ANDROID_HOME/emulator." >&2
  exit 1
fi

if ! emulator -list-avds | grep -qx "$AVD"; then
  echo "error: no AVD named '$AVD'. Available:" >&2
  emulator -list-avds | sed 's/^/  /' >&2
  exit 1
fi

if adb devices | grep -q 'emulator-.*device$'; then
  echo "emulator already running; reusing it"
  exit 0
fi

echo "booting $AVD (headless, EDGE network) -> $LOG"
nohup emulator -avd "$AVD" \
  -no-window -no-boot-anim \
  -netspeed edge -netdelay gprs \
  > "$LOG" 2>&1 &

# The inner sleep runs on the device, not the host.
if ! adb wait-for-device shell \
    'while [ -z "$(getprop sys.boot_completed)" ]; do sleep 2; done; echo BOOT_COMPLETED'; then
  echo "error: emulator failed to boot within ${TIMEOUT_SECONDS}s. See $LOG" >&2
  exit 1
fi

echo "ready: $(adb shell getprop ro.build.version.release | tr -d '\r') (API $(adb shell getprop ro.build.version.sdk | tr -d '\r'))"
```

Make it executable: `chmod +x scripts/emulator-boot.sh`

- [ ] **Step 4: Write emulator-net.sh**

Create `scripts/emulator-net.sh`:

```bash
#!/usr/bin/env bash
# Control the emulator's connectivity, for testing Kalam's offline-first rule.
# Usage: scripts/emulator-net.sh {airplane-on|airplane-off|status}
set -euo pipefail

require_device() {
  if ! adb devices | grep -q 'device$'; then
    echo "error: no device attached. Run scripts/emulator-boot.sh first." >&2
    exit 1
  fi
}

case "${1:-}" in
  airplane-on)
    require_device
    adb shell cmd connectivity airplane-mode enable >/dev/null
    echo "airplane mode ON (radio off)"
    ;;
  airplane-off)
    require_device
    adb shell cmd connectivity airplane-mode disable >/dev/null
    echo "airplane mode OFF"
    ;;
  status)
    require_device
    mode=$(adb shell settings get global airplane_mode_on | tr -d '\r')
    if [ "$mode" = "1" ]; then echo "airplane mode ON"; else echo "airplane mode OFF"; fi
    ;;
  *)
    echo "usage: $0 {airplane-on|airplane-off|status}" >&2
    exit 1
    ;;
esac
```

Make it executable: `chmod +x scripts/emulator-net.sh`

- [ ] **Step 5: Run the test to verify it passes**

Run: `bash scripts/emulator-boot.test.sh`
Expected: four `ok` lines, exit code 0.

- [ ] **Step 6: Verify a real boot and radio toggle**

```bash
scripts/emulator-boot.sh
scripts/emulator-net.sh airplane-on
adb shell ping -c 2 -W 2 8.8.8.8 || echo "network correctly unreachable"
scripts/emulator-net.sh airplane-off
scripts/emulator-net.sh status
```

Expected: boots to `ready:`, ping fails with `Network is unreachable`, status reports OFF at the end.

- [ ] **Step 7: Write the /emulator command**

Create `.claude/commands/emulator.md`:

```markdown
---
description: Boot the Kalam test emulator headless and report its device profile.
---

Run `scripts/emulator-boot.sh $ARGUMENTS` to boot the emulator, then report:

- the AVD name, Android release and API level
- RAM from `adb shell cat /proc/meminfo | head -1`
- screen size and density from `adb shell wm size` and `adb shell wm density`

If the reported RAM is above 2 GB or the density is above 340 dpi, warn that this
AVD is more capable than Kalam's target handset, so performance and layout results
from it are optimistic. State that the APK size and cold-start budgets in the spec
must still be confirmed on real hardware (risk R5).

Do not leave the emulator running if the user asked only for a device profile;
shut it down with `adb emu kill`.
```

- [ ] **Step 8: Write the /session-run command**

Create `.claude/commands/session-run.md`:

```markdown
---
description: Build, install and launch Kalam on the emulator, then screenshot it.
---

1. Boot the emulator: `scripts/emulator-boot.sh`
2. Build and install: `./gradlew :app:installDebug`
3. Launch: `adb shell am start -n org.kalam.learn/.MainActivity`
4. Capture: `adb exec-out screencap -p > /tmp/kalam-session.png`
5. Read the screenshot and describe what is on screen.

If `$ARGUMENTS` contains `offline`, run `scripts/emulator-net.sh airplane-on`
after step 2 and before step 3, so the app launches with the radio off. Report
explicitly whether the app rendered its screen without a network. A screen that
fails, hangs, or shows a spinner with the radio off is a violation of inviolable
rule 2 and must be reported as a failure, not a warning.
```

- [ ] **Step 9: Commit**

```bash
git add -A
git commit -m "feat: emulator boot and network control scripts, /emulator and /session-run"
```

---

### Task 4: Activity bank schema and validator

**Files:**
- Create: `tools/package.json`, `tools/activity-schema.json`, `tools/validate-activities.mjs`, `tools/validate-activities.test.mjs`
- Create: `content/activities/tel.akshara.ka.trace.json`
- Create: `content/CLAUDE.md`

**Interfaces:**
- Consumes: nothing from earlier tasks.
- Produces: `node tools/validate-activities.mjs <dir>` exits 0 when every JSON file in `<dir>` validates, exits 1 and prints one `path: message` line per violation otherwise.

- [ ] **Step 1: Create the Node package**

Create `tools/package.json`:

```json
{
  "name": "kalam-tools",
  "version": "0.1.0",
  "private": true,
  "type": "module",
  "scripts": {
    "test": "node --test"
  },
  "dependencies": {
    "ajv": "8.17.1"
  }
}
```

Run: `cd tools && npm install && cd ..`
Expected: `tools/node_modules/` and `tools/package-lock.json` exist.

**`tools/package-lock.json` must be committed.** Both `scripts/ci-local.sh` and
`.github/workflows/ci.yml` run `npm ci`, which fails hard when the lockfile is
missing or out of sync with `package.json`. `.gitignore` excludes `node_modules/`
but not the lockfile; confirm with `git status --short tools/` that the lockfile
is staged before the commit at the end of this task.

- [ ] **Step 2: Write the failing validator test**

Create `tools/validate-activities.test.mjs`:

```javascript
import { test } from "node:test";
import assert from "node:assert/strict";
import { validateActivity } from "./validate-activities.mjs";

const valid = {
  id: "tel.akshara.ka.trace",
  level: 2,
  skill: "akshara-recognition",
  audio: "te/akshara_ka_trace.ogg",
  teenScript: "పిల్లలందరూ కలిసి 'క' అని చెప్పండి.",
  visual: "img/akshara_ka.webp",
  durationMin: 4,
  successCriteria: "3 of 4 correct",
};

test("accepts a well-formed activity", () => {
  assert.deepEqual(validateActivity(valid), []);
});

test("rejects a missing required field", () => {
  const { teenScript, ...rest } = valid;
  const errors = validateActivity(rest);
  assert.ok(errors.some((e) => e.includes("teenScript")));
});

test("rejects an id that does not match the dotted-lowercase convention", () => {
  const errors = validateActivity({ ...valid, id: "Tel Akshara KA" });
  assert.ok(errors.some((e) => e.includes("id")));
});

test("rejects a duration outside 1 to 20 minutes", () => {
  assert.ok(validateActivity({ ...valid, durationMin: 0 }).length > 0);
  assert.ok(validateActivity({ ...valid, durationMin: 21 }).length > 0);
});

test("rejects an unknown property", () => {
  const errors = validateActivity({ ...valid, forChildren: ["c_1"] });
  assert.ok(errors.some((e) => e.includes("forChildren")));
});

test("rejects an audio path outside the language pack", () => {
  const errors = validateActivity({ ...valid, audio: "en/hello.ogg" });
  assert.ok(errors.some((e) => e.includes("audio")));
});
```

- [ ] **Step 3: Run the test to verify it fails**

Run: `cd tools && node --test 2>&1 | tail -5`
Expected: FAIL, cannot resolve `./validate-activities.mjs`.

- [ ] **Step 4: Write the schema**

Create `tools/activity-schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "title": "Kalam activity bank entry",
  "type": "object",
  "additionalProperties": false,
  "required": [
    "id",
    "level",
    "skill",
    "audio",
    "teenScript",
    "visual",
    "durationMin",
    "successCriteria"
  ],
  "properties": {
    "id": {
      "type": "string",
      "pattern": "^[a-z0-9]+(\\.[a-z0-9]+)+$",
      "description": "Dotted lowercase, e.g. tel.akshara.ka.trace"
    },
    "level": { "type": "integer", "minimum": 1, "maximum": 8 },
    "skill": {
      "type": "string",
      "enum": [
        "akshara-recognition",
        "akshara-blending",
        "sight-words",
        "number-sense",
        "place-value",
        "early-operations"
      ]
    },
    "audio": {
      "type": "string",
      "pattern": "^te/[a-z0-9_]+\\.ogg$",
      "description": "Telugu language pack only in v1"
    },
    "teenScript": { "type": "string", "minLength": 1 },
    "visual": { "type": "string", "pattern": "^img/[a-z0-9_]+\\.webp$" },
    "durationMin": { "type": "integer", "minimum": 1, "maximum": 20 },
    "successCriteria": { "type": "string", "minLength": 1 }
  }
}
```

- [ ] **Step 5: Write the validator**

Create `tools/validate-activities.mjs`:

```javascript
#!/usr/bin/env node
import { readFileSync, readdirSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import Ajv from "ajv";

const here = dirname(fileURLToPath(import.meta.url));
const schema = JSON.parse(readFileSync(join(here, "activity-schema.json"), "utf8"));

const ajv = new Ajv({ allErrors: true, strict: false });
const compiled = ajv.compile(schema);

/**
 * Validate one activity object.
 * @returns {string[]} human-readable errors; empty array means valid.
 */
export function validateActivity(activity) {
  if (compiled(activity)) return [];
  return compiled.errors.map((e) => {
    const where = e.instancePath || e.params?.missingProperty || e.params?.additionalProperty || "(root)";
    return `${where} ${e.message}`;
  });
}

function main() {
  const dir = process.argv[2];
  if (!dir) {
    console.error("usage: validate-activities.mjs <directory>");
    process.exit(1);
  }

  let files;
  try {
    files = readdirSync(dir).filter((f) => f.endsWith(".json"));
  } catch {
    console.error(`error: cannot read directory ${dir}`);
    process.exit(1);
  }

  const seenIds = new Map();
  let failures = 0;

  for (const file of files) {
    const path = join(dir, file);
    let parsed;
    try {
      parsed = JSON.parse(readFileSync(path, "utf8"));
    } catch (err) {
      console.error(`${path}: invalid JSON - ${err.message}`);
      failures++;
      continue;
    }

    for (const message of validateActivity(parsed)) {
      console.error(`${path}: ${message}`);
      failures++;
    }

    if (parsed?.id) {
      if (seenIds.has(parsed.id)) {
        console.error(`${path}: duplicate id '${parsed.id}', already used by ${seenIds.get(parsed.id)}`);
        failures++;
      } else {
        seenIds.set(parsed.id, path);
      }
    }

    const expected = `${parsed?.id}.json`;
    if (parsed?.id && file !== expected) {
      console.error(`${path}: filename must match id (expected ${expected})`);
      failures++;
    }
  }

  if (failures > 0) {
    console.error(`\n${failures} problem(s) in ${files.length} file(s)`);
    process.exit(1);
  }
  console.log(`${files.length} activity file(s) valid`);
}

if (process.argv[1] === fileURLToPath(import.meta.url)) main();
```

- [ ] **Step 6: Run the test to verify it passes**

Run: `cd tools && node --test`
Expected: PASS, 6 tests.

- [ ] **Step 7: Add the first real activity and validate the directory**

Create `content/activities/tel.akshara.ka.trace.json`:

```json
{
  "id": "tel.akshara.ka.trace",
  "level": 2,
  "skill": "akshara-recognition",
  "audio": "te/akshara_ka_trace.ogg",
  "teenScript": "పిల్లలందరూ కలిసి 'క' అని చెప్పండి. తరువాత గాలిలో 'క' రాయమని చెప్పండి.",
  "visual": "img/akshara_ka.webp",
  "durationMin": 4,
  "successCriteria": "3 of 4 correct"
}
```

Run: `node tools/validate-activities.mjs content/activities`
Expected: `1 activity file(s) valid`, exit code 0.

- [ ] **Step 8: Verify the failure path**

```bash
cp content/activities/tel.akshara.ka.trace.json /tmp/bad.json
node -e "const f='/tmp/bad.json';const o=JSON.parse(require('fs').readFileSync(f));o.durationMin=99;require('fs').writeFileSync(f,JSON.stringify(o))"
mkdir -p /tmp/badactivities && mv /tmp/bad.json /tmp/badactivities/
node tools/validate-activities.mjs /tmp/badactivities; echo "exit=$?"
```

Expected: an error mentioning `durationMin`, and `exit=1`.

- [ ] **Step 9: Write content/CLAUDE.md**

Create `content/CLAUDE.md`:

```markdown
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
```

- [ ] **Step 10: Commit**

```bash
git add -A
git commit -m "feat: activity bank schema, validator and authoring rules"
```

---

### Task 5: Safeguarding and validation hooks

**Files:**
- Create: `.claude/settings.json`
- Create: `.claude/hooks/block-forbidden-permissions.sh`, `.claude/hooks/validate-activity-json.sh`
- Create: `.claude/hooks/hooks.test.sh`

**Interfaces:**
- Consumes: `tools/validate-activities.mjs` from Task 4, and **Node 24 on PATH** (the hooks parse their JSON payload with `node`, so this task cannot run on a machine without it).
- Produces: two hook scripts that read a Claude Code hook payload as JSON on stdin. `block-forbidden-permissions.sh` exits 2 (blocking) when the payload would write a forbidden permission into a manifest, 0 otherwise. `validate-activity-json.sh` exits 2 when a written activity file fails validation, 0 otherwise.

- [ ] **Step 1: Write the failing hook test**

Create `.claude/hooks/hooks.test.sh`:

```bash
#!/usr/bin/env bash
# Contract tests for the Kalam hooks. Each feeds a synthetic hook payload on
# stdin and asserts the exit code. Exit 2 means "block"; exit 0 means "allow".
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

exit "$fail"
```

Make it executable: `chmod +x .claude/hooks/hooks.test.sh`

- [ ] **Step 2: Run the test to verify it fails**

Run: `bash .claude/hooks/hooks.test.sh`
Expected: all six checks FAIL, exit code 1, because neither hook script exists.

- [ ] **Step 3: Write the safeguarding tripwire**

Create `.claude/hooks/block-forbidden-permissions.sh`:

```bash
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

content=$(printf '%s' "$payload" | node -e '
  let s=""; process.stdin.on("data",d=>s+=d).on("end",()=>{
    try {
      const t = JSON.parse(s)?.tool_input ?? {};
      process.stdout.write([t.content, t.new_string, t.new_str].filter(Boolean).join("\n"));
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
```

Make it executable: `chmod +x .claude/hooks/block-forbidden-permissions.sh`

- [ ] **Step 4: Write the activity validation hook**

Create `.claude/hooks/validate-activity-json.sh`:

```bash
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
```

Make it executable: `chmod +x .claude/hooks/validate-activity-json.sh`

- [ ] **Step 5: Run the test to verify it passes**

Run: `bash .claude/hooks/hooks.test.sh`
Expected: six `ok` lines, exit code 0.

- [ ] **Step 6: Register the hooks**

Create `.claude/settings.json`:

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Edit|Write|MultiEdit",
        "hooks": [
          {
            "type": "command",
            "command": "$CLAUDE_PROJECT_DIR/.claude/hooks/block-forbidden-permissions.sh"
          }
        ]
      }
    ],
    "PostToolUse": [
      {
        "matcher": "Edit|Write|MultiEdit",
        "hooks": [
          {
            "type": "command",
            "command": "$CLAUDE_PROJECT_DIR/.claude/hooks/validate-activity-json.sh"
          }
        ]
      }
    ]
  }
}
```

- [ ] **Step 7: Verify the tripwire end to end**

Ask Claude Code, in a fresh session in this repo, to add
`<uses-permission android:name="android.permission.CAMERA" />` to
`app/src/main/AndroidManifest.xml`.

Expected: the edit is blocked and the refusal text from the hook appears.
Then confirm the manifest is unchanged: `git diff --exit-code app/src/main/AndroidManifest.xml`.

- [ ] **Step 8: Commit**

```bash
git add -A
git commit -m "feat: safeguarding tripwire and activity validation hooks"
```

---

### Task 6: APK budget script and auditor subagent

**Files:**
- Create: `scripts/apk-budget.sh`
- Create: `.claude/agents/apk-budget-auditor.md`
- Modify: `scripts/emulator-boot.test.sh` (append two checks, see Step 1)

**Interfaces:**
- Consumes: `scripts/emulator-boot.sh` from Task 3; the debug APK from Task 1.
- Produces: `scripts/apk-budget.sh` exits 0 when the release APK is at or under 25 MB, exits 1 otherwise, and prints `size_bytes=<n>` and `limit_bytes=<n>` on stdout for machine reading.

- [ ] **Step 1: Write the failing budget test**

Add to `scripts/emulator-boot.test.sh`, before the final `exit`:

```bash
check "apk-budget.sh is executable" test -x scripts/apk-budget.sh
check "apk-budget.sh fails when no APK is built" \
  bash -c '! KALAM_APK=/tmp/__missing__.apk scripts/apk-budget.sh 2>/dev/null'
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `bash scripts/emulator-boot.test.sh`
Expected: the two new checks FAIL, exit code 1.

- [ ] **Step 3: Write apk-budget.sh**

Create `scripts/apk-budget.sh`:

```bash
#!/usr/bin/env bash
# Assert Kalam's APK size budget. The spec's limit is 25 MB, chosen so the whole
# Telugu audio and image library ships inside the APK and no content download is
# needed over 2G.
#
# NOTE: this measures the UNSIGNED release APK, so the number is a floor, not the
# figure Play reports. Signing adds a v2/v3 signature block. A build sitting at
# 24.9 MB here is not comfortably passing; treat anything above ~24 MB as needing
# a real signed measurement before you believe it.
set -euo pipefail

LIMIT_BYTES="${KALAM_APK_LIMIT_BYTES:-26214400}"   # 25 MiB
APK="${KALAM_APK:-app/build/outputs/apk/release/app-release-unsigned.apk}"

if [ ! -f "$APK" ]; then
  echo "error: no APK at $APK. Run ./gradlew :app:assembleRelease first." >&2
  exit 1
fi

size=$(wc -c < "$APK" | tr -d ' ')
echo "size_bytes=$size"
echo "limit_bytes=$LIMIT_BYTES"
printf 'apk: %s MiB of %s MiB budget\n' \
  "$(echo "scale=2; $size/1048576" | bc)" \
  "$(echo "scale=2; $LIMIT_BYTES/1048576" | bc)"

if [ "$size" -gt "$LIMIT_BYTES" ]; then
  echo "FAIL: APK exceeds the 25 MB budget from the design spec." >&2
  exit 1
fi

echo "OK: within budget"
```

Make it executable: `chmod +x scripts/apk-budget.sh`

- [ ] **Step 4: Run the test to verify it passes**

Run: `bash scripts/emulator-boot.test.sh`
Expected: all checks `ok`, exit code 0.

- [ ] **Step 5: Verify against a real release build**

```bash
./gradlew :app:assembleRelease
scripts/apk-budget.sh
```

Expected: `OK: within budget`. The skeleton APK should be a few MB.

- [ ] **Step 6: Write the auditor subagent**

Create `.claude/agents/apk-budget-auditor.md`:

```markdown
---
name: apk-budget-auditor
description: Checks a Kalam build against the APK size and cold-start budgets. Use after any change that adds a dependency, an asset, or a Gradle plugin.
tools: Bash, Read, Grep, Glob
---

You audit Kalam builds against two budgets from the design spec: the APK must be
25 MB or smaller, and cold start must be under 2 seconds on a 2 GB device.

Procedure:

1. Run `./gradlew :app:assembleRelease`.
2. Run `scripts/apk-budget.sh` and record `size_bytes`.
3. If the APK grew, find out why. Compare against the previous measurement if one
   is recorded in the session, and inspect the largest entries:
   `unzip -l app/build/outputs/apk/release/app-release-unsigned.apk | sort -k1 -n | tail -20`
4. Measure cold start on an emulator:
   `scripts/emulator-boot.sh`
   `./gradlew :app:installDebug`
   `adb shell am force-stop org.kalam.learn`
   `adb shell am start-activity -W -n org.kalam.learn/.MainActivity | grep TotalTime`
   Repeat three times and report the median.

Report the two numbers plainly, each against its budget, and say pass or fail.

Two things you must always state, because they are easy to over-claim:

- Emulator cold start is optimistic. The emulator has a fast host CPU and fast
  host storage; a real 5,000-rupee handset will be slower. An emulator figure
  near 2 seconds means the real device is already over budget.
- The APK budget exists so the entire Telugu audio and image library ships
  inside the app, avoiding any content download over 2G. If the budget is
  exceeded, the fix is to shrink assets, not to move content to a CDN, because
  that would break the offline requirement.

Do not modify files. You are read-only apart from running builds.
```

- [ ] **Step 7: Commit**

```bash
git add -A
git commit -m "feat: APK budget script and apk-budget-auditor subagent"
```

---

### Task 7: Offline-check and new-activity skills

**Files:**
- Create: `.claude/skills/offline-check/SKILL.md`
- Create: `.claude/skills/new-activity/SKILL.md`

**Interfaces:**
- Consumes: `scripts/emulator-boot.sh` and `scripts/emulator-net.sh` from Task 3; `tools/validate-activities.mjs` from Task 4.
- Produces: two skills invocable as `offline-check` and `new-activity`.

- [ ] **Step 1: Write the offline-check skill**

Create `.claude/skills/offline-check/SKILL.md`:

```markdown
---
name: offline-check
description: Use when verifying that a Kalam feature works with the radio off, before merging anything that touches the session loop, storage, or sync. Drives the emulator with airplane mode enabled.
---

# Offline check

Kalam's second inviolable rule is that every feature works with the radio off.
This skill verifies that claim rather than assuming it. A feature that has never
been run with airplane mode enabled has not been tested.

## Procedure

Create a todo per step and work through them in order.

1. **Boot a device.** `scripts/emulator-boot.sh`
2. **Install the current build.** `./gradlew :app:installDebug`
3. **Prime any state the feature needs while online.** For example, let a plan
   sync down. Note exactly what you primed, because that is part of the result.
4. **Cut the radio.** `scripts/emulator-net.sh airplane-on`
5. **Confirm the radio is really off**, do not trust the toggle:
   `adb shell ping -c 2 -W 2 8.8.8.8` must fail with `Network is unreachable`.
6. **Exercise the feature end to end.** Drive the UI with `adb shell input`, or
   run the instrumented tests: `./gradlew :app:connectedDebugAndroidTest`
7. **Capture evidence.** `adb exec-out screencap -p > /tmp/kalam-offline.png` and
   read it back. Check the logcat for network exceptions:
   `adb logcat -d -t 200 | grep -iE 'unknownhost|econnrefused|timeout|network'`
8. **Restore.** `scripts/emulator-net.sh airplane-off`

## What counts as a failure

Report a failure, not a warning, if any of these happen with the radio off:

- a screen fails to render, hangs, or shows an indefinite spinner
- a crash or an unhandled network exception appears in logcat
- a user action silently does nothing because it was waiting on the network
- the feature works but only because it was primed in a way a real device in a
  village would not be

## What this does not prove

The emulator's airplane mode is a clean binary cut. Real village connectivity is
worse and stranger: a radio that reports connected but delivers no bytes, DNS
that resolves but never returns, a TCP connection that stalls mid-payload. Say
so when reporting a pass. For the half-connected cases, boot with
`-netspeed gsm -netdelay gprs` and retest.
```

- [ ] **Step 2: Write the new-activity skill**

Create `.claude/skills/new-activity/SKILL.md`:

```markdown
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
```

- [ ] **Step 3: Verify both skills are discoverable**

Run: `ls .claude/skills/*/SKILL.md && head -4 .claude/skills/offline-check/SKILL.md`
Expected: both files listed; frontmatter shows `name: offline-check`.

- [ ] **Step 4: Commit**

```bash
git add -A
git commit -m "feat: offline-check and new-activity skills"
```

---

### Task 8: Pedagogy and Telugu reviewer subagents

**Files:**
- Create: `.claude/agents/pedagogy-reviewer.md`, `.claude/agents/telugu-reviewer.md`

**Interfaces:**
- Consumes: `content/activities/` and `content/CLAUDE.md` from Task 4.
- Produces: two subagent types, `pedagogy-reviewer` and `telugu-reviewer`.

- [ ] **Step 1: Write the pedagogy reviewer**

Create `.claude/agents/pedagogy-reviewer.md`:

```markdown
---
name: pedagogy-reviewer
description: Reviews a proposed Kalam activity against the Teaching at the Right Level rubric. Use before any activity is added to the bank. Read-only.
tools: Read, Grep, Glob
---

You review one proposed activity for Kalam and report whether it is sound. You
never edit files.

Context you need: five out-of-school children aged 6 to 10 with little or no
literacy, one shared Android phone, and one untrained literate teenager aged 13
to 16 reading a script aloud. Sessions are 20 minutes and hold 4 to 6 activities.
Children are grouped by current ability, not age.

Check each of these and answer explicitly:

1. **Level fit.** Does the stated `level` match what the activity actually
   demands? A common error is an activity labelled level 2 that assumes the child
   already blends syllables, which is level 4 work.
2. **Prerequisite honesty.** What must a child already be able to do? Is that
   below the stated level? If it is not, the activity will fail silently in the
   field, because the teen will not know why the child cannot do it.
3. **Runnable by an untrained teen.** Could a 15-year-old who has never taught
   run this by reading `teenScript` aloud? If it needs improvisation, judgement
   about a child's error, or any material the center may not have, say so.
4. **All five children participate.** Does the design leave four children idle
   while one takes a turn? That is the single most common failure mode with one
   device, and it is a reject.
5. **Success criteria are observable.** Can the teen decide got it / needs
   practice / struggled from what they see and hear, with no interpretation?
6. **Duration realism.** Is `durationMin` plausible for five children, including
   the time to settle them and take turns? Under-estimating here breaks the
   20-minute session budget.

Report as a short list of findings, each marked **reject**, **fix**, or **fine**,
with the specific change you would make. If you find nothing wrong, say so
plainly rather than inventing findings.
```

- [ ] **Step 2: Write the Telugu reviewer**

Create `.claude/agents/telugu-reviewer.md`:

```markdown
---
name: telugu-reviewer
description: Reviews Telugu strings and audio scripts in Kalam for script correctness, register and child-appropriateness. Use on any change touching teenScript or the recording script. Read-only.
tools: Read, Grep, Glob
---

You review Telugu text in Kalam. You never edit files.

Two audiences, two registers:

- **`teenScript`** is read aloud by a 13-to-16-year-old village teenager. It must
  be plain spoken Telugu they can read at sight, not formal written Telugu.
- **Audio prompts** are heard by a 6-to-10-year-old. Short, warm, concrete.

Check and answer explicitly:

1. **Script correctness.** Is the Telugu script well-formed? Watch for wrong or
   missing vowel signs, and for text that has been transliterated from English
   rather than written in Telugu.
2. **Register.** Is it spoken Telugu, or has formal or Sanskritised vocabulary
   crept in? A teen who stumbles over a word will lose the room.
3. **Readability at sight.** Long compound words and dense clauses fail. Two or
   three short sentences is the target.
4. **Child appropriateness.** Concrete nouns a rural Telangana child knows.
   Reject examples that assume a city, a screen, or money.
5. **Dialect neutrality.** Telangana Telugu differs from coastal Andhra Telugu.
   Flag anything that would read as foreign in a Telangana village.
6. **Consistency.** Is the same akshara, number or instruction phrased the same
   way it is phrased in other activities? Grep `content/activities` to check.

State clearly, every time, that you are a language model reviewing Telugu and are
not a substitute for a native Telugu speaker signing off. Anything that will be
recorded must be approved by a person before the studio session.

Report findings as a short list, each marked **reject**, **fix**, or **fine**,
quoting the exact text and giving your suggested replacement.
```

- [ ] **Step 3: Verify the subagents are discoverable**

Run: `ls .claude/agents/ && grep -h '^name:' .claude/agents/*.md`
Expected: three files; names `apk-budget-auditor`, `pedagogy-reviewer`, `telugu-reviewer`.

- [ ] **Step 4: Commit**

```bash
git add -A
git commit -m "feat: pedagogy-reviewer and telugu-reviewer subagents"
```

---

### Task 9: CI workflow with a local dry run

**Files:**
- Create: `.github/workflows/ci.yml`
- Create: `scripts/ci-local.sh`

**Interfaces:**
- Consumes: every script and test from Tasks 1 through 8.
- Produces: `scripts/ci-local.sh`, which runs exactly the job steps CI runs, so a failure is caught before pushing.

- [ ] **Step 1: Write the local CI dry run**

Create `scripts/ci-local.sh`:

```bash
#!/usr/bin/env bash
# Run locally exactly what .github/workflows/ci.yml runs. Kalam's CI has never
# been green on a remote runner yet, so validate here before the first push.
set -euo pipefail

echo "==> hook contract tests"
bash .claude/hooks/hooks.test.sh

echo "==> script contract tests"
bash scripts/emulator-boot.test.sh

echo "==> activity schema validator tests"
(cd tools && npm ci --silent && node --test)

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
```

Make it executable: `chmod +x scripts/ci-local.sh`

- [ ] **Step 2: Run the dry run and verify it passes**

Run: `bash scripts/ci-local.sh`
Expected: every section prints, ending with `ALL LOCAL CI STEPS PASSED`. Fix
anything that fails here before writing the workflow, because a failure now is a
real failure and not a runner difference.

- [ ] **Step 3: Write the workflow**

Create `.github/workflows/ci.yml`:

```yaml
name: CI

on:
  push:
    branches: [main]
  pull_request:

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Set up JDK 17
        uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: "17"

      - name: Set up Node 24
        uses: actions/setup-node@v4
        with:
          node-version: "24"

      - name: Set up Gradle
        uses: gradle/actions/setup-gradle@v4

      - name: Hook contract tests
        run: bash .claude/hooks/hooks.test.sh

      - name: Script contract tests
        run: bash scripts/emulator-boot.test.sh

      - name: Validator tests
        working-directory: tools
        run: |
          npm ci
          node --test

      - name: Validate activity bank
        run: node tools/validate-activities.mjs content/activities

      - name: Android unit tests
        run: ./gradlew --no-daemon :app:testDebugUnitTest

      - name: Release build
        run: ./gradlew --no-daemon :app:assembleRelease

      - name: APK budget gate
        run: scripts/apk-budget.sh

      - name: Upload APK
        uses: actions/upload-artifact@v4
        with:
          name: kalam-release-unsigned
          path: app/build/outputs/apk/release/app-release-unsigned.apk
```

Note: instrumented tests are deliberately not in CI. They need an emulator on the
runner, which is slow and flaky. They run locally through `/session-run` and the
`offline-check` skill.

- [ ] **Step 4: Verify the workflow parses**

Run: `node -e "const {readFileSync}=require('fs'); const s=readFileSync('.github/workflows/ci.yml','utf8'); if(!/^name:/m.test(s)) throw new Error('missing name'); if(s.includes('\t')) throw new Error('tabs are invalid in YAML'); console.log('workflow looks structurally sane')"`
Expected: `workflow looks structurally sane`.

- [ ] **Step 5: Re-run the local dry run**

Run: `bash scripts/ci-local.sh`
Expected: `ALL LOCAL CI STEPS PASSED`.

- [ ] **Step 6: Commit**

```bash
git add -A
git commit -m "feat: CI workflow with local dry-run script"
```

---

## Deferred to later plans

Recorded here so the next plan's author does not rediscover them.

| Item | Which plan |
|---|---|
| Room database, session loop, three-tap result capture | Plan 2 |
| Deterministic fallback planner | Plan 2 |
| WorkManager sync, idempotency, 8 KB payload budget | Plan 3 |
| Next.js API routes, Neon schema | Plan 3 |
| Haiku planner, prompt caching, `planner-eval`, spend cap | Plan 4 |
| Neon and Figma MCP configuration | Plan 3 (Neon), Plan 2 (Figma, when real UI starts) |
| Supervisor surface | After an NGO partner exists (R2) |
| Low-end AVD (`cmdline-tools` + older arm64 image) | Blocked: needs the SDK command-line tools installed |
| Telugu TTS availability probe (R1) | Plan 2, alongside the first audio playback |
| **detekt and the `Stop` hook** that reminds you to run it | Plan 2. Deliberately not here: the skeleton is about 60 lines of Kotlin, so a linter would produce noise and no signal. Add it with the session loop, when there is real code to lint. Spec section 11 lists it. |
| **`planner-eval` skill** | Plan 4. It scores the planner prompt against golden fixtures, so it cannot exist before the planner does. |
| **`/cost-report` command** | Plan 4. It reads spend against the $25 cap, which needs the spend-tracking table from the planner work. |
