# Phase 06 implementation design notes (working document)

Decisions locked before code. Spec authority: PRD `:270-283` + `Screen_Specifications.md:270-330`
(m53-m59, mcustomer-edit, mstock-move, mquote-lines) + approved `06-project-detail.png` for m59.

## Schema v7 (additive only; backup v6)

| Change | Rationale |
|---|---|
| `projects` + `job_number` (nullable, partial UNIQUE index), `customer_id` (nullable, no FK cascade — integrity checked in Dart), `status` (default `draft`, CHECK draft/active/on-hold/completed/cancelled), `priority` (default `normal`, CHECK low/normal/high/urgent), `due_date` (nullable), `notes` (default `''`) | Extend the existing project record; archive = existing soft delete (`deletedAt`), reopen = clear it |
| `customers` table: id, name (1..120), business/phone/email/address/notes nullable, createdAt/updatedAt/archivedAt | Local customer DB; hard delete only when unreferenced, else archive |
| `quotations` table: id, project_id/customer_id nullable, number nullable (assigned at issue), `group_id` (all revisions), `revision` (default 1), `supersedes_id` nullable, status CHECK draft/issued/accepted/rejected/superseded, title, currency, `tax_rate_ppm`, `discount_rate_ppm`, `overhead_minor`, `markup_ppm`, validity_days, terms, totals snapshot (subtotal/discount/tax/total/cost minor), `source_outdated` bool, `issued_at`, customer/workshop/project snapshot JSON, createdAt/updatedAt | Issued rows are content-frozen; revisions = new rows |
| `quote_lines` table: id, quote_id, kind CHECK 8 kinds, description, `quantity_micros`, unit, `unit_price_minor`, `unit_cost_minor` nullable, `discount_rate_ppm`, currency, source_kind/source_ref_id/source_revision nullable, sort_order | source_ref + fingerprint = no re-entered geometry; snapshot staleness |
| `invoices` table: id, kind CHECK invoice/receipt, number (assigned at creation), quote_id/project_id/customer_id nullable, status CHECK recorded/partial/paid, amount_minor, currency, issued_date, paid_date, reference, notes, source quote totals snapshot, createdAt/updatedAt | Records only — no payment/tax processing |
| `attachments` table: id, project_id, file_name, stored_path (unique), mime, size_bytes, kind, note, createdAt | App-private files; **not in backup** (disclosed) — restore never touches this table |
| `project_service_links` table: id, project_id, kind, label, ref_id nullable, createdAt | Phase 07 handoff, real UI list/add |
| `stock_items` + `category` (default raw, CHECK raw/spare/consumable/offcut/other — offcut also keeps `is_offcut`), `supplier`, `bin_location`, `min_stock` (REAL nullable — unset = no low-stock row), `unit` (default ea), `notes` | m55 sections + m56 detail; low stock only when threshold configured |
| `app_settings` + workshop profile: name (default ''), logo_path, address, phone, email, tax/reg id, `default_currency` (default '' — no invented currency), `quotation_terms`, `validity_days` (default 30), `payment_instructions`, prefixes `doc_quote_prefix`/'Q', `doc_invoice_prefix`/'INV', `doc_receipt_prefix`/'RC', sequences quote/invoice/receipt (int default 0) | Reuse the single-row settings table + repository |

No FKs on new nullable links (existing style: integrity validated in Dart + backup checks);
job_number partial unique index `idx_projects_job_number`.

## Money engine (`features/workshop/domain/money.dart`)

- Authoritative arithmetic: `Money(minor: int, currency: String)`; quantities `int micros` (1e-6);
  rates `int ppm` (1e-6 of 100 %). No binary float anywhere on authoritative paths.
- Currency precision table: 0 dp (JPY KRW VND CLP ISK UGX …), 2 dp (USD EUR GBP PKR INR CNY …),
  3 dp (BHD KWD OMR JOD TND IQD LYD), 4 dp (TWD?) — table + explicit fallback 2 documented as
  "not verified for this currency".
- Rounding: **half away from zero**, applied at every intermediate rounding, computed with
  BigInt where products can exceed 64-bit.
- Parse/format via string manipulation only (exact decimal in, exact decimal out).
- `markup ≠ margin`: markup denominator = cost, margin denominator = revenue. Zero denominators
  return null (no division by zero, no fabricated %).

## Quotation calculation order (documented, tested)

1. `lineGross = round(qtyMicros × unitPriceMinor / 1e6)`
2. `lineDiscount = round(lineGross × lineDiscountPpm / 1e6)`; `lineNet = lineGross − lineDiscount`
3. `subtotal = Σ lineNet`
4. `quoteDiscount = round(subtotal × quoteDiscountPpm / 1e6)`; `taxable = subtotal − quoteDiscount`
5. `tax = round(taxable × taxRatePpm / 1e6)`
6. `total = taxable + tax + overheadMinor`
7. Cost side: `estimatedCost = Σ round(qtyMicros × unitCostMinor / 1e6)` (no price discounts);
   `grossProfit = total − estimatedCost`; `marginPpm = grossProfit/total` (null when total ≤ 0);
   `markupPpm(computed) = grossProfit/estimatedCost` (null when cost ≤ 0).
8. Lines whose currency ≠ quote currency are validation errors — never summed, never converted.

## Behaviour decisions

- **m59** follows approved crop 6: back + project name + overflow (Edit / Duplicate / Archive),
  status chip + material chip, hero (real pattern render of the newest design when present, else an
  honest empty tile), artefact rows with **real counts** and em dash for not-yet-produced,
  Material Estimate panel (kg + m² from persisted material links / BOM when present, else em dash),
  primary "Create quote". Route `/projects/:id/quote/new`.
- **Entries** (no new bottom destinations): Settings gains a "Workshop" section — Workshop profile,
  Customers, Quotations, Inventory, Reports; "Export & Reports" row now routes to reports with real
  subtitle; Cutting stock screen gains "Full inventory"; quote builder has "+ New customer";
  project form gains customer/job number/status/priority/due/notes; global search indexes
  projects/customers/quotes/inventory/management destinations.
- **Duplicate project** copies metadata + associations (parts, materials) — never historical
  artifacts (calculations/designs/cut plans/quotes stay with the original).
- **Issued quotes**: repository refuses content updates unless status == draft. Revisions create a
  new draft row (same group, revision+1, supersedes). Number assigned at issue from settings
  sequence inside a transaction: `Q-0001`.
- **Stale sources**: draft stores each imported line's `source_ref_id + source_revision`
  (fabrication `inputFingerprint` / cut plan `fingerprint` / stock item id+updatedAt); on open the
  builder recomputes and sets `source_outdated`; explicit "Refresh snapshot" re-imports. Issued
  snapshots never re-evaluate.
- **Stock**: all mutations stay in `StockService` transactions with op-id guards (Phase 05);
  Phase 06 adds categories/threshold metadata, transfer movements, and m55/m56 UI. Quotes,
  designs and candidate plans never touch stock.
- **Reducer e2e test**: rectangular blank only (Phase 05 geometry gate). Fixture = rectangular
  plate pattern → m45 optimize → accept → BOM import into quote. Irregular reducer path documented
  as blocked until Phase 08 polygon nesting — never bypassed.
- **Attachments**: `path_provider` app-support dir `attachments/`, name sanitised (basename,
  allowed charset, max 120), extension+MIME whitelist, size cap 25 MB, unique stored name,
  rows deleted with files (no orphans), shared-storage reads never write. Backup: excluded by
  design; restore leaves the table untouched; ledger discloses.
- **QR labels**: pubspec adds `qr_flutter: ^4.1.0` (pure-Dart paint encoder, offline). Label =
  QR of stable item id + designation + location. No scan claims; m56 shows the documented scanner
  limitation.
- **Reports**: read-only queries over persisted data; CSV hand-rolled like Phase 04; PDF written
  with the Phase 04 two-pass writer pattern; export → save panel or share sheet; cancellation
  re-checks before final write.
- **PDF/preview parity**: one `QuotationDocument` model feeds preview, PDF and any text export.

## Test plan (written, never executed)

`money_test`, `quotation_totals_test` (order, fractional qty, discount/tax/overhead, JPY/KWD
precision, markup vs margin, mismatched currency), `customers_test` (CRUD/archive/delete
integrity), `stock_ledger_test` (reserve/consume/release/return/adjust/transfer/reverse,
no negative, duplicate op, append-only), `project_workspace_test` (persist, duplicate/archive/
reopen, counts, rectangular reducer-flow without re-entered dimensions, stale-source flag),
`attachments_test` (sanitise/size/format/orphan/missing-file state), `reports_export_test`
(CSV exactness, PDF magic, naming, cancel), `phase06_migration_test` (6→7, row survival, unique
job number), `backup_v6_format_test` (round trip, v5 keep-current, dangling refs).

## Phase 06 completion record (never-run rules observed)

All nine test-plan files above are **written, never executed** (no analyze/test/build in this
workspace). Every new and modified Dart file passed focused source inspection
(`/tmp/p4verify.py`: 79/79) plus `git diff --check`; no compilation is claimed.

**Pre-existing never-compiled defects found and fixed during Phase 06 authoring** (same class:
symbols used by committed code but absent from `cut_types.dart`/format guards — invisible because
the tree never compiles):

1. `CutJobInput.name` / `.units` — used by `plan_service.savePlan`, `solver_layout_painter`,
   `cut_setup_controller` and tests; added with defaults + `savePlan` empty-name guard
   (`Untitled cut job` before the cut_jobs min-length check).
2. `StockKind` enum + `StockSpec.kind` — passed at nine construction sites, never defined;
   added `{bar, rod, pipe, tube, sheet, plate}` with `required this.kind`, JSON round-trip, and
   a legacy `fromJson` derivation (`lengthM > 0 → bar else sheet`) so stored specs stay readable.
3. Backup **format v5 acceptance** — the bump to `kBackupFormatVersion = 6` left the released
   list and the `expectedSchema` chain missing v5, so Phase 05 files would have been refused
   (`unsupportedFormatVersion` / wrong schema 6→7). Added `formatVersion == 5` and
   `kBackupLegacyV5SchemaVersion` for it; `backup_format_test`'s "future version" probe moved
   from 5 to 7.

Also corrected during screen wiring: `buildTextPdf` takes a `PdfTextDocument` (pages + title),
not a raw page list — preview, invoice and reports all wrap their layout pages; and
`document_layouts` was rewritten against the real engine API (string `align`, no per-element
width, `PdfRuleElement(y1, y2)`).

**Test files (never run)**: `money_test`, `quotation_totals_test`, `stock_ledger_test`,
`customers_test`, `project_workspace_test` (includes the rectangular reducer e2e: solve2d →
savePlan → acceptPlan → quotation import, quantities derived from `plan.placements`, geometry
gate never bypassed), `attachments_test`, `reports_export_test`, `phase06_migration_test`
(real-file 6→7 downgrade fixture, unique job number), `backup_v6_format_test` (v6 round trip,
v5 keep-current profile, dangling-link rejections).
