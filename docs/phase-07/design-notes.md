# Phase 07 — Machine Doctor & Service Manager: locked design

Authority: PRD.md:286–302, Screen_Specifications.md:330–390, crop `08-machine-doctor.png`
(visual authority for mMD), Navigation_Flows.md:10. Never-run rules stand: no analyze/test/
build/build_runner; `.g.dart` stays stale; owner must `pub get` after the new dependencies.

## Locked decisions

- **Schema v8 (additive)** — new tables: `machines`, `investigations`, `inspections`,
  `inspection_items`, `service_records`, `service_parts`, `maintenance_schedules`.
  `attachments` is recreated in the 7→8 migration: `project_id` becomes nullable and
  `subject_kind`/`subject_id` are added (default `'project'`) so machine/investigation/
  inspection/service attachments associate honestly; Phase 06 call sites keep working
  (projectId still supplied). Restore: machine attachments (project_id IS NULL) survive
  (the NOT-IN guard ignores NULL); project-scoped rows keep the drop rule.
- **Backup format v7** — five new sections (machines, investigations, inspections,
  serviceRecords, serviceSchedules) read only when `formatVersion >= 7`; absent in v6
  files = keep-current (same null-vs-empty rule as Phase 06). Version chain gains
  `kBackupLegacyV6SchemaVersion = 7`; accepted formats 1…7; the future-version probe in
  `backup_format_test` moves 7 → 8. Lesson applied: every released format stays accepted.
- **Troubleshooting engine** — pure Dart, versioned records, deterministic. Safety gate
  first (stop-and-escalate before ordinary questions), then differentiating questions
  (Yes/No/Unknown/observation choices), cause assessment = possible | supported |
  contradicted from answer matching only — no probability scores, no AI. Backtracking =
  answers map is input; removing an answer re-evaluates from scratch (no stale state).
  No matching reviewed record ⇒ honest insufficient-information state.
- **Knowledge catalogue** — 6 families × 2 records (12 records), original summaries with
  real references (Pump User's Handbook; CAGI Compressed Air and Gas Handbook; AMCA 201;
  AGMA/ANSI gear practice; CEMA Belt Conveyors for Bulk Materials; ISO 10816-3 vibration;
  ISO 4406 cleanliness; NFPA 70E hazard framing). `ReviewStatus`: `draft` hidden,
  `sourced` shown with "pending independent technical review" disclosure, `approved`
  reserved for the reviewer gate (public-release requirement, recorded in ledger).
- **Error-code finder** — honest unavailable state. No verified manufacturer-specific
  records ship (no licensed manual data in-repo); the screen documents the limitation and
  refuses to invent tables. Types + lookup path exist so reviewed records drop in later.
- **QR identity** — payloads `workshop-machine:<assetId>` and existing
  `workshop-stock:<id>` (Phase 06 label format). Scanner = `mobile_scanner ^7.5.1`
  (bundled ML Kit barcode, offline, CameraX) + manual entry fallback + permission-denied
  state + unknown/invalid states. No URL/command execution, ever — payloads are matched
  against the two known schemes only.
- **OCR** — Phase 02 blocker B-OCR-1 closed via `google_mlkit_text_recognition ^1.0.3`
  (bundled on-device model, MIT wrapper, minSdk 21) behind the existing `OcrReader` port,
  fed by `image_picker ^1.2.4` (gallery or camera, Android 24+, no config). The provider
  is overridden; `UnavailableOcrReader` remains the honest fallback and the unit-test
  default. Recognition output is `OcrText` → mnameplate confirmation (never auto-saved).
- **Reminders** — `flutter_local_notifications ^23.2.0` + `timezone` behind a
  `ReminderNotificationPort`. Date-only due dates, 09:00 local, **inexact** scheduling
  (no exact-alarm privilege), dedup = one notification per schedule per local day
  recorded in `lastNotifiedDate`. Reconciliation on app start: cancel+reschedule pending
  items (reboot/time-zone safe), catch-up for due items once per day. Denied permission
  never loses the schedule — m66 shows the blocked state.
- **Stock integration** — service parts reference real `stock_items`; consumption is an
  explicit user action through the existing `StockService` (op-id, idempotent, reversible).
  Drafts and investigations never move stock.
- **Reports** — service/inspection PDF via the Phase 06 text-PDF engine with its own
  layout (preview = same strings as export, `DocumentExporter.saveBytes`).
- **Routes** — `/diagnose` and the reserved `/tools/machine-doctor` both build the mMD
  hub; new routes machineList/machineNew/machineDetail/machineEdit, faultTree, causes,
  machineScan, serviceLog, inspection, reminders, errorCodes, serviceHistory, nameplate.
- **Home Diagnose** now pushes the real hub; Global Search gains machine/knowledge/
  error-code data entries + destinations (All segment only, Phase 06 pattern).

## Test plan (written, never executed)

1. `troubleshooting_engine_test` — deterministic branches, backtracking, unknown +
   contradictory observations, supported/contradicted standing, insufficient state.
2. `safety_escalation_test` — gate before questions, hazard list, stop guidance.
3. `knowledge_catalog_test` — review-status gate (draft hidden), family coverage,
   source presence, stable ids.
4. `error_codes_test` — honest unavailable, no fabricated records, applicability type.
5. `checklists_test` — item states, unresolved propagation, never auto-complete.
6. `machines_test` — CRUD/search/archive/reopen/duplicate, asset-id uniqueness.
7. `service_records_test` — persistence, parts links, history preservation.
8. `maintenance_test` — due states, next-service math, reschedule/complete/cancel.
9. `reminder_notifications_test` — dedup per day, permission denial keeps schedule,
   reconcile idempotent, tz/reboot recomputation (fake port).
10. `qr_identity_test` — payload build/parse, unknown scheme, invalid contents.
11. `ocr_confirmation_test` — MlKit adapter outcome mapping + confirmation flow (fake).
12. `stock_project_integration_test` — explicit consume + reversal, link rows.
13. `service_report_test` — layout strings + PDF magic + consistency.
14. `phase08… no` → `phase07_migration_test` — 7→8 (attachments recreate + row survival).
15. `backup_v7_format_test` — round trip, v6 keep-current, dangling machine refs.
16. `machine_doctor_navigation_test` — hub destinations + route wiring (widget).

## Completion ledger (authoring checks — never executed)

Phase 07 source-complete. Under the never-run rules, the only checks run
were focused source checks: `/tmp/p4verify.py` over every Phase 07 and
Phase 06-interop `.dart` file (structure, imports, brackets — all clean),
`git diff --check` (clean), route-name cross-check (every
`pushNamed` target registered), provider-name grep (real definitions
before calls — caught `dbProvider` → `appDatabaseProvider`), and the
catalogue dead-evidence-key check (now also asserted in
`troubleshooting_engine_test`). No analyze, test, build, build_runner or
Gradle was run; `.g.dart` stays stale and the owner must `pub get`,
run codegen, analyze and execute the suite.

Delivered: schema v8 (+ attachments recreate incl. restored project
index), backup format v7 (v1…v6 all accepted; legacy fixtures strip
later-era sections), 7 new tables + repositories, troubleshooting
engine catalogue (12 records), checklists, error-code finder (honest
unavailable), QR whitelist identity, maintenance notifier port +
flutter_local_notifications implementation (inexact 09:00, stable ids,
reconcile-on-start from Home), ML Kit OCR adapter behind the existing
port (override in `main()`; Identify capture now takes a real photo via
image_picker), 13 screens + hub from the approved crop 8 (hero artwork
extracted to `assets/images/machine-doctor-hero.webp`), 15 routes,
Global Search entries (machines, knowledge, destinations), service
report PDF (preview = export lines), and 16 test files per the plan
(`backup_v6_format_test` renamed to `backup_v7_format_test`).
