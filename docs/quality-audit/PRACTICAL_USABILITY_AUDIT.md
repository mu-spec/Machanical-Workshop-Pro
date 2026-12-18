# Practical usability — hypotheses for operator review

No mechanic, technician or fabricator was observed and no installed-app recording was provided. These are **questions**, not claims of measured friction. Apply the approved visual hierarchy before recommending redesign. `docs/product/PRD.md` calls for action-led workflows, explicit units, recoverable work, offline use and no invented data.

| Work goal | Evidence to inspect | Operator question | Proposed acceptance / follow-up |
|---|---|---|---|
| Find a part quickly | `/identify`, bearing, fastener, seal, belt and fitting screens | Can a gloved or time-pressed mechanic identify dimensions and distinguish verified variants without reading long text? | Measure task steps; source, tolerances and uncertainty visible; back retains inputs. |
| Flat pattern to cut | fabrication editor → preview → cutting setup | Can a fabricator understand thickness, seam and units without retyping dimensions? | Compare actual handoff, blank restrictions, export disclosure and rejected forms. `QA-008/009`. |
| Use reserved stock | cutting and inventory | Does “available” exclude other jobs and can an operator see ownership? | Do not use live inventory for a destructive experiment; use a disposable copy. `QA-001/002`. |
| Troubleshoot safely | Machine Doctor flow | Are STOP/unknown states more prominent than suggested causes? | Expert-led gate review and visual confirmation. `QA-010`. |
| Schedule maintenance | machine → service → reminder | Are calendar day, time and permission denial understandable? | Test DST, date boundaries and reboot; no silent loss. `QA-007`. |
| Return to a customer job | Projects → quote, attachments, search | Does one project expose current work without losing draft edits? | Record tap count and restart recovery; no production customer data. |
| Recover a device | Settings → backup/restore | Can user see excluded photos, GLB and attachments before relying on backup? | Inspect all disclosure and restore preview. `QA-005`. |
| Interpret Studio | Library → Design Studio | Are educational and non-manufacturing limitations visible before use? | Verify on screen and export. `QA-011`. |

Track actual task time, errors, lost work, clarification requests, non-responsive controls and narrow-screen/large-text problems on recordings. Recommend simplification only after observed evidence; no design change is authorized by this document.

## Source-established practical gaps

- **Pulley/belt job:** C04's incorrect crossed length and smaller-driver wrap (`QA-019/020`) can lead directly to a wrong length/traction decision. This is a mathematical source defect, not merely a confusing label. Recording helps establish presentation, not correctness.
- **About and support:** Settings exposes an About row but its destination says no version or license list (`QA-022`). A technician cannot use that page to report an app version; actual licensing requirements still need counsel/review.
- **Reminder discovery:** Home's bell says no notification system, while scheduled maintenance reminders exist (`QA-023`). A recording is needed to learn whether the distinction between inbox and scheduled reminders is understandable.
- **Square-to-round:** Flat-pattern generation deliberately refuses rather than manufacturing unverified geometry (`QA-024`). This is an honest workshop capability gap, not an invitation to bypass the refusal.
- **Error codes:** A screen exists but no verified code records ship (`QA-025`); customers must consult the manufacturer's manual. It is not a functional lookup until reviewed data is available.
- **Profit:** A quote's computed profit uses the total and known costs even when some line costs are missing, with a costed-line count (`QA-026`). Decide together whether the displayed figure is usable and labelled clearly enough; tax and overhead treatment needs an accounting policy, not a guessed repair.
