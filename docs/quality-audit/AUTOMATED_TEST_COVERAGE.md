# Automated testing and coverage — evidence and gaps

The owner reports 985 passed, 72 failed, 1,057 outcomes and 93.19%; no raw latest log or latest 72-failure index was supplied. Those numbers are not reproduced. `uploads/phase10_regression_round5_failure_index.txt` and `docs/phase-10a/regression-round-5-ledger.md` describe an **older** 89-failure run; 72 current test identities cannot be inferred by subtraction (`QA-012`). The repository has 112 files matching `app/test/**/*_test.dart` (115 tracked files of all kinds under `app/test`), not a measured test coverage percentage. No tests or analyzers were executed and no assertions were changed.

## Known gaps and selected evidence

- Historical migration fixtures are not genuine for multiple versions; e.g. v5 drops and then alters `stock_items` in `app/test/data/cutting_migration_test.dart`. Test real schema v1–v9 against v10 with existing records, duplicate index/unique constraints, attachment shape, idempotent reopen and rollback (`QA-003`). Do not conflate an old schema-version assertion with migration correctness.
- Stock tests include `app/test/features/cutting/stock_service_test.dart` but historical Round 5 includes unattributed reservation behavior. Add later: job A/B attribution, legacy unknown-owner reservations, partial consume/release, repeated reversal, note-prefix collisions, dependent offcuts, concurrency and injected-failure rollback (`QA-001/002`).
- Round 5 contains fabrication numerical failures; updated candidate geometry and changed tests are not owner-verified by this audit. Require independent reference implementations, unit conversions, seam direction/area, non-finite/boundary inputs, zero-thickness manufacturing refusal and mesh topology (`QA-006/008`).
- Machine Doctor safety needs an independent, catalogue-wide gate/unknown/backtrack matrix and expert review; reminder tests must include UTC/local date, timezone shifts, dedup, notification denied, reboot and release shrinking (`QA-007/010`). OCR should be tested on actual Android release offline and permission/cancel/error paths (`QA-015`).
- Flutter tests need real Material/ProviderScope lifecycle, actual routes, loading/error/empty states, small screens, 200% text, keyboard and semantics. Existing references to earlier placeholder copy can be obsolete, but do not remove or weaken assertions without establishing their purpose and replacing them with stronger functional tests.
- Test actual persisted round trips, backups v1–v9, malformed/checksum/partial files, interrupted restores and attachment disclosure; inspect missing binary behavior. Add full identify → project → fabrication → cut → quote/export and machine → inspection → reminder scenarios. Real-device tests must cover Android permissions, notifications, file picker, camera, offline restart and process death.
- There is no established visual-regression coverage in this audit. Compare approved reference screenshots with installed app at matched dimensions and states, then independently check text scaling, contrast, semantics, hit areas and navigation.

## Proposed verification sequence (requires approval)

1. Obtain latest full log/index, exact commit and complete owner-resolved lockfile. Reconcile 72 individual failures and preserved passing tests.
2. Owner runs static analysis and focused migration/stock/safety/geometry tests only when authorized; fix blockers in a separately approved implementation phase.
3. Run sequential full suite; compare named outcomes and investigate all warnings. Regenerate Drift only under a separate approved workflow.
4. Owner performs the device checklist using an expendable data set, offline, permission denied/granted, process restart, rollback/restore and representative physical fabrication review. Record independent numerical and screenshot evidence.
5. Repeat full release build, signing and crash/lifecycle tests, then evaluate acceptance against actual evidence. No release approval is issued by this audit.

## Additional C04 testing defect

`app/lib/features/tools/domain/calculators/c04_belt_length.dart:94-105` embeds a crossed-belt fixture based on the same suspect difference-of-diameters expression as the implementation, so a matching result would not independently validate belt geometry. `QA-019/020` require exact internal-tangent length, unequal/equal pulleys, both diameter orderings, near-boundary centres, no-slip assumptions and angle checks against independently derived expected values. No test was executed or modified.
