# Engineering accuracy — selective review and independent checks

Status: **not a complete formula, data, or independent mathematical audit**. The issue register contains `QA-006`, `QA-008`, `QA-009`, `QA-010`, `QA-011`, `QA-014`, and `QA-017`. Examine `app/lib/features/tools/domain/calculators/`, `app/lib/features/fabrication/domain/families/`, `app/lib/features/cutting/domain/`, `app/lib/features/studio/domain/`, `app/lib/features/catalog/`, and each module's own sources before asserting correctness. Formulas below are independently stated reference values for **later owner-side testing**, not results obtained from the app.

## Fabrication and manufacturing

- `QA-008`: T-branch inputs are labelled diameters; `tbranch_engine.dart` uses half diameters and neutral radii `r-t/2`. For main axis x and branch axis `(cos α,0,sin α)`, put the branch radial position at `(−rb sinθ sinα, d+rb cosθ, rb sinθ cosα)`. The main cylinder requires `y²+z²=rm²`; its positive root is `s=[sqrt(rm²−(d+rb cosθ)²)−rb sinθ cosα]/sinα`. For rm=50 mm, rb=30 mm, d=5 mm, α=60°, θ=0: `s=√(2500−1225)/sin60° ≈ 41.2311 mm`. At θ=90° it is `(√2475−15)/sin60° ≈ 40.1251 mm`. Validate coordinate, sign convention, both cases and triangle topology independently before use. Existing historical numerical fixtures may assume the previous formula.
- Cone: OD 300/200 mm, height 250 mm, zero analytical thickness. `s=√(250²+50²)=254.9509757 mm`; radii `Ro=s·150/50=764.8529270 mm`, `Ri=s·100/50=509.9019514 mm`; sweep `2π·50/s=1.2322340 rad`; ideal area `π(0.15+0.10)·0.2549509757=0.2002380 m²`. Zero thickness is analytical, not manufacturing-ready: see `pattern_dto.dart:606` and editor disclosure. Confirm neutral-wall conventions and seam before real cutting.
- Flange OD 100, bore 50, six 11 mm holes: gross blank disk `π·50²=7853.9816 mm²`; annulus after bore `π(50²−25²)=5890.4862 mm²`; net `5890.4862−6π·5.5²=5320.2872 mm²`. Check hole overlaps and tolerances; gross, annular and net are distinct.
- Eccentric: a non-overlapping rectangular lap normal to a 250 mm ruling by 5 mm has area 1,250 mm². This does **not** prove that every concave offset pattern's chosen outward normal remains outside. `eccentric_engine.dart:339-361` selects normal using an average of sampled points: unusual concave outlines need independent geometry review.
- `QA-006`: a list of rings is not a triangle-soup mesh. The 3D display is not an independent check of the flat pattern. Square-to-round refusal, hopper row layout, elbow cosine sampling and all family-specific thickness/refusal cases need independent numerical evidence.

## Cutting / stock

`QA-009`: ideal 1 m² stock cut into two 490×490 mm pieces has net part area `2×0.49²=0.4802 m²`, leaving **0.5198 m²** for kerf, offcuts and waste together. A conservation check must not count kerf twice or infer a specific waste/offcut distribution without the actual cut sequence. Independently replay parent-child guillotine cuts, trimming, corner cases, rotation, grain, slivers and polygon holes; `plan_validator.dart` is a separate path but must itself be reviewed for topology and transformed hole matching. `QA-001` and `QA-002` are data integrity issues separate from geometric feasibility.

## Mechanical drives

With a 200 mm driver, 100 mm driven pulley and 1500 rpm input, ideal no-slip output is 3000 rpm and speed factor is 2. Ideal output torque factor is 0.5, neglecting loss. For equal pulley radii 50 mm and centre 500 mm, crossed-belt exact length is `2√(0.5²−0.1²)+(π+2 asin(0.1/0.5))·0.1 ≈ 1.33422675 m`; recalculate precision independently. Compare `app/lib/features/tools/domain/calculators/c04_belt_length.dart` with `app/lib/features/studio/domain/belt_kinematics.dart`; the design ledger states their crossed-belt methods differ. Confirm non-intersection, sign, arbitrary orientation and tangent perpendicularity.

## Quotations and precision

Reconcile cost, sell price, discount, overhead and tax denominators with product decisions and tests; do not present a margin on partially uncosted quotes as a complete job margin without disclosure. Example: revenue 1,000 minor units and cost 400 gives margin 60% and markup 150%; including a second uncosted revenue line changes whole-quote revenue, and whether to calculate margin at all is a product contract. Currency rounding, zero/negative denominators and stored units need independent fixtures. For decimal input ambiguity see `QA-014`.

## Safety and provenance

`QA-010`: inspect every knowledge record for unknown escalation, backtracking, conflicting observations and field-service safety. A written test or candidate patch is not expert validation. Audit bearing, thread, seal, belt, fitting and material source/revision coverage, licensing, units, provenance and uncertainty record by record; no comprehensive data-source verification was completed here. For every export, record assumptions, zero-thickness restriction and approximation disclosure before authorizing manufacturing use.

## Additional source-confirmed C04 discrepancies (QA-019/020)

The independent crossed-belt derivation is: `R=D/2`, `r=d/2`, `β=asin((R+r)/C)`, straight spans together `2√(C²−(R+r)²)`; total contact arc `(π+2β)(R+r)`. For D=0.2 m, d=0.1 m, C=0.3 m, length = **1.14793377299 m**. The C04 source/fixture returns **1.06290556471 m**, an approximately **85.03 mm shortfall**. The source presents this as geometric length without warning that this particular expression fails the independent internal-tangent construction. Studio uses a different exact formulation (`app/lib/features/studio/domain/belt_kinematics.dart:75-94`). Confirm belt physical crossing/clearance and independent reference before any approved change. Existing fixture repetition is not independent validation.

For open D=0.1 m, d=0.2 m, C=0.3 m, signed `α=asin((D−d)/(2C))`; driver wrap is `π+2α ≈ 2.80669650 rad`, driven wrap `π−2α ≈ 3.47648881 rad`. The source conditional for a smaller driver assigns the opposite values (`c04_belt_length.dart:142-149`). Capture both diameter orderings in later tests; current runtime behavior has not been observed.

## Dataset inventory, not independent certification

`app/assets/catalogue/catalogue_v1.json` contains 114 records: 34 fastener, 25 bearing, 25 seal, 23 fitting, 7 belt and 15 source metadata records. This is a count of shipped JSON, not independently verified standards or licensing. `app/assets/models/model_manifest.json` contains 11 entries, all marked `pending-technical-review` with an explicit sign-off policy (`QA-021`). These counts do not mean the datasets are technically correct. The 14 registered calculators are enumerated in `app/lib/features/tools/domain/calculators/registry.dart`; beyond the targeted checks above, each calculator's equations, limits, sources and fixtures remain to be independently audited. `c13_fits_tolerances.dart` explicitly takes user-entered deviations and does not supply ISO tables, a capability limitation rather than an invented standard.
