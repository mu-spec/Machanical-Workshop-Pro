# Batch 5 — Android release build compatibility correction

**Date:** 14 December 2026
**Trigger:** the owner's release APK build failed at `:file_picker:checkReleaseAarMetadata`.
**Nature:** one dependency version correction, one gateway readability fix, one R8 rule; no feature, schema, test or SDK change.

---

## 1. What failed, and why

```
> Task :file_picker:checkReleaseAarMetadata FAILED
  Dependency 'androidx.lifecycle:lifecycle-runtime:2.8.7' …
  requires libraries and applications that depend on it to compile against
  version 36 or later of the Android APIs.
  :file_picker is currently compiled against android-34.
```

`file_picker` **8.3.7** (the version `^8.1.2` resolved to) hard-codes `compileSdk 34`
in its own `android/build.gradle`:

```groovy
android {
    compileSdk 34
    ...
}
```

`file_picker` pulls `flutter_plugin_android_lifecycle: ^2.0.22`, which resolves to
**2.0.35** in this app's lockfile. That plugin compiles with
`compileSdk = flutter.compileSdkVersion` (36 here) and depends on
`androidx.annotation:annotation:1.10.0` / `androidx.lifecycle:lifecycle-runtime:2.8.7`,
whose AAR metadata demands `compileSdk >= 36`. An app with `compileSdk = 36` cannot
depend on a library compiled against 34 when that library pulls 36-requiring
androidx artifacts — the build stops on the metadata check before compilation.

So the defect is **inside file_picker 8.x**, not in this app's Android config, which
was already correct (`compileSdk = 36`, `minSdk = 24`, `targetSdk = 36`, AGP 9.3.1,
Kotlin 2.4.20, Gradle 9.5.0).

---

## 2. The chosen version: `file_picker: ^10.3.10` → resolves 10.3.10

Verified against the published package archive (`pub.dev/api/archives/file_picker-10.3.10.tar.gz`,
sha256 `57d9a1dd…f7343`), not against documentation or changelog summaries alone.

### 2.1 The compileSdk fix

`android/build.gradle` in 10.3.10:

```groovy
android {
    compileSdk flutter.compileSdkVersion
    ...
    defaultConfig {
        minSdk 21
        ...
    }
```

`flutter.compileSdkVersion` is 36 in this app's Flutter SDK (3.50.3), so the plugin
now compiles against the same API level as the app. The changelog line that
introduces this is **10.3.3**: *"Updated compileSdk to use flutter.compileSdkVersion.
[#1842]"*.

### 2.2 Version survey (all from official pub.dev archives)

| Range | compileSdk | API | Environment | Verdict |
|---|---|---|---|---|
| 8.x (8.3.7) | **34** (hard-coded) | `FilePicker.platform.*` | Dart ≥3.4, Flutter ≥3.22 | **Fails the build** — the reported failure |
| 9.x | 34 | same | same | Same failure |
| 10.0–10.3.2 | 34 | same | same | Same failure |
| **10.3.3–10.3.10** | **`flutter.compileSdkVersion`** | same `FilePicker.platform.*` instance API | Dart ≥3.4, Flutter ≥3.22 | **Chosen: 10.3.10** |
| 10.3.11 | — | — | — | **Retracted** on pub.dev — never select |
| 11.0.x | `flutter.compileSdkVersion` | **BREAKING:** `FilePicker` static methods | Dart ≥3.4, Flutter ≥3.22 | Gateway rewrite + AGP 9 Kotlin-plugin hazard (§2.4) |
| 12.x | `flutter.compileSdkVersion` | static | Dart ≥3.10, Flutter ≥3.38 | **SDK upgrade — forbidden** |
| 13.x | same | static | Dart ≥3.10/3.11, Flutter ≥3.38/3.41 | **SDK upgrade — forbidden** |

10.3.10 is the **newest non-retracted 10.3.x**. `11.0.0` is a breaking API change, and
12.x/13.x require a Dart/Flutter SDK upgrade the owner has excluded.

### 2.3 Security and platform fixes carried by 10.3.10

Taken from the package's own `CHANGELOG.md`:

- **10.3.10** — reverted the accidental breaking changes from 10.3.9 (SemVer restore);
  **Apache Tika → 3.2.3** for CVE-2025-66516 and CVE-2025-54988 (critical XXE).
- **10.3.9** — Tika 3.2.3, Gradle 9 support.
- **10.3.8** — restores `ms[df]` URI handling (file selection returning null on some devices).
- **10.3.7** — Android file-type filtering now actually filters by selected MIME types.
- **10.3.6** — 16 KB page-size alignment.
- **10.3.3** — compileSdk → `flutter.compileSdkVersion`.

### 2.4 Why not 11.x, in detail

Two independent reasons, both verified in the archives:

1. **API break** (11.0.0): `FilePicker.pickFiles()` / `FilePicker.saveFile()` become
   static; `FilePicker.platform` — which `AndroidBackupFileGateway` is written
   against — no longer exists in that form. That is a gateway rewrite for a version
   that offers this app nothing the 10.3.x line does not, including the same Tika
   CVE fix.
2. **AGP 9 / built-in Kotlin hazard** (11.0.1+): `android/build.gradle` in 11.0.3:

   ```groovy
   def isAgp9OrAbove = com.android.Version.ANDROID_GRADLE_PLUGIN_VERSION… >= 9
   apply plugin: 'com.android.library'
   if (!isAgp9OrAbove) {
       apply plugin: 'org.jetbrains.kotlin.android'
   }
   ```

   This app's `android/gradle.properties` carries `android.builtInKotlin=false`
   (added by the Flutter migrator for AGP 9 compatibility with the rest of the
   plugin set). With AGP 9 and built-in Kotlin **off**, 11.0.1+ does not apply the
   Kotlin plugin itself and AGP does not compile its Kotlin sources — the
   `GeneratedPluginRegistrant` then cannot find `FilePickerPlugin`. That is the
   exact regression reported upstream for 11.0.0 (flutter_file_picker #1973), and
   10.3.10 is the recommended downgrade target in that issue. 10.3.10 **unconditionally**
   applies `apply plugin: 'org.jetbrains.kotlin.android'`, which is the form that
   works on this build.

   *Risk carried forward:* when the owner later enables built-in Kotlin
   (`android.builtInKotlin=true`), 10.3.10's unconditional Kotlin plugin will then
   conflict with AGP's built-in Kotlin. That is the moment to move to a plugin
   version that no longer applies KGP — recorded as TD-013.

### 2.5 Environment and transitive constraints (all satisfied by the locked versions)

`10.3.10` `pubspec.yaml`:

```
environment: sdk ">=3.4.0 <4.0.0", flutter ">=3.22.0"
dependencies:
  flutter_plugin_android_lifecycle: ^2.0.22   → locked 2.0.35  ✓
  plugin_platform_interface: ^2.1.8            → locked 2.1.8   ✓
  ffi: ^2.1.3                                  → locked 2.2.0   ✓
  path: ^1.9.0                                 → locked 1.9.1   ✓
  win32: ^5.9.0                                → locked 5.15.0  ✓
  cross_file: ^0.3.4+2                         → locked 0.3.5+5 ✓
  web: ^1.1.0                                  → locked 1.1.2   ✓
  dbus: ^0.7.11                                → NEW, 0.7.15    ✓
```

App environment floor is Dart `>=3.6.0`, Flutter `>=3.27.0` — satisfied.

`dbus 0.7.15` is new to the lockfile (8.x did not depend on it; 10.3.x adds it for
desktop portal support). Its own deps — `ffi ^2.0.0` (2.2.0), `xml >=6.6.1 <8.0.0`
(7.0.1), `args ^2.0.0` (2.7.0), `meta ^1.3.0` (1.19.0) — are all already locked to
compatible versions, so **no other lockfile entry moved**. Lockfile diff is exactly:
`file_picker 8.3.7 → 10.3.10` and `+ dbus 0.7.15`.

### 2.6 Android footprint of 10.3.10 (no permission, no exported component)

`android/src/main/AndroidManifest.xml` contains only the same `<queries>` block 8.3.7
had (`GET_CONTENT` with `*/*`); **no `uses-permission`, no Provider, no Activity, no
service**. `com.mr.flutter.plugin.filepicker.FilePickerPlugin` is the same class name
and channel. `proguard-rules.pro` ships Tika keep/dontwarn rules (see §3).

### 2.7 A behavioural difference worth stating: the extension filter

8.3.7's `getMimeTypes()` *skipped* an extension with no MIME mapping (logging
"is unsupported and will be ignored") and could end up with an empty filter; 10.3.10
*returns `*/*`* for the whole filter when any extension has no mapping
(`FileUtils.kt`, "is unsupported and will not be filtered").

`MimeTypeMap` has no entry for `mwp` (it is this app's own format), so **on Android
the picker chooser will offer all file types, not only `.mwp`.** That changes no
safety property: `BackupFormat.parse` decides whether a chosen file is a backup, and
every rejection path is unchanged.

`saveFile` in 10.3.10 derives the intent MIME type from the file name extension
(`getMimeTypeForBytes`) — `mwp` is unknown → `*/*`, which is what the 8.3.7 behaviour
was in effect too. The suggested filename (`workshop-backup-<stamp>.mwp`) is
unaffected.

---

## 3. R8 rule added: `-dontwarn javax.xml.stream.XMLStreamException`

10.3.10's Android plugin uses **Apache Tika 3.2.3** for MIME detection (8.3.7
shipped no Tika at all — this dependency arrives with the upgrade). Tika is needed
only inside `saveFile()`/`getFileExtension()`.

`tika-core 3.2.3` references `javax.xml.stream.XMLStreamException` from
`org.apache.tika.utils.XMLReaderUtils` (verified in the jar), and that class is not
in the Android runtime. file_picker's own consumer rules suppress
`XMLInputFactory` and `XMLResolver` but **not** `XMLStreamException`; upstream added
the missing line in **11.0.0** (flutter_file_picker PR #1968, closing #1828).

This app's release build enables R8 (`isMinifyEnabled = true`), so without the rule
the next failure after the metadata check would be:

```
ERROR: Missing classes detected while running R8.
ERROR: R8: Missing class javax.xml.stream.XMLStreamException
```

A single `-dontwarn` is added to `app/android/app/proguard-rules.pro`. It is the
minimal, upstream-identical remedy: Tika is reached only from the one `saveFile`
call site, and that call is wrapped in `try { … } catch (Throwable)` in the plugin
(`FileUtils.kt`) which falls back to `"*/*"`. The class is never loaded on the
success path.

---

## 4. What changed in the gateway (`android_backup_file_gateway.dart`)

No API adaptation was required: 10.3.10 keeps `FilePicker.platform.pickFiles(...)`
and `FilePicker.platform.saveFile(...)` with the same named parameters the gateway
already uses (`dialogTitle`, `fileName`, `type`, `allowedExtensions`, `bytes`,
`withData`, `allowMultiple`), the same `FilePickerResult.files`, and the same
`PlatformFile` (`name`, `size`, `bytes`, `path`). `10.0.0` made
`compressionQuality` default to 0 and deprecated `allowCompression`; the gateway
never passed either — confirmed by the diff, nothing to remove.

What *did* change is what `saveFile` returns. file_picker 8.x returned a synthetic
Downloads path, assembled on the Java side as
`Environment.getExternalStoragePublicDirectory(DIRECTORY_DOWNLOADS)/<name>`; 10.x
returns the chosen document's `Uri.getPath()` (10.2.0+: `finishWithSuccess(newUri.path)`),
e.g. `/document/primary:Download/workshop-backup-….mwp`.

The old line:

```dart
final String name = p.basename(Uri.tryParse(result)?.path ?? result);
```

parsed the result as a URI. Android's `Uri.getPath()` is **already decoded**, so a
user-chosen name containing `#`, `%` or a space would be incorrectly treated as URI
syntax by `Uri.parse` and truncated (`a#b.mwp` → basename `a`; confirmed with a small
Dart check against the 3.14 SDK). The corrected line:

```dart
final String name = p.basename(result);
```

string splitting only — the value is a display name for the confirmation line and is
never opened. It also handles both shapes (10.x SAF path and 8.x Downloads path) and
empty input, as verified.

Documentation comments in the file were corrected to match 10.3.10 behaviour: the
`FilePickerException`/API notes, the fact that the returned SAF path is not a
filesystem path, and the extension-filter caveat from §2.7. **No logic in
`exportBackup`'s failure branches, `importBackup`'s size/bytes/`path` fallback, or
any recovery-snapshot method changed.**

---

## 5. Files changed

| File | Change |
|---|---|
| `app/pubspec.yaml` | `file_picker: ^8.1.2` → `^10.3.10`, with the reason pinned in comments |
| `app/pubspec.lock` | `file_picker` 8.3.7 → 10.3.10 (sha256 `57d9a1dd…f7343`); `+ dbus 0.7.15` (sha256 `a48d5da2…f0383`, transitive) |
| `app/lib/data/repositories/android_backup_file_gateway.dart` | `Uri.tryParse(...)` → `p.basename(result)`; docs updated for 10.x return value and filter behaviour |
| `app/android/app/proguard-rules.pro` | `-dontwarn javax.xml.stream.XMLStreamException` (+ explanatory comment) |
| `docs/phase-01/batch-5-android-build-correction.md` | this report (new) |
| `docs/phase-01/technical-debt.md` | TD-012 (CupertinoIcons warning), TD-013 (file_picker 10.3.10 + built-in Kotlin) |
| `docs/phase-01/batch-5-completion-report.md`, `batch-5-progress.md` | one-line "superseded by 10.3.10" note on the old `file_picker: ^8.1.2` row |

**Not changed:** `app/android/app/build.gradle.kts`, `app/android/settings.gradle.kts`,
`app/android/gradle.properties`, `app/android/app/src/**`, `MainActivity.kt`, manifest,
`app/lib/**` other than the one gateway file, `app/test/**`, `app/tool/**`, DB schema,
`verify.yml`.

---

## 6. CupertinoIcons warning — investigated, no change made

The owner's build log raised the Flutter icon-tree-shaker notice:

```
Expected to find fonts for (MaterialIcons, packages/cupertino_icons/CupertinoIcons),
but found (MaterialIcons). This usually means you are referring to font families in
an IconData class but not including them in the assets section of your pubspec.yaml,
are missing the package that would include them, or are missing
"uses-material-design: true".
```

**Finding: nothing in this project references `CupertinoIcons`.** Verified —
`grep` across `app/lib`, `app/test`, `app/tool`, `pubspec.yaml` and every package and
dev package the lockfile resolves (102 `lib/` directories in the pub cache): **zero**
matches for `CupertinoIcons`; only `cupertino_icons`-the-package exists in the cache and
is **not** in `pubspec.yaml`/`pubspec.lock`. The app imports `package:flutter/material.dart`
and never imports `package:flutter/cupertino.dart`.

The warning is emitted by Flutter's own `icon_tree_shaker.dart` when reviewing every
`IconData` constant the kernel carries: Material's `Adaptive…` widgets and
`go_router` (which imports `package:flutter/cupertino.dart`, `pages/cupertino.dart`)
pull in Flutter's own `CupertinoIcons` constants, so Flutter sees a reference to the
`packages/cupertino_icons/CupertinoIcons` family that no font in the manifest provides.

Flutter's own docs say: add `cupertino_icons` to declare the font.
Flutter's own remediation is also satisfied by the tree shaker: it falls back to a
known default code point for this family (`_kKnownIconFontFallbackCodePoints`),
tree-shakes `MaterialIcons` as normal, and the build exits 0. The notice is `printStatus`
level — not an error, and not a failure.

### Decision: add nothing

- Adding `cupertino_icons` would introduce a new direct dependency and a bundled font
  to silence a notice about a family the app **never renders**.
- The app does not use `CupertinoIcons`. Verified.
- **No change.** `pubspec.yaml` was not touched for this. Recorded as TD-012, with the
  trigger for revisiting: if a future batch renders an actual `CupertinoIcons` glyph
  (or an adaptive Cupertino widget) on Android, add `cupertino_icons` then.

---

## 7. Verification performed (and what was *not*)

Per the owner's standing instruction, **no `flutter analyze`, `flutter test`,
`dart analyze`, `dart test`, `flutter build`, `flutter pub get`, `build_runner`,
emulator or CI run was executed.** Nothing below is claimed as a build or test result.

Executed only lightweight, source-level checks:

| Check | Result |
|---|---|
| `pubspec.yaml` parses as YAML; `dependencies.file_picker == ^10.3.10`; env floor unchanged | pass |
| `pubspec.lock` parses as YAML; still alphabetically ordered; 108 packages | pass |
| Lockfile diff vs HEAD: exactly `file_picker 8.3.7→10.3.10`, `+dbus 0.7.15`, nothing else moved | pass |
| Every `file_picker 10.3.10` and `dbus 0.7.15` constraint satisfied by the locked versions (§2.5 table) | pass |
| All direct deps in `pubspec.yaml` present in the lock with correct `dependency:` kind | pass |
| `file_picker 10.3.10` archive sha256 matches the `pub.dev` API value (`57d9a1dd…f7343`) | pass |
| 10.3.10 `android/build.gradle` → `compileSdk flutter.compileSdkVersion` (no 34) | pass |
| 10.3.10 manifest: only `<queries>`, zero `uses-permission` | pass |
| 10.3.10 Dart API surface vs the calls in `android_backup_file_gateway.dart`: `pickFiles`/`saveFile` named params, `FilePickerResult.files`, `PlatformFile.{name,size,bytes,path}` | pass by source reading |
| `p.basename` on the real return shapes (`/document/primary:Download/name.mwp`, spaces, `#`, `%`), empty/trailing-slash cases — run against Dart 3.14 SDK | pass (20/20 cases) |
| `android_backup_file_gateway.dart`: balanced brackets, ≤80-col non-comment lines (one pre-existing 85-col line untouched), `dart format` shows no change to any line I added | pass |
| `git diff --check` | clean |
| Tika 3.2.3 `XMLReaderUtils` really references `javax.xml.stream.XMLStreamException`; file_picker 10.3.10 rules do not `-dontwarn` it; 11.0.0's rules do | confirmed from the jars |

**Deliberately not executed by me — the owner verifies locally:**

1. `flutter pub get` (the lockfile already holds the resolved versions and hashes, so
   this should be a no-op; if pub rewrites anything, take pub's version over mine).
2. `flutter build apk --release` (or `appbundle`) — the actual goal of this correction.
3. `flutter test` → still 404 expected, no test file changed.
4. `flutter analyze` → expected clean; the only changed Dart file is the gateway.
5. On device: export, import, restore, restore-failure/recovery — the checklist in
   `docs/phase-01/batch-5-completion-report.md` §10.

---

## 8. Residual risks and what to watch in the owner's build

1. **`flutter pub get` resolves `dbus 0.7.15`** as written — the version and sha256
   came from the `pub.dev` API, not a local `pub get`. If pub picks a different
   0.7.x, let it; the lockfile entry is the one thing I could not produce by running
   pub.
2. **The R8 rule is required, not cosmetic.** If the owner's build still lists other
   missing classes (unlikely: I checked tika-core 3.2.3, commons-io 2.20.0 and
   slf4j-api 2.0.17 for external references and found none beyond
   `org.osgi`/`aQute.bnd` which file_picker's own rules already cover), add them
   from `missing_rules.txt` in the same block.
3. **`file_picker`'s own `-keep class org.apache.tika.** { *; }`** pulls Tika into the
   release APK's kept class set. That is file_picker's rule, not this app's; the
   upstream request to narrow it (#2195) is not in 10.3.10. No size measurement is
   claimed here.
4. **AGP 9 + built-in Kotlin.** 10.3.10 is right for `android.builtInKotlin=false`.
   If someone flips that flag to `true` while on 10.3.10, the plugin's unconditional
   `apply plugin: 'org.jetbrains.kotlin.android'` will clash with built-in Kotlin.
   That flag change is a separate migration (TD-013).
5. **`minSdk`.** file_picker 10.3.10 declares `minSdk 21`; the app is 24 — no change.

---

## 9. Commits (superseded in part by §10)

The compileSdk correction in §1–§8 was committed as
`fix(android): file_picker 10.3.10 for compileSdk 36 release build` — the seven
files in §5, application and docs only. It is carried on the application branch
on top of `4e47e35` (GitHub `main`) together with the security correction in
§10. The two workflow-related commits (`verify.yml` manual-only, the transfer
note) are **not** part of what is pushed, and no history was rewritten.

Where §1–§8 say `file_picker 10.3.10`, read §10: that pin did not survive the
day.

## 10. Security correction: CVE-2026-38093, and the final state

**14 December 2026.** The owner reported CVE-2026-38093 against the version this
report had chosen. Verified against the advisory (published 28 August 2026,
CVSS 3.3 low, GHSA-r2rg-pm28-j8gw): every `file_picker` release **through
10.3.10** is affected — `FileUtils.openFileStream()` builds a cache path from the
picked document's `DISPLAY_NAME` without sanitisation, so a malicious
ContentProvider returning `../../…` makes the app create files outside its cache
directory (issue #1967; fixed in commit `97e4c8d`, first released in
**11.0.2**). A known-vulnerable version is not retained, so the 10.3.10 pin is
withdrawn.

### Version survey under this app's fixed configuration

The binding constraint is not the SDK — it is the build: AGP 9.3.1,
`android.builtInKotlin=false`, `android.newDsl=false`, a custom root Gradle file,
Kotlin 2.4.20 applied by the app module only (no `subprojects` hook), minSdk 24 /
targetSdk 36 / compileSdk 36 unchanged.

| Candidate | CVE fixed? | Tika? | Works here without a build change? |
|---|---|---|---|
| 11.0.2 | yes | yes (would need an R8 rule of our own) | Not demonstrable. 11.0.1+ applies the Kotlin plugin only when `com.android.Version.ANDROID_GRADLE_PLUGIN_VERSION` reads below 9; under this build that value depends on which AGP copy wins the plugin's own `buildscript` classpath, and its five `.kt` files must compile for `GeneratedPluginRegistrant` to link. It cannot be shown from source, and proving it needs a build, which this pass does not run. |
| 11.0.3 | yes | no | Same gate as 11.0.2 — equally undemonstrable. |
| **13.6.3** | **yes** | **no** | **Yes, by construction.** It resolves `android_file_picker 2.4.1`, whose Gradle script reads the `android.builtInKotlin` property and applies `org.jetbrains.kotlin.android` itself when it is `false` — this app's exact configuration — and pins its own AGP 8.5.2 / KGP 1.8.22 classpath for `newDsl=false` custom-root projects, the scenario upstream #2170 confirmed fixed against a real affected project. |

Environment: 13.6.3 needs Dart >= 3.11 / Flutter >= 3.41; the toolchain is Dart
3.14.3 / Flutter 3.50.3. `flutter pub get` resolves cleanly — the
`resolution: workspace` field the 12.x/13.x line carries (11.x does not) is
accepted by pub for dependencies.

### What changed

| File | Change |
|---|---|
| `app/pubspec.yaml` | `file_picker: ^10.3.10` → `^13.6.3`; `cross_file: ^0.3.5+4` added to dev_dependencies (the fake `PlatformFile` in the new tests needs the `XFile` type). |
| `app/pubspec.lock` | Resolved by `flutter pub get`: added file_picker 13.6.3, android_file_picker 2.4.1, file_picker_platform_interface 4.5.0, file_picker darwin/linux/web, windows_file_picker, cross_file 0.3.5+5, ffi_leak_tracker; removed flutter_plugin_android_lifecycle 2.0.35 — the package whose compileSdk-36 requirement caused §1's failure; nothing depends on it any more. win32 5.15.0 → 6.4.0, required by windows_file_picker 2.2.0 (Windows-only, no Android effect). dbus stays, now via file_picker_linux. |
| `app/lib/data/repositories/android_backup_file_gateway.dart` | Rewritten for the 13.x static API: `FilePicker.saveFile` returns `Uri?` (null = cancel) and `FilePicker.pickFile` returns `PlatformFile?` (null = cancel; single selection — `pickFiles` is multi-select in 13.x and would have broken `.single`). Display name from the saved URI's decoded last path segment, control characters and separators stripped; never used as a path. Bounded read: the picker-reported size is checked before anything is opened, then the byte stream is consumed with a hard stop at `kBackupMaxBytes` — a lying provider or a growing document aborts as `tooLarge` mid-read, before `BackupFormat.parse` sees a byte. Recovery-snapshot methods untouched. |
| `app/android/app/proguard-rules.pro` | The `-dontwarn javax.xml.stream.XMLStreamException` block added in §3 is **removed**: its only justification was 10.3.10's Apache Tika, which 11.0.3 onward does not ship. The file is byte-identical to `4e47e35`. No R8 suppression of any kind is added — `android_file_picker` ships empty consumer rules. |
| `app/test/data/repositories/android_backup_file_gateway_test.dart` | New: 12 tests against a fake `FilePickerPlatform` — URI-to-display-name decoding (including a `#` that URI-as-path parsing would truncate), cancel to `cancelled`/null mappings, platform errors to `unwritable`/`unreadable`, the reported-size fast fail (proving the document is never opened), the mid-stream bound, and display-name sanitisation. The existing 404 tests are untouched; none of them referenced `file_picker`. |

No manifest change: `startActivity` for the SAF intents needs no `<queries>`
entry (the plugin's own merged manifest carries those), and no storage permission
exists to keep.

### Verification performed (and what was not)

Per the implementation-only instruction: **no `flutter analyze`, no test run, no
APK build, no CI.** What was checked: `flutter pub get` resolves (exit 0);
`dart format --output=none --set-exit-if-changed` clean on both Dart files
(parse-verified); `proguard-rules.pro` byte-identical to `4e47e35`; no residual
`FilePicker.platform` / `withData` / `FilePickerResult` references anywhere in
`lib/` or `test/`. The 12 new tests and the 404 existing tests are expected to
pass at the owner's milestone, which is where they will be run.

### Residual risks

- The new tests and the entire Android build are unexecuted here — the owner's
  `flutter test` / `flutter build apk --release` is the gate, as in §7.
- `android_file_picker`'s module-local AGP 8.5.2 / KGP 1.8.22 classpath is an
  upstream workaround — their words: temporary, not a permanent fix — for
  `newDsl=false` custom-root projects. It is the supported path for this
  configuration today and is tracked upstream at flutter/flutter#180137.
- Export success still means "the provider confirmed the write", not a read-back
  (unchanged from §4); restore validation remains the real integrity check.
