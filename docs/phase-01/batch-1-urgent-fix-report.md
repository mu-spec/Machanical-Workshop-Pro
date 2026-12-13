# Phase 01 — Batch 1: Urgent Targeted Verification Fix

**Scope:** exactly the 2 compilation errors, the recursive helper and the 7 analyzer diagnostics
reported. **No suite rewrite. No visual change. No test deleted, skipped or weakened.**

Nothing below is claimed as passing. I did not run `flutter analyze`, `flutter test`, any build or an
emulator. Static inspection and type review only.

---

## 1. Compilation errors — 2

### `home_refinements_test.dart:85` and `:88`

```diff
   tester.view.padding = FakeViewPadding(
-    bottom: (bottomInset * _dpr).round(),
+    bottom: (bottomInset * _dpr).roundToDouble(),
   );
   tester.view.viewPadding = FakeViewPadding(
-    bottom: (bottomInset * _dpr).round(),
+    bottom: (bottomInset * _dpr).roundToDouble(),
   );
```

**Cause.** `double.round()` returns `int`, and `FakeViewPadding.bottom` is a `double` — hence
`argument_type_not_assignable` at both sites. `roundToDouble()` returns `double` and keeps the same
rounding behaviour, so the inset semantics are unchanged.

**Other viewport arguments verified — no further changes needed:**

| Argument | Required type | Present | Verdict |
|---|---|---|---|
| `FakeViewPadding.zero` | `FakeViewPadding` | static const | ✓ |
| `FakeViewPadding(bottom:)` | `double` | `roundToDouble()` | ✓ fixed |
| `tester.view.physicalSize` | `Size` | `Size(double, double)` | ✓ |
| `tester.view.devicePixelRatio` | `double` | `_dpr` declared `const double` | ✓ |
| `MediaQueryData.devicePixelRatio` | `double` | `_dpr` | ✓ |
| `MediaQueryData.viewPadding` / `.padding` | `EdgeInsets` | `EdgeInsets.only(bottom: double)` | ✓ |
| `MediaQueryData.textScaler` | `TextScaler` | `TextScaler.linear(double)` | ✓ |
| `MediaQueryData.size` | `Size` | `Size(width, height)` | ✓ |

`app_bottom_nav_test.dart` never used `FakeViewPadding`, so it had neither error.

---

## 2. Infinite recursion — fixed

```diff
   tester.view.devicePixelRatio = dpr;
   addTearDown(tester.view.reset);
-  await _pumpHost(tester, textScale: textScale, width: width, current: current);
+  // Builds the _host() tree. This line previously called _pumpHost itself,
+  // which recursed until the stack overflowed (~6600 frames).
+  await tester.pumpWidget(
+    _host(textScale: textScale, width: width, current: current),
+  );
+  await tester.pump();
```

**Cause.** When I converted the eight `pumpWidget(_host(...))` call sites to `_pumpHost(...)` with a
regex pass, the rewrite also matched the *body* of `_pumpHost` — which itself contained
`pumpWidget(_host(...))`. The helper became self-recursive. The ~6,600 frames you observed is that
loop unwinding.

**Preserved:** viewport configuration (`physicalSize`, `devicePixelRatio`), the `addTearDown(reset)`,
text scaling, `current` section, the viewport assertion, and every existing assertion in the file.
**`_host()` is now genuinely used** — reference count 3 (1 declaration + 1 doc mention + 1 call).

**Recursion audit of every other helper, both test files:**

| Helper | Self-reference | Indirect cycle |
|---|---|---|
| `_pumpHost` | none (was the defect) | calls `_host` only, which calls nothing |
| `_host` | none | leaf |
| `_pumpFitted` | none | calls `_wrap` only |
| `_wrap` | none | leaf |
| `_expectViewport` | none | leaf |
| `_noop`, `_noopSection` | none | leaf |

No other cycle exists.

---

## 3. Analyzer diagnostics — 7

| # | Location | Diagnostic | Correction |
|---|---|---|---|
| 1 | `home_refinements_test.dart:85` | compilation | `round()` → `roundToDouble()` |
| 2 | `home_refinements_test.dart:88` | compilation | `round()` → `roundToDouble()` |
| 3 | `home_header.dart:116` | `prefer_const_constructors` | `Text(` → `const Text(` |
| 4 | `home_header.dart:156` | `prefer_const_constructors` | `Text(` → `const Text(` |
| 5 | `home_refinements_test.dart:336` | `require_trailing_commas` | `expect(...)` reformatted across lines with a trailing comma |
| 6 | `home_refinements_test.dart:338` | `require_trailing_commas` | same |
| 7 | `app_bottom_nav_test.dart:41` | `unused_element` | resolved by fix #2: `_host` is now called |

**On the two `const Text` sites.** Both are legal only because of the previous round's change:
`taglineStyle` is a `const TextStyle` and `_tagline` is a `static const String`, so the whole `Text` is
a compile-time constant. If either reverted to `final`, these would become errors rather than lints —
the two declarations are coupled and should stay that way.

---

## 4. Exact diff

Three files, `20 insertions(+), 9 deletions(-)`. Full diff is in the commit message and reproduced
verbatim below.

```diff
--- a/app/lib/features/home/presentation/widgets/home_header.dart
+++ b/app/lib/features/home/presentation/widgets/home_header.dart
@@ -113,7 +113,7 @@ class HomeHeader extends StatelessWidget {
             SizedBox(height: compact ? 3 : 4),
             if (inline)
-              Text(
+              const Text(
                 _tagline,
@@ -153,7 +153,7 @@ class HomeHeader extends StatelessWidget {
                 SizedBox(height: compact ? 5 : 6),
-                Text(
+                const Text(
                   _tagline,

--- a/app/test/features/home/home_refinements_test.dart
+++ b/app/test/features/home/home_refinements_test.dart
@@ -82,10 +82,10 @@ Future<void> _pumpFitted(
   tester.view.padding = FakeViewPadding(
-    bottom: (bottomInset * _dpr).round(),
+    bottom: (bottomInset * _dpr).roundToDouble(),
   );
   tester.view.viewPadding = FakeViewPadding(
-    bottom: (bottomInset * _dpr).round(),
+    bottom: (bottomInset * _dpr).roundToDouble(),
   );
@@ -332,10 +332,16 @@ void main() {
-            expect(tagRect.overlaps(notif), isFalse,
-                reason: 'tagline must not cross the notifications action');
-            expect(tagRect.overlaps(settings), isFalse,
-                reason: 'tagline must not cross the settings action');
+            expect(
+              tagRect.overlaps(notif),
+              isFalse,
+              reason: 'tagline must not cross the notifications action',
+            );
+            expect(
+              tagRect.overlaps(settings),
+              isFalse,
+              reason: 'tagline must not cross the settings action',
+            );

--- a/app/test/features/shell/app_bottom_nav_test.dart
+++ b/app/test/features/shell/app_bottom_nav_test.dart
@@ -30,7 +30,12 @@ Future<void> _pumpHost(
   addTearDown(tester.view.reset);
-  await _pumpHost(tester, textScale: textScale, width: width, current: current);
+  // Builds the _host() tree. This line previously called _pumpHost itself,
+  // which recursed until the stack overflowed (~6600 frames).
+  await tester.pumpWidget(
+    _host(textScale: textScale, width: width, current: current),
+  );
+  await tester.pump();
```

---

## 5. Static verification performed

- Whole-tree reparse, 42 Dart files: **0 syntax errors**; all three changed files clean individually.
- Every `FakeViewPadding` and viewport argument checked against its required type (table in §1).
- Self-reference scan across all helpers in both test files: **one found (`_pumpHost`), fixed; none
  remaining.**
- `_host` reference count: 3. `_pumpHost`: 9. No unused top-level elements remain in either test file.
- Zero new `// ignore:` lines; no suppression introduced.
- Diff is 3 files / 20 insertions / 9 deletions — no unrelated edits.

---

## 6. Unresolved / what to watch

1. **I cannot enumerate the analyzer's remaining diagnostics** without running it. I corrected exactly
   the 7 reported and verified the types of every adjacent argument, but if a further
   `require_trailing_commas` site exists I cannot see it. Send line numbers and they go in immediately.
2. **The nav test's 38 cases were never actually exercised** — the stack overflow killed the file
   before any assertion ran. So that file's content is unproven as well as unfixed-until-now; its first
   real run is this one.
3. **The `const Text` sites are coupled to `const taglineStyle` and `const _tagline`.** If either is
   later made `final`, those become compile errors.
4. No production behaviour changed in this round: the two `const` keywords are semantically identical
   widgets, and the other five edits are confined to test files.
