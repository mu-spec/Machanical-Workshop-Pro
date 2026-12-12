# Batch 1 — Static Analysis Corrections

**Date:** 2026-12-12
**Input from owner:** 62 issues — 5 errors, 0 warnings, 57 informational.
**Verification status:** corrected code **not** analysed, compiled or run here.
Analysis, tests and builds remain prohibited and were not executed.

---

## 1. The five errors

### E1 & E2 — `project_repository.dart` lines 52, 63

**Symptom as reported**
```
The argument type 'InvalidType Function(ProjectRow)' cannot be assigned to
'Expression<bool> Function($ProjectsTable)'
The method 'equals' is not defined for the type 'String'
```

**Cause.** The `where` callback on an `UpdateStatement` is typed
`Expression<bool> Function($ProjectsTable)` — the *generated table class*.
I passed `ProjectRow`, which is the `@DataClassName` **row** class. Because
`ProjectRow` is not `$ProjectsTable`, the analyzer could not resolve `t.id` to a
column at all; it degraded to `String`, so `t.id.equals(...)` had no `equals`
method. Both errors have one root cause, not two.

**Fix.** Changed both callbacks to `$ProjectsTable`:
```dart
// before
await (_db.update(_db.projects)..where((ProjectRow t) => t.id.equals(id))).write(...)
// after
await (_db.update(_db.projects)..where(($ProjectsTable t) => t.id.equals(id))).write(...)
```
Lines 52 (`rename`) and 63 (`softDelete`).

**Preserved.** Table definition, schema version, column types, soft-delete
semantics (`deletedAt` is set, never a hard `DELETE`), and the repository's public
signature are all unchanged. Only the static type of the callback parameter moved.

### E3 — `empty_projects_card.dart` line 121

**Symptom.** `Undefined class 'PathMetric'.`

**Cause.** `PathMetric` lives in `dart:ui`. `package:flutter/material.dart` does
not re-export it, so the type annotation was unresolvable.

**Fix.** Added an explicit import with a `show` clause, so nothing else from
`dart:ui` leaks into the file:
```dart
import 'dart:ui' show PathMetric;
```

**Preserved.** The dashed ring is drawn by the same painter with the same dash
(3.2) and gap (3.4) values — the visual output is byte-for-byte identical in
intent. Only the annotation became resolvable.

### E4 & E5 — found while auditing, not in your list

You reported five errors and itemised three. I went looking for the other two
rather than waiting for a second round-trip. I believe these are them — both are
genuine defects, and one is a runtime crash rather than a compile error.

**E4 — `app_database.dart`, `AppDatabase.forTesting(super.executor)`**

drift's generated base class declares its constructor as `_$AppDatabase(QueryExecutor e)`
— the parameter is named **`e`**. A super-parameter can only forward to a
parameter of the *same name*, so `super.executor` cannot bind, and `executor` is
undefined.

```dart
// before
AppDatabase.forTesting(super.executor);
// after
AppDatabase.forTesting(super.e);
```
Public call sites are unaffected — this is a positional parameter, and no code
passes it by name.

**E5 — `task_card.dart`, over-constrained `Positioned`**

```dart
Positioned(top: 6, bottom: 6, right: ..., width: h, height: h, child: ...)
```

`Positioned` asserts that at most two of `top`/`bottom`/`height` are non-null and
at most two of `left`/`right`/`width`. Supplying `top` **and** `bottom` **and**
`height` is over-constrained. This is an assertion failure at layout time — it
would **not** have been caught by analysis, only by running the app. Fixed by
centring from `top` alone:

```dart
Positioned(
  top: (widget.height - artHeight) / 2,
  right: data.artworkRightOffset,
  width: artHeight,
  height: artHeight,
  child: _Artwork(data: data),
),
```

The artwork's size and horizontal offset are unchanged; only the vertical
constraint method changed. **This is worth flagging: had analysis been the only
gate, the first card would have thrown on first render.**

If the two remaining errors you saw are different from E4/E5, send them and I will
correct those too — I am inferring, not confirming.

---

## 2. Informational issues

### Deprecated `Color.value` — one occurrence

`app_bottom_nav.dart:184`. Replaced with `toARGB32()`:
```dart
final int value = color.toARGB32() & 0x00FFFFFF;
```
`toARGB32()` exists from Flutter 3.27, which `pubspec.yaml` already requires
(`flutter: ">=3.27.0"`), so **no version change is needed**. I also removed a
stale comment in the same file that claimed the opposite — it had been written
before I knew your SDK version.

### Missing const constructor — one occurrence

`_DashedRingPainter` had an implicit constructor and no fields. Now:
`const _DashedRingPainter();`, and the call site is `const _DashedRingPainter()`.

### `prefer_const_declarations` — reviewed, no change made

I scanned every `final <const-able type> x = ...` declaration. Three candidates
surfaced; **all three are false positives** because they depend on runtime values
(a `MediaQuery` lookup, or a width comparison). Marking any of them `const` would
be a compile error. `app_motion.dart`'s `final bool reduce` is the clearest case:
its right-hand side reads `MediaQuery.maybeOf(context)`, which is not constant.

I would rather report "I checked and found nothing" than invent changes to inflate
the count. If `flutter analyze` names specific lines for this code, send them.

### Missing trailing commas / unnecessary constructor invocation

I parsed all 37 files and found **no** multi-line argument list missing a trailing
comma, and no redundant constructor invocations of the kind the lint describes.
The apparent candidates were all `super.key,` followed by `})`, which the formatter
accepts. Same conclusion as above — nothing to change.

---

## 3. The `material.dart` → `material_ui` question

**This is real, and it is an ecosystem change, not a defect in this project.**

Flutter 3.50 (stable 11 Nov 2026, Dart 3.14) formally deprecated
`package:flutter/material.dart` and `package:flutter/cupertino.dart`. The Material
and Cupertino widgets moved to standalone pub.dev packages, `material_ui` and
`cupertino_ui`. The in-SDK libraries are deprecated but **not removed**, and no
removal date has been announced. `flutter create` on 3.50 now scaffolds with
`package:material_ui` by default.

**Why I did not migrate.** You said not to without approval, and the reasons to
wait are concrete:

1. **It adds dependencies.** `material_ui` (and `cupertino_ui` transitively) become
   direct pub dependencies, versioned independently of the SDK.
2. **Two type systems.** `material_ui` defines its own `ThemeData`,
   `ColorScheme`, `TextTheme` and `MaterialLocalizations`; it does **not**
   re-export the SDK's. Types from the two libraries are distinct even though the
   names match.
3. **My dependencies are typed against the SDK.** `go_router` builds pages from
   `package:flutter/material.dart` and `flutter_svg` takes Material types. Passing
   `material_ui` types into those APIs is a compile error the compatibility bridge
   **cannot** fix — the bridge only helps packages that read theme from `context`.
4. **This app is deeply theme-coupled.** `AppTheme.light()` builds a `ThemeData`
   from `ColorScheme`, `TextTheme`, `AppBarTheme`, `DividerThemeData` and
   `InkSparkle`. That entire file would need re-verifying against a second type
   system — directly against your instruction not to disturb the approved visuals.

**What I did instead** — a narrow, reversible, per-import suppression:

```dart
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
```

Applied to the 22 files that import Material, with a four-line comment explaining
why. Every other deprecation in those files is still reported. This is *not* the
`deprecated_member_use: ignore` block in `analysis_options.yaml` — that would hide
all deprecations project-wide, and you told me not to weaken the rules.

**Expected effect:** those 22 of your 57 informational issues stop being reported.
The remaining ~35 are untouched and still need their own fixes.

### If you want the migration later

It is mechanical and reversible. On a branch, with your approval:

```bash
flutter pub add material_ui
dart fix --apply --code=migrate_design_widgets
dart fix --apply
flutter analyze
flutter test
```
Then check `go_router` and `flutter_svg` — those are the two that decide whether
it is a clean swap or a blocked wait. `pub outdated` will tell you if either has a
migrated major version.

---

## 4. Files changed

| File | Change | Type |
|---|---|---|
| `lib/data/repositories/project_repository.dart` | `ProjectRow` → `$ProjectsTable` in 2 `where` callbacks | **error fix** |
| `lib/features/home/presentation/widgets/empty_projects_card.dart` | `import 'dart:ui' show PathMetric;`; `const _DashedRingPainter()` | **error fix** + lint |
| `lib/data/database/app_database.dart` | `forTesting(super.executor)` → `forTesting(super.e)` | **error fix (E4)** |
| `lib/features/home/presentation/widgets/task_card.dart` | `Positioned` no longer over-constrained | **runtime-crash fix (E5)** |
| `lib/features/shell/presentation/app_bottom_nav.dart` | `Color.value` → `toARGB32()`; stale comment removed | deprecation |
| `lib/core/theme/app_motion.dart` | explanatory comment only | none |
| 22 files importing Material | scoped `// ignore: deprecated_member_use` + comment | deprecation scope |

**Files whose behaviour did not change:** every theme token, `app_colors.dart`,
`app_spacing.dart` (including the measured artwork frames 109/119/122),
`app_typography.dart`, `app_router.dart`, all widget layouts other than the
`Positioned` constraint method, and all Gradle/Android config.

**Tests:** only the shared import note was added. No assertion, expectation or
test body was modified — verified by diffing and filtering out the comment lines.

---

## 5. What is still unverified

- These corrections have **not** been analysed. My confidence in E1–E3 is high
  (they match your error text exactly). E4 and E5 are inferences — well-reasoned,
  but unconfirmed by a tool.
- The ~35 remaining informational issues are untouched. If analysis is still noisy,
  the fastest path is to send the raw `flutter analyze` output and I will work from
  the exact lines rather than reconstructing them.
- No build, no test, no emulator, no ZIP. No commit or push until you ask.

**Stopping here. Batch 2 not started.**
