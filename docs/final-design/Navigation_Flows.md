# Navigation and user flows

Four stable bottom destinations only: Home, Tools, Projects, Library. The HTML's sidebar is a designer review navigator, not an app feature. Use nested pages, contextual sheets and a back path; do not add extra top-level tabs. No future module visible as working until verified.

- Onboarding: Welcome → Units → Home; skip follows proposed default metric (owner may change); settings can change units without mutating raw data.
- Home / Find a Part → Identify → component family → measurement or designation / OCR confirmation → verified candidates → detail + provenance → compare or save to selected project. No verified match → return to original inputs.
- Tools → Calculators → choose one of 14 tools → unit-aware inputs → result + formulas/assumptions → save calculation/preset or project. Material library → family → grade detail → compare.
- Home / Fabricate → pattern family → editor → 2D preview ↔ 3D preview → allowances → BOM → cutting setup or export; invalid geometry → edit. Cut setup 1D/2D → stock / pieces → layout → compare/incomplete → save to project/export.
- Projects → select/create/edit job → artifact workspace → parts, design, plan, quote, stock → customer → quote lines → quote preview → verified PDF export. Inventory → item → append-only movement; reports → filters → preview/export. Confirm archive/delete.
- Home / Diagnose → Machine Doctor → reviewed fault tree → possible causes / next question → safe inspection or qualified escalation → machine record → service entry → reminder. Nameplate / QR confirmation is separate.
- Library / 3D models → model library → viewer → model metadata / exploded / sectional / labels → drawing annotation or project. Design Studio → component palette → properties → constraints → motion → save/export. Polygon nesting under advanced engineering/optimizer as supported.
- Global search groups available parts, tools, projects; filter and clear; no-result state; return with original query. Settings → units, data/backup, export defaults, about; backup export/restore with preview, confirmation and result.

Browser link navigation is review-only. Production back stack, deep links, persisted draft state, unavailable modules, safe permission handling, and all edge states require implementation and tests.
