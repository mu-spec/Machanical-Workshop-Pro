# Visual design contract — V4

## Precedence
1. Current owner-approved physical Home visual composition and explicit accessibility decisions.
2. Accepted Welcome & Units V2 and Foundation layouts, with specified minor refinements.
3. Original 13-screen reference crops and repository design tokens/component specifications.
4. V4 proposals, pending owner approval. Never silently use earlier token dimensions to overwrite Home.

## Palette and typography
Precision blue #0057B8, deep navy #0A1930, cool canvas #EFF3F9, white #FFFFFF, border #DCE4EE, text #25344D, secondary #5F6E85, inactive nav #2A3A50, surface #F9FAFD. Active navigation gradient #076DD1 → #0359AF. Status chips use tinted blue/green/amber/error with readable labels. Retain production Home gradients and artwork exactly.
Manrope 400–800, tabular numerals for quantities; proposed common title 24–26sp / 800, list headings 16sp / 700, body 15sp, input label 14sp, input value 16sp, units 12–13sp, result 28sp. Browser uses local Manrope or system fallback; Flutter uses approved bundled licensed fonts. Do not share or extract fonts from this package. Existing Home sizes take precedence.

## Layout system
Four main tabs Home, Tools, Projects, Library. Home has exactly Find a Part, Fabricate, Diagnose; settings/notifications in header. Tools uses six-tile reference. Nested screens use back navigation. Proposed shared margins 18dp normal / 14dp compact; card radii 16–18dp; input 12dp; buttons 14dp; controls minimum 48dp interactive size. Bottom navigation content 66dp plus actual system inset exactly once; labels remain visible, scale or reflow rather than hidden. Preserve physical Home composition. Use light-only interface; no unsupported dark theme choices.

## Components
App bar, segmented choice, search pill, tool tile, project card, grouped list, status chip, measurement field with explicit unit, validated result panel, compare table, technical canvas, material swatch, sheet preview, action bar, error banner, confirmation dialog, contextual empty/loading states. Use mechanical illustration to communicate meaning, not decoration. Controls must never be represented as working unless implemented. Draw measurement overlays and actual output from the verified data model, not numbers embedded in images.

## Accessibility and verification
320/360/390/412dp, 100/150/200% text, real touch targets, keyboard, scroll, focus order, screen reader labels, system bars and large text paint bounds. Browser test is a preliminary layout check. Validate Android on actual devices, gestures and three-button navigation. Confirm all essential text is fully visible; do not fade or truncate critical labels. No fake percentages, matches, stock, safety information or live readings.
