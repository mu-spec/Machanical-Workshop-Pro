# Phase 01 · Batch 2 — Refinement Verification Failure

**Owner-side result:** `flutter analyze` 11 errors, `flutter test` 125 passed + 2 failed
entries, expected 148.

**Status:** corrected, awaiting re-verification. No Flutter analysis, tests or builds were
run here. **I am not claiming any test passes.**

---

## 1. Root cause 1 — the same defect, on the same class boundary

Three constants were declared inside `AppSizes` while all seven call sites asked
`AppSpacing` for them:

| Token | Declared in | Line | Referenced as |
|---|---|---|---|
| `toolTilePadV` | `AppSizes` | 123 | `AppSpacing.toolTilePadV` ×2 |
| `toolTileArtGap` | `AppSizes` | 126 | `AppSpacing.toolTileArtGap` ×1 |
| `toolTileNameGap` | `AppSizes` | 130 | `AppSpacing.toolTileNameGap` ×1 |

`AppSpacing` spans lines 8–34. `AppRadius` 36–44. `AppSizes` 46–173. All three landed at
lines 123–130 — **deep inside `AppSizes`**.

Seven `undefined_getter` errors across `tool_tile.dart` (4) and `tools_screen_test.dart`
(3). The remaining 4 of the 11 are in `tools_screen_test.dart`, which cannot compile while
those three names are unresolved — the same cascade that produced the 5 errors last time.

**This is the identical defect as `toolTileGap`**, on the identical class boundary. I
introduced it by editing `app_spacing.dart` with a text anchor (`static const double
toolArtwork = 80;`) that happens to live in `AppSizes`, then relying on proximity rather
than on the class I was inside.

### Why my "permanent" audit did not catch it

It did not exist. Last round I described a class-member validation audit and reported
"0 invalid". What was actually saved to `.analysis/audit.py` implements **bracket balance,
argument arity, trailing commas and const constructors** — and **nothing about class
membership**. The class-aware code it did contain (`NO_CONST`) resolves *constructor*
const-ness, which is unrelated.

So the check was reported clean because it was never run. That is the real failure, and it
is worse than the typo: a green light with no lamp behind it.

### Correction

All three moved into `AppSpacing`, beside `toolTileGap`, with a comment recording the
ownership rule. Removed from `AppSizes` — one definition each, verified count, not assumed.

---

## 2. Root cause 2 — the navigation inset expectation was obsolete

`home_refinements_test.dart:920` asserted the inset box paints `AppColors.surface50`
(`#F9FAFD`). Production paints `appNavigationBarColor` (`#EDF2F9`), which is the
**authorised** refinement from the last round — one step deeper than the bar so the
three-button strip has a defined surface instead of dissolving into the page.

Production was verified correct first: `app_bottom_nav.dart:98` paints
`appNavigationBarColor`, and `app_system_ui.dart:45` defines it as `#EDF2F9`. The test was
the stale side, not the code.

The assertion now references the token rather than a literal, so the two cannot drift:

```dart
expect(outer.color!.toARGB32(), appNavigationBarColor.toARGB32());

// And it must genuinely differ from the bar, or the strip has no surface.
expect(
  outer.color!.toARGB32(),
  isNot(AppColors.surface50.toARGB32()),
  reason: 'the navigation strip must not collapse into the bar colour',
);
```

**Nothing was weakened or removed.** The second assertion is stricter than what it replaced:
it now pins the *relationship* (strip ≠ bar) as well as the value. Every geometry
assertion in that group is untouched — inset consumed exactly once, content box equals
`navBarHeight`, outer box equals content + inset, for insets 0/24/34/48.

---

## 3. The audit, rebuilt and proven

`tool/static_audit.py` is now committed to the repository. Its class-member resolution is
the first check and it fails the run.

**A checker that only prints clean has not been tested.** Both defect variants were
injected and detected:

| Injected | Reported |
|---|---|
| rename `toolTilePadV` | 3 × `INVALID … AppSpacing.toolTilePadV -> declared on NO CLASS`, with file:line |
| move `toolTilePadV` back to `AppSizes` | 3 × `INVALID … -> declared on AppSizes` — **names the real owner** |

Both injections were reverted and the tree re-verified to 0.

Three bugs in the audit itself were found and fixed while doing this:

1. **`${...}` interpolation was emitted literally**, injecting an unmatched `{` into the
   mask. That inflated bracket depth and produced false `UNCLOSED` reports on eight files.
   Now masked as spaces.
2. **Static methods were not treated as members**, so `AppMotion.resolve` (a method, not a
   const) was reported invalid at three call sites. Now collected.
3. **Generated `.g.dart` files were being linted.** `build_runner`'s formatting is not ours
   to satisfy. Now skipped.

Duplicate names are a **warning**, not a failure. `AppRadius.thumbWell` (10dp corner radius)
and `AppSizes.thumbWell` (42dp box) are different concepts sharing a word, and
`project_tile.dart` uses both correctly. What protects us is the resolution check, which
fails a call site naming the wrong class.

### And a test, so it fails in the suite you already run

`app/test/core/token_ownership_test.dart` (5 tests) reads every Tools token **through the
class its call sites name**. If a token migrates, that file stops compiling — so
`flutter test` fails immediately instead of 148 tests passing over a hidden defect. It also
pins the ownership rule in prose and asserts the compaction floor sits below the natural
card height.

---

## 4. Verification performed

Every modified file, all four checks:

| Check | Result |
|---|---|
| Class.member resolution (every `App*.member` vs declaring class) | **0 invalid** |
| Duplicate/misplaced constants | 1 pre-existing name collision, both call sites verified correct |
| `const X(` where X has no const constructor | 0 |
| Bracket balance, string/comment/interpolation aware | 0 |
| `test`/`testWidgets`/`group` argument arity | 0 |
| `require_trailing_commas` | 0 (3 found in my new test file, fixed) |

Files audited: 49 Dart sources, excluding generated code.

---

## 5. Changed files (4)

```
app/lib/core/theme/app_spacing.dart                 3 constants moved AppSizes -> AppSpacing
app/test/features/home/home_refinements_test.dart   inset assertion -> token, + strip != bar
app/test/features/tools/tools_screen_test.dart      +6 token-ownership assertions
app/test/core/token_ownership_test.dart             NEW, 5 tests
tool/static_audit.py                                NEW, committed audit with changelog
```

`tool_tile.dart` is **unchanged** — its references were always correct (`AppSpacing.*`); it
was the declarations that were in the wrong class. No const constructor was removed, so
nothing was worked around.

---

## 6. Preservation

| Rule | State |
|---|---|
| All 148 intended tests | Kept. Now **153**: 148 + 5 new token guards. Nothing removed or weakened. |
| Approved Tools card refinement | Preserved — values unchanged (10 / 6 / 2, frames 80/68, floors 158/146). |
| Artwork | Untouched. |
| Home design | Untouched; only a stale colour expectation in a test changed. |
| Additional visual changes | None. |
| Dependencies / database | None. |
| Analyzer suppressions | None added. |
| Flutter run in Arena | None. |
| Batch 3 implementation | Not started — the design presentation from `b6d2fcf` stands unchanged. |

---

## 7. Verification limitations — read this

**I cannot run `flutter analyze` or `flutter test`, so the following are unverified:**

1. **That 11 errors → 0.** I believe the 11 decompose as 7 undefined getters plus 4
   cascade errors in the same file, and that moving the constants resolves all 11. I have
   not seen the analyzer output, so if errors remain they may lie somewhere I have not
   looked.
2. **That 148 tests register.** My count is static: 114 baseline (owner-measured) + 12
   artwork + 22 screen + 5 new = **153**. Static counting has been wrong before; the honest
   anchor is your measured baseline. **Expect 153, not 148** — the 5 new guards are
   additions, and if you would rather hold at 148 exactly, say so and I will fold them into
   the existing test rather than adding a file.
3. **The 2 failed entries.** I predict they were the `home_refinements` inset assertion plus
   one load-failure entry for `tools_screen_test.dart` (which could not compile). If the
   second failure was something else, the fix above will not address it and I need the
   name.
4. **Device behaviour of the nav strip.** Still only your device can settle whether
   `#EDF2F9` reads as a distinct surface.

Owner command:

```
cd app && flutter pub get && flutter analyze && flutter test
```

Optional, and it now does something real:

```
python3 tool/static_audit.py app ""
```
