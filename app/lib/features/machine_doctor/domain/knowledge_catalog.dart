/// The Phase 07 troubleshooting catalogue — six equipment families, two
/// reviewed records each. **Original summaries**: every cause, question and
/// step below is written for this app from general rotating-equipment and
/// fluid-power practice; the [SourceRef] entries name the public reference
/// documents the structure and vocabulary were checked against, not copied
/// text. No manufacturer manual content is reproduced.
///
/// Review gate: records are [ReviewStatus.sourced] — usable with the
/// on-screen "pending independent technical review" disclosure.
/// [ReviewStatus.draft] records would exist here but are never returned by
/// [findRecord]; independent reviewer sign-off ([ReviewStatus.approved])
/// remains a public-release requirement (see docs/phase-07/design-notes.md).
library;

import 'knowledge_types.dart';

/// One catalogue entry: a record plus its family/symptom/component index
/// keys used by lookup.
class CatalogEntry {
  const CatalogEntry({required this.record});

  final KnowledgeRecord record;
}

/// The shipped knowledge. Stable ids — tests and saved investigations
/// reference them, so they never change without a recordVersion bump.
const List<KnowledgeRecord> kKnowledgeRecords = <KnowledgeRecord>[
  // ── Pumps ──────────────────────────────────────────────────────────────
  KnowledgeRecord(
    id: 'pump.centrifugal.noise.v1',
    family: EquipmentFamily.pump,
    components: <String>['centrifugal pump', 'impeller', 'bearings', 'coupling'],
    symptom: SymptomCategory.noise,
    symptomText: 'Unusual noise from a running centrifugal pump',
    context: 'Centrifugal pump running with normal fluid supply',
    safetyGate: <SafetyQuestion>[
      SafetyQuestion(
        id: 'pump-noise-g1',
        text: 'Is there smoke, fire, or a smell of burning electrical '
            'insulation at or near the motor?',
        escalateOn: <AnswerValue>{AnswerValue.yes},
        hazards: <Hazard>{Hazard.fireOrSmoke, Hazard.electrical},
        stopGuidance: 'Stop the pump from a safe distance if you can do so '
            'without approaching danger, isolate power by your workshop\'s '
            'authorized procedure, and escalate to qualified service. Do not '
            'open motor housings or touch hot components.',
      ),
    ],
    questions: <Question>[
      Question(
        id: 'pump-noise-q1',
        text: 'With the pump running normally, slowly close the discharge '
            'valve a little. What happens to the noise?',
        observations: <String>['louder-as-flow-drops', 'unchanged',
            'quieter-as-flow-drops'],
      ),
      Question(
        id: 'pump-noise-q2',
        text: 'What does the suction gauge do while the noise is present?',
        observations: <String>['steady-normal', 'fluctuating-or-low'],
      ),
      Question(
        id: 'pump-noise-q3',
        text: 'Has the suction strainer or suction line been obstructed '
            'recently?',
      ),
    ],
    causes: <PossibleCause>[
      PossibleCause(
        id: 'pump-noise-c1',
        title: 'Cavitation from restricted suction',
        detail: 'Insufficient suction head makes vapour bubbles collapse '
            'inside the impeller — typically a rattling or gravel-like '
            'noise that worsens as flow is throttled.',
        supports: <String>['louder-as-flow-drops', 'fluctuating-or-low',
            'yes'],
        contradicts: <String>['unchanged', 'quieter-as-flow-drops', 'no'],
        hazards: <Hazard>[Hazard.rotatingComponents],
        safeSteps: <String>[
          'Restore suction conditions: open valves fully, clear the '
              'strainer, and check the supply level — from outside the '
              'guard, with the area dry.',
          'Compare noise before and after; if unchanged, leave the cause '
              'open for the bearing checks.',
        ],
        stopConditions: <String>['Noise with smoke or burning smell — '
            'stop and escalate.'],
      ),
      PossibleCause(
        id: 'pump-noise-c2',
        title: 'Bearing wear in the pump or motor',
        detail: 'Worn bearings produce a steady rumble or growl that does '
            'not follow flow changes; continuing to run risks seizing.',
        supports: <String>['unchanged'],
        contradicts: <String>['louder-as-flow-drops'],
        hazards: <Hazard>[Hazard.rotatingComponents],
        safeSteps: <String>['Note whether the sound is steady and '
            'unrelated to valves; plan a shutdown for qualified bearing '
            'inspection — never probe a running machine.'],
        stopConditions: <String>['Heat at the bearing housing or smoke — '
            'stop and escalate.'],
      ),
      PossibleCause(
        id: 'pump-noise-c3',
        title: 'Coupling misalignment or impeller damage',
        detail: 'A bent shaft, loose coupling element or damaged impeller '
            'vane gives a cyclic noise, often with matching vibration.',
        supports: <String>['unchanged'],
        contradicts: <String>['quieter-as-flow-drops'],
        hazards: <Hazard>[Hazard.rotatingComponents],
        safeSteps: <String>['Plan an isolated inspection of coupling '
            'alignment and impeller condition per the manufacturer\'s '
            'procedure — authorized personnel only.'],
        stopConditions: <String>['Visible wobble or contact noise — stop '
            'before further running.'],
      ),
    ],
    nextSteps: <String>[
      'Record when the noise started and any recent maintenance.',
      'Log suction pressure and flow at the gauge while the noise is '
          'present — readings taken safely from the panel, not by opening '
          'anything.',
    ],
    escalation: 'Qualified pump service when noise persists after suction '
        'conditions are restored, or at any bearing heat, wobble, or '
        'smoke — with the motor isolated per your lockout procedure.',
    stopConditions: <String>[
      'Smoke, fire or burning smell at any time.',
      'Audible contact or visible wobble of rotating parts.',
    ],
    sources: <SourceRef>[
      SourceRef(
        document: 'Pump User\'s Handbook (H. P. Bloch) — cavitation, '
            'bearing and alignment practice',
        section: 'suction trouble and noise diagnosis chapters',
        reviewStatus: ReviewStatus.sourced,
        note: 'Original summary; no text reproduced.',
      ),
      SourceRef(
        document: 'ANSI/HI pump vibration guidance',
        section: 'vibration and noise indications for rotodynamic pumps',
        reviewStatus: ReviewStatus.sourced,
      ),
    ],
  ),
  KnowledgeRecord(
    id: 'pump.centrifugal.leakage.v1',
    family: EquipmentFamily.pump,
    components: <String>['centrifugal pump', 'mechanical seal', 'gaskets'],
    symptom: SymptomCategory.leakage,
    symptomText: 'Fluid leaking from a centrifugal pump',
    context: 'Pump in service, leakage observed externally',
    safetyGate: <SafetyQuestion>[
      SafetyQuestion(
        id: 'pump-leak-g1',
        text: 'Is the leaked fluid hot, under pressure, or spraying rather '
            'than dripping?',
        escalateOn: <AnswerValue>{AnswerValue.yes},
        hazards: <Hazard>{Hazard.storedPressure, Hazard.hotSurfaces},
        stopGuidance: 'Do not approach or attempt to tighten a spraying or '
            'hot leak. Stop the pump from a safe position, isolate it, let '
            'it cool and depressurize per the manufacturer\'s procedure, '
            'then escalate to qualified service.',
      ),
    ],
    questions: <Question>[
      Question(
        id: 'pump-leak-q1',
        text: 'Where does the leakage appear?',
        observations: <String>['shaft-seal-weep', 'housing-gasket-seep',
            'crack-or-fitting'],
      ),
      Question(
        id: 'pump-leak-q2',
        text: 'Is the leakage steady or getting worse over hours?',
        observations: <String>['steady', 'increasing'],
      ),
      Question(
        id: 'pump-leak-q3',
        text: 'Has the pump run dry or been starved of fluid recently?',
      ),
    ],
    causes: <PossibleCause>[
      PossibleCause(
        id: 'pump-leak-c1',
        title: 'Mechanical seal wear',
        detail: 'Seal faces wear with time and dry running; a weep at the '
            'shaft gland that grows is the classic sign.',
        supports: <String>['shaft-seal-weep', 'increasing', 'yes'],
        contradicts: <String>['housing-gasket-seep', 'crack-or-fitting'],
        hazards: <Hazard>[Hazard.rotatingComponents],
        safeSteps: <String>[
          'Plan a shutdown for seal inspection/replacement; do not run a '
              'weeping seal dry — it fails faster.',
          'Keep the area clear of the fluid until it is cleaned safely.',
        ],
        stopConditions: <String>['Leak becomes a jet, or fluid is hot — '
            'stop and escalate.'],
      ),
      PossibleCause(
        id: 'pump-leak-c2',
        title: 'Gasket or O-ring degradation',
        detail: 'Aged elastomers at housing joints seep steadily without '
            'following the shaft.',
        supports: <String>['housing-gasket-seep', 'steady'],
        contradicts: <String>['shaft-seal-weep'],
        hazards: <Hazard>[Hazard.storedPressure],
        safeSteps: <String>['Isolate and depressurize, then a qualified '
            'person replaces the gasket to the manufacturer torque — never '
            'tighten a pressurized joint.'],
        stopConditions: <String>['Seepage at a pressure boundary while the '
            'pump runs — stop first.'],
      ),
      PossibleCause(
        id: 'pump-leak-c3',
        title: 'Casing crack or damaged fitting',
        detail: 'Impact damage or a loose discharge fitting gives an '
            'irregular, often increasing leak away from the seal.',
        supports: <String>['crack-or-fitting', 'increasing'],
        contradicts: <String>['steady'],
        hazards: <Hazard>[Hazard.storedPressure],
        safeSteps: <String>['Stop and isolate; have the casing inspected '
            'before any restart — a cracked pressure boundary is not a '
            'field-repair item.'],
        stopConditions: <String>['Any crack weeping under pressure — '
            'immediate escalation.'],
      ),
    ],
    nextSteps: <String>[
      'Photograph the leak location from a safe distance for the service '
          'record.',
      'Note fluid type and whether the pump was hot or cold when seen.',
    ],
    escalation: 'Qualified service for any seal replacement, pressure-boundary '
        'damage, or leak you cannot positively identify from outside the '
        'guard.',
    stopConditions: <String>[
      'Spraying or hot fluid — do not approach.',
      'Leak at a crack in any pressure part.',
    ],
    sources: <SourceRef>[
      SourceRef(
        document: 'Pump User\'s Handbook (H. P. Bloch) — sealing and '
            'leakage practice',
        section: 'mechanical seals and maintenance',
        reviewStatus: ReviewStatus.sourced,
        note: 'Original summary; no text reproduced.',
      ),
    ],
  ),

  // ── Compressors ────────────────────────────────────────────────────────
  KnowledgeRecord(
    id: 'compressor.reciprocating.performance.v1',
    family: EquipmentFamily.compressor,
    components: <String>['reciprocating compressor', 'intake filter',
        'valves', 'cooler'],
    symptom: SymptomCategory.performance,
    symptomText: 'Compressor delivers less air or runs longer to reach '
        'pressure',
    context: 'Reciprocating or screw compressor in normal service',
    safetyGate: <SafetyQuestion>[
      SafetyQuestion(
        id: 'comp-perf-g1',
        text: 'Is any part of the compressor or receiver being opened, '
            'loosened, or adjusted while the system is pressurized?',
        escalateOn: <AnswerValue>{AnswerValue.yes, AnswerValue.unknown},
        hazards: <Hazard>{Hazard.storedPressure},
        stopGuidance: 'Stored pressure can release instantly. Stop, shut '
            'the compressor down, close the receiver valve, and bleed the '
            'system fully per the manufacturer\'s procedure before any '
            'hands-on work — authorized personnel only.',
      ),
    ],
    questions: <Question>[
      Question(
        id: 'comp-perf-q1',
        text: 'What does the intake filter look like?',
        observations: <String>['dirty-or-blocked', 'clean',
            'not-inspected'],
      ),
      Question(
        id: 'comp-perf-q2',
        text: 'What state is the intercooler/aftercooler in?',
        observations: <String>['cooling-restricted-or-fouled',
            'clear-and-cool'],
      ),
      Question(
        id: 'comp-perf-q3',
        text: 'At the last service, were the intake/discharge valves found '
            'worn or carbon-loaded?',
      ),
    ],
    causes: <PossibleCause>[
      PossibleCause(
        id: 'comp-perf-c1',
        title: 'Restricted intake from a dirty filter',
        detail: 'A loaded filter starves the cylinder: lower delivery, '
            'longer run time, often a hotter head.',
        supports: <String>['dirty-or-blocked'],
        contradicts: <String>['clean'],
        hazards: <Hazard>[Hazard.rotatingComponents],
        safeSteps: <String>['With the unit stopped, isolated and '
            'depressurized, replace or clean the intake filter per the '
            'manual — no hot work, no opening of pressurized parts.'],
        stopConditions: <String>['Filter change requires opening an '
            'enclosure — only after isolation by authorized personnel.'],
      ),
      PossibleCause(
        id: 'comp-perf-c2',
        title: 'Fouled intercooler or aftercooler',
        detail: 'Blocked cooling passages raise discharge temperature and '
            'cut efficiency; safety valves and dryers work harder.',
        supports: <String>['cooling-restricted-or-fouled'],
        contradicts: <String>['clear-and-cool'],
        hazards: <Hazard>[Hazard.hotSurfaces],
        safeSteps: <String>['Schedule cleaning of cooler fins/cores after '
            'isolation and cool-down; check that guards stay fitted.'],
        stopConditions: <String>['Surface hot enough to burn — let cool '
            'before any approach.'],
      ),
      PossibleCause(
        id: 'comp-perf-c3',
        title: 'Worn or carbon-loaded valves',
        detail: 'Leaking valves recycle gas inside the cylinder: reduced '
            'output and higher discharge temperature.',
        supports: <String>['yes'],
        contradicts: <String>['no'],
        hazards: <Hazard>[Hazard.storedPressure, Hazard.hotSurfaces],
        safeSteps: <String>['Plan a qualified valve-service overhaul; do '
            'not open a pressurized or hot compressor in the field.'],
        stopConditions: <String>['Rising discharge temperature with '
            'reduced output — stop and escalate.'],
      ),
    ],
    nextSteps: <String>[
      'Log discharge pressure, run time and delivery observations over one '
          'shift.',
      'Record ambient temperature — hot days amplify cooler problems.',
    ],
    escalation: 'Qualified compressor service for valve work, cooler '
        'teardown, or any pressure-boundary opening — after full '
        'depressurization by authorized personnel.',
    stopConditions: <String>[
      'Any work on a pressurized unit.',
      'Discharge temperature beyond the nameplate limit — shut down.',
    ],
    sources: <SourceRef>[
      SourceRef(
        document: 'CAGI Compressed Air and Gas Handbook — intake, cooling '
            'and valve practice',
        section: 'air compressor troubleshooting (original summary)',
        reviewStatus: ReviewStatus.sourced,
        note: 'Original summary; no text reproduced.',
      ),
    ],
  ),
  KnowledgeRecord(
    id: 'compressor.screw.temperature.v1',
    family: EquipmentFamily.compressor,
    components: <String>['screw compressor', 'cooler', 'lubricant'],
    symptom: SymptomCategory.temperature,
    symptomText: 'Compressor discharge or sump temperature running high',
    context: 'Screw compressor in normal duty',
    safetyGate: <SafetyQuestion>[
      SafetyQuestion(
        id: 'comp-temp-g1',
        text: 'Is there smoke, a burning-oil smell, or an alarm/trip '
            'active on the unit?',
        escalateOn: <AnswerValue>{AnswerValue.yes, AnswerValue.unknown},
        hazards: <Hazard>{Hazard.fireOrSmoke, Hazard.hotSurfaces,
            Hazard.electrical},
        stopGuidance: 'Treat a burning smell or active trip as a fire '
            'risk: stop the unit from a safe position, isolate power per '
            'your authorized procedure, and escalate to qualified service. '
            'Do not reset a trip repeatedly.',
      ),
    ],
    questions: <Question>[
      Question(
        id: 'comp-temp-q1',
        text: 'What state is the oil/air cooler in?',
        observations: <String>['fouled-or-blocked', 'clear-and-cool'],
      ),
      Question(
        id: 'comp-temp-q2',
        text: 'What does the lubricant look like and where is the level?',
        observations: <String>['level-low', 'dark-or-foamy',
            'level-correct-and-clean'],
      ),
      Question(
        id: 'comp-temp-q3',
        text: 'Has the unit been running continuously beyond its normal '
            'duty cycle?',
      ),
    ],
    causes: <PossibleCause>[
      PossibleCause(
        id: 'comp-temp-c1',
        title: 'Restricted cooling (fouled cooler or blocked cabinet '
            'airflow)',
        detail: 'Dust-loaded fins and blocked intake louvers are the most '
            'common reason a healthy unit runs hot.',
        supports: <String>['fouled-or-blocked'],
        contradicts: <String>['clear-and-cool'],
        hazards: <Hazard>[Hazard.hotSurfaces, Hazard.rotatingComponents],
        safeSteps: <String>['After stop and cool-down, clear fins and '
            'intake screens with the guards fitted; keep hands clear of '
            'fan openings.'],
        stopConditions: <String>['Hot enough to burn on touch — wait for '
            'cool-down.'],
      ),
      PossibleCause(
        id: 'comp-temp-c2',
        title: 'Lubricant problem (low level, degraded or aerated oil)',
        detail: 'Oil carries heat away from the airend; low, dark or '
            'foamy oil loses that capacity and raises temperature.',
        supports: <String>['level-low', 'dark-or-foamy', 'yes'],
        contradicts: <String>['level-correct-and-clean'],
        hazards: <Hazard>[Hazard.hotSurfaces],
        safeSteps: <String>['Check level through the sight glass on a '
            'cooled, stopped unit; schedule an oil change per the '
            'manufacturer\'s interval.'],
        stopConditions: <String>['Oil starved while running — stop '
            'immediately.'],
      ),
      PossibleCause(
        id: 'comp-temp-c3',
        title: 'Duty beyond the unit\'s rating',
        detail: 'Continuous demand the unit was not sized for drives '
            'temperature up even with clean coolers and fresh oil.',
        supports: <String>['yes'],
        contradicts: <String>['no'],
        hazards: <Hazard>[Hazard.electrical],
        safeSteps: <String>['Record demand vs. capacity; the fix is '
            'system-side (storage, leak reduction, scheduling) — reviewed '
            'by qualified personnel, not by overriding the temperature '
            'protection.'],
        stopConditions: <String>['Never defeat a temperature trip to keep '
            'running.'],
      ),
    ],
    nextSteps: <String>[
      'Note discharge and sump temperatures against the nameplate limits.',
      'Log ambient conditions and demand pattern with the readings.',
    ],
    escalation: 'Qualified compressor service for oil system work, airend '
        'concerns, or any repeated trip — never defeat protection devices.',
    stopConditions: <String>[
      'Burning smell, smoke, or repeated thermal trip.',
      'Temperatures beyond nameplate limits.',
    ],
    sources: <SourceRef>[
      SourceRef(
        document: 'CAGI Compressed Air and Gas Handbook — cooling and '
            'lubrication of rotary screw units',
        section: 'temperature and lubricant troubleshooting (original '
            'summary)',
        reviewStatus: ReviewStatus.sourced,
        note: 'Original summary; no text reproduced.',
      ),
    ],
  ),

  // ── Fans ───────────────────────────────────────────────────────────────
  KnowledgeRecord(
    id: 'fan.ventilation.vibration.v1',
    family: EquipmentFamily.fan,
    components: <String>['fan', 'impeller', 'bearings', 'mounting'],
    symptom: SymptomCategory.vibration,
    symptomText: 'Excessive vibration from a running fan',
    context: 'Industrially mounted axial or centrifugal fan',
    safetyGate: <SafetyQuestion>[
      SafetyQuestion(
        id: 'fan-vib-g1',
        text: 'Have any fan guards been removed, damaged, or is a guard '
            'missing while the fan can run?',
        escalateOn: <AnswerValue>{AnswerValue.yes, AnswerValue.unknown},
        hazards: <Hazard>{Hazard.rotatingComponents, Hazard.damagedGuards},
        stopGuidance: 'Exposed rotating blades can amputate. Do not run '
            'or approach a fan with a missing or damaged guard: stop, '
            'isolate, and have guards restored by authorized personnel '
            'before any inspection.',
      ),
    ],
    questions: <Question>[
      Question(
        id: 'fan-vib-q1',
        text: 'Does the vibration change with fan speed, or is it steady '
            'at every speed?',
        observations: <String>['worse-at-specific-speed', 'steady-all-speeds'],
      ),
      Question(
        id: 'fan-vib-q2',
        text: 'Are the mounting bolts tight and the foundation firm?',
      ),
      Question(
        id: 'fan-vib-q3',
        text: 'What do the blades look like through the guard?',
        observations: <String>['deposits-or-damage-visible',
            'blades-clean', 'cannot-see-safely'],
      ),
    ],
    causes: <PossibleCause>[
      PossibleCause(
        id: 'fan-vib-c1',
        title: 'Impeller imbalance from deposits or damage',
        detail: 'Dust, product build-up or a chipped blade shifts mass; '
            'vibration typically peaks near a system speed.',
        supports: <String>['worse-at-specific-speed',
            'deposits-or-damage-visible'],
        contradicts: <String>['blades-clean'],
        hazards: <Hazard>[Hazard.rotatingComponents],
        safeSteps: <String>['Plan an isolated cleaning/balance check per '
            'the manufacturer\'s procedure — never chip deposits off a '
            'blade while it can turn.'],
        stopConditions: <String>['Visible crack in a blade — stop and '
            'escalate.'],
      ),
      PossibleCause(
        id: 'fan-vib-c2',
        title: 'Bearing wear',
        detail: 'Worn bearings give steady vibration across speeds, often '
            'with heat or growl before failure.',
        supports: <String>['steady-all-speeds'],
        contradicts: <String>['worse-at-specific-speed'],
        hazards: <Hazard>[Hazard.rotatingComponents],
        safeSteps: <String>['Plan shutdown for bearing inspection; record '
            'any housing heat — measurement only with the machine '
            'stopped unless a qualified person takes readings per your '
            'procedure.'],
        stopConditions: <String>['Bearing heat or grinding noise — stop '
            'before seizure.'],
      ),
      PossibleCause(
        id: 'fan-vib-c3',
        title: 'Loose mounting or soft foundation',
        detail: 'Resonant or loose supports amplify otherwise small '
            'vibration and often shift when bolts are checked.',
        supports: <String>['yes'],
        contradicts: <String>['no'],
        hazards: <Hazard>[Hazard.suspendedLoad],
        safeSteps: <String>['With the fan isolated, torque-check mounting '
            'bolts to the manufacturer\'s values and inspect the '
            'support — lifting or re-bedding is a job for authorized '
            'personnel.'],
        stopConditions: <String>['Visible movement of the base while '
            'running — stop.'],
      ),
    ],
    nextSteps: <String>[
      'Note speed, mounting condition and when vibration started.',
      'Photograph blades and mounts from outside the guard.',
    ],
    escalation: 'Qualified service for bearing, balance or structural work '
        '— after guards are intact and the fan is isolated per your '
        'lockout procedure.',
    stopConditions: <String>[
      'Missing or damaged guard at any time.',
      'Blade crack, heavy deposit, or base movement.',
    ],
    sources: <SourceRef>[
      SourceRef(
        document: 'AMCA Publication 201 — Fans and Systems',
        section: 'vibration and noise considerations (original summary)',
        reviewStatus: ReviewStatus.sourced,
        note: 'Original summary; no text reproduced.',
      ),
      SourceRef(
        document: 'ISO 10816-3 — mechanical vibration evaluation zones',
        section: 'severity framing for industrial machines',
        reviewStatus: ReviewStatus.sourced,
      ),
    ],
  ),
  KnowledgeRecord(
    id: 'fan.ventilation.performance.v1',
    family: EquipmentFamily.fan,
    components: <String>['fan', 'drive', 'belt', 'dampers'],
    symptom: SymptomCategory.performance,
    symptomText: 'Fan moves less air than expected',
    context: 'Belt- or direct-driven ventilation fan',
    safetyGate: <SafetyQuestion>[
      SafetyQuestion(
        id: 'fan-perf-g1',
        text: 'Is the drive or fan exposed with a guard missing while you '
            'are near it?',
        escalateOn: <AnswerValue>{AnswerValue.yes, AnswerValue.unknown},
        hazards: <Hazard>{Hazard.rotatingComponents, Hazard.damagedGuards},
        stopGuidance: 'Step back, do not touch belts or pulleys, stop the '
            'fan from a safe position if reachable, and have guards '
            'restored before any inspection.',
      ),
    ],
    questions: <Question>[
      Question(
        id: 'fan-perf-q1',
        text: 'What do the inlet and dampers look like?',
        observations: <String>['inlet-or-damper-restricted',
            'inlet-and-dampers-clear'],
      ),
      Question(
        id: 'fan-perf-q2',
        text: 'On a belt drive, what happens at startup?',
        observations: <String>['belt-slip-or-squeal', 'drive-grips'],
      ),
      Question(
        id: 'fan-perf-q3',
        text: 'Are the belts tensioned to the marks or manufacturer '
            'guideline?',
      ),
    ],
    causes: <PossibleCause>[
      PossibleCause(
        id: 'fan-perf-c1',
        title: 'Restricted inlet or stuck dampers',
        detail: 'Blocked screens and closed/stuck dampers cut flow with '
            'no mechanical fault present.',
        supports: <String>['inlet-or-damper-restricted'],
        contradicts: <String>['inlet-and-dampers-clear'],
        hazards: <Hazard>[Hazard.rotatingComponents],
        safeSteps: <String>['Clear the inlet and exercise dampers with the '
            'fan stopped or from outside the guard; keep guards fitted.'],
        stopConditions: <String>['Clearance work near blades requires '
            'isolation first.'],
      ),
      PossibleCause(
        id: 'fan-perf-c2',
        title: 'Drive belt slip (loose, glazed or worn belts)',
        detail: 'Slipping belts lose speed and airflow, often with a '
            'squeal at start — tension and belt condition both matter.',
        supports: <String>['belt-slip-or-squeal'],
        contradicts: <String>['drive-grips'],
        hazards: <Hazard>[Hazard.rotatingComponents],
        safeSteps: <String>['After isolation, check tension and belt '
            'condition to the manufacturer\'s method; replace as a matched '
            'set — never adjust tension while running.'],
        stopConditions: <String>['Belt fraying or chunks missing — stop '
            'before it throws.'],
      ),
      PossibleCause(
        id: 'fan-perf-c3',
        title: 'Wrong rotation or partial blockage downstream',
        detail: 'Correct belt drive but poor flow can still come from '
            'reversed rotation after rewiring, or a blocked discharge '
            'path.',
        supports: <String>['drive-grips', 'yes'],
        contradicts: <String>['belt-slip-or-squeal'],
        hazards: <Hazard>[Hazard.electrical, Hazard.rotatingComponents],
        safeSteps: <String>['Verify rotation only as instructed in the '
            'manual and only by qualified electrical personnel — never '
            'by hand near the impeller.'],
        stopConditions: <String>['Any electrical work is out of scope for '
            'the workshop floor — escalate.'],
      ),
    ],
    nextSteps: <String>[
      'Record airflow observations (feel, gauge, process effect) and '
          'filter/damper state.',
      'Note belt age and last tension check.',
    ],
    escalation: 'Qualified service for electrical rotation checks, bearing '
        'or balance work — after guards are intact and the drive isolated.',
    stopConditions: <String>[
      'Exposed drive with missing guard.',
      'Belt damage or electrical work required.',
    ],
    sources: <SourceRef>[
      SourceRef(
        document: 'AMCA Publication 201 — Fans and Systems',
        section: 'system resistance and drive practice (original summary)',
        reviewStatus: ReviewStatus.sourced,
        note: 'Original summary; no text reproduced.',
      ),
    ],
  ),

  // ── Gearboxes ──────────────────────────────────────────────────────────
  KnowledgeRecord(
    id: 'gearbox.industrial.temperature.v1',
    family: EquipmentFamily.gearbox,
    components: <String>['gearbox', 'bearings', 'lubrication'],
    symptom: SymptomCategory.temperature,
    symptomText: 'Gearbox running hotter than normal',
    context: 'Enclosed industrial gearbox in service',
    safetyGate: <SafetyQuestion>[
      SafetyQuestion(
        id: 'gear-temp-g1',
        text: 'Is there smoke or a burning smell at the gearbox?',
        escalateOn: <AnswerValue>{AnswerValue.yes, AnswerValue.unknown},
        hazards: <Hazard>{Hazard.fireOrSmoke, Hazard.hotSurfaces,
            Hazard.electrical},
        stopGuidance: 'Stop the drive from a safe position, isolate power '
            'per your authorized procedure, and escalate to qualified '
            'service. Do not open a hot gearbox — oil vapour and pressure '
            'can release on the first bolt.',
      ),
    ],
    questions: <Question>[
      Question(
        id: 'gear-temp-q1',
        text: 'What is the oil level and condition through the sight '
            'glass?',
        observations: <String>['level-low', 'dark-or-contaminated',
            'level-correct-and-clean'],
      ),
      Question(
        id: 'gear-temp-q2',
        text: 'Where is the heat concentrated?',
        observations: <String>['hot-at-bearing-area',
            'uniformly-warm-housing'],
      ),
      Question(
        id: 'gear-temp-q3',
        text: 'Is the load or duty beyond the gearbox\'s nameplate rating?',
      ),
    ],
    causes: <PossibleCause>[
      PossibleCause(
        id: 'gear-temp-c1',
        title: 'Lubrication problem (low, degraded or wrong oil)',
        detail: 'Most gearbox heat starts at the oil: low level, old oil '
            'or contamination removes the cooling and film the teeth need.',
        supports: <String>['level-low', 'dark-or-contaminated', 'yes'],
        contradicts: <String>['level-correct-and-clean'],
        hazards: <Hazard>[Hazard.hotSurfaces],
        safeSteps: <String>['On a cooled, isolated unit, check level at '
            'the sight glass; schedule an oil change to the manufacturer '
            'specification — never top up a hot unit or mix oils.'],
        stopConditions: <String>['Metal particles in oil or grinding '
            'noise — stop and escalate before more teeth are damaged.'],
      ),
      PossibleCause(
        id: 'gear-temp-c2',
        title: 'Bearing preload, misalignment or wear',
        detail: 'Heat localised at a bearing housing points at the bearing '
            'itself or an alignment problem rather than the gear mesh.',
        supports: <String>['hot-at-bearing-area'],
        contradicts: <String>['uniformly-warm-housing'],
        hazards: <Hazard>[Hazard.rotatingComponents],
        safeSteps: <String>['Plan an isolated alignment/bearing inspection '
            'per the manufacturer\'s procedure — authorized personnel '
            'only.'],
        stopConditions: <String>['Bearing housing hot enough to smoke '
            'oil, or growling noise — stop.'],
      ),
      PossibleCause(
        id: 'gear-temp-c3',
        title: 'Overload or continuous duty beyond rating',
        detail: 'Sustained overload heats the whole housing and shortens '
            'oil life; the fix is process-side, not protective-device '
            'adjustment.',
        supports: <String>['uniformly-warm-housing', 'yes'],
        contradicts: <String>['no'],
        hazards: <Hazard>[Hazard.suspendedLoad],
        safeSteps: <String>['Record load vs. nameplate; review duty with '
            'qualified personnel. Never raise a thermal protection setting '
            'to keep an overloaded drive running.'],
        stopConditions: <String>['Repeated thermal cut-outs — stop and '
            'escalate.'],
      ),
    ],
    nextSteps: <String>[
      'Note housing temperatures by touch-safe zones (or a non-contact '
          'thermometer) and when they rose.',
      'Record oil hours since change and load conditions.',
    ],
    escalation: 'Qualified service for oil analysis, bearing or alignment '
        'work, and any overload investigation — after isolation per your '
        'lockout procedure.',
    stopConditions: <String>[
      'Smoke, burning smell, or grinding noise.',
      'Metal in the oil or visible gear damage.',
    ],
    sources: <SourceRef>[
      SourceRef(
        document: 'AGMA/ANSI industrial gear lubrication practice '
            '(AGMA 9005)',
        section: 'oil condition, level and temperature guidance (original '
            'summary)',
        reviewStatus: ReviewStatus.sourced,
        note: 'Original summary; no text reproduced.',
      ),
      SourceRef(
        document: 'Machinery\'s Handbook — gear drive practice',
        section: 'enclosed gear drive maintenance',
        reviewStatus: ReviewStatus.sourced,
      ),
    ],
  ),
  KnowledgeRecord(
    id: 'gearbox.industrial.leakage.v1',
    family: EquipmentFamily.gearbox,
    components: <String>['gearbox', 'shaft seals', 'housing gaskets'],
    symptom: SymptomCategory.leakage,
    symptomText: 'Oil leaking from a gearbox',
    context: 'Enclosed gear drive in service',
    safetyGate: <SafetyQuestion>[
      SafetyQuestion(
        id: 'gear-leak-g1',
        text: 'Is oil pooling near hot surfaces, electrical gear, or a '
            'slippery walking area?',
        escalateOn: <AnswerValue>{AnswerValue.yes, AnswerValue.unknown},
        hazards: <Hazard>{Hazard.fireOrSmoke, Hazard.electrical,
            Hazard.hotSurfaces},
        stopGuidance: 'Oil near heat or electrical equipment is a fire '
            'risk: stop the drive, isolate power, and contain the spill '
            'without approaching live or hot parts. Escalate for cleanup '
            'per your workshop procedure.',
      ),
    ],
    questions: <Question>[
      Question(
        id: 'gear-leak-q1',
        text: 'Where does the oil appear?',
        observations: <String>['shaft-seal-weep', 'housing-gasket-seep',
            'fill-or-drain-plug'],
      ),
      Question(
        id: 'gear-leak-q2',
        text: 'Is the oil level above the fill mark?',
      ),
      Question(
        id: 'gear-leak-q3',
        text: 'How old are the shaft seals?',
        observations: <String>['seals-old-or-hardened',
            'seals-recently-replaced', 'not-known'],
      ),
    ],
    causes: <PossibleCause>[
      PossibleCause(
        id: 'gear-leak-c1',
        title: 'Worn shaft seal',
        detail: 'Hardened or worn lip seals weep at the shaft — common on '
            'older units and after dry starts.',
        supports: <String>['shaft-seal-weep', 'seals-old-or-hardened'],
        contradicts: <String>['seals-recently-replaced',
            'housing-gasket-seep'],
        hazards: <Hazard>[Hazard.rotatingComponents],
        safeSteps: <String>['Plan a shutdown for seal replacement; keep '
            'the floor dry meanwhile — slips are the immediate hazard.'],
        stopConditions: <String>['Heavy spray at the shaft — stop before '
            'oil loss becomes a fire or slip risk.'],
      ),
      PossibleCause(
        id: 'gear-leak-c2',
        title: 'Housing gasket degradation or loose joint',
        detail: 'A seeping seam along the housing split line is gasket '
            'failure or uneven bolt load, not a shaft seal.',
        supports: <String>['housing-gasket-seep'],
        contradicts: <String>['shaft-seal-weep'],
        hazards: <Hazard>[Hazard.hotSurfaces],
        safeSteps: <String>['Isolate and cool, then a qualified person '
            're-torques or replaces the gasket — never crack a warm, '
            'oil-filled housing joint on the floor.'],
        stopConditions: <String>['Seepage growing while running — stop '
            'first.'],
      ),
      PossibleCause(
        id: 'gear-leak-c3',
        title: 'Overfill or pressure from a blocked breather',
        detail: 'Oil above the fill mark or a blocked breather pressurizes '
            'the case and pushes oil out of any weak seal.',
        supports: <String>['yes', 'fill-or-drain-plug'],
        contradicts: <String>['no'],
        hazards: <Hazard>[Hazard.storedPressure],
        safeSteps: <String>['On a stopped, cooled unit, check level at '
            'the mark and clear the breather per the manual — relief of '
            'case pressure is for authorized personnel.'],
        stopConditions: <String>['Oil actively being pushed out under '
            'pressure — stop and isolate.'],
      ),
    ],
    nextSteps: <String>[
      'Photograph the leak path and check the oil level on a cool unit.',
      'Record oil hours and any recent top-ups.',
    ],
    escalation: 'Qualified service for seal or gasket replacement on the '
        'gearbox — after isolation and cool-down; oil analysis if metal is '
        'suspected.',
    stopConditions: <String>[
      'Oil at hot surfaces or electrical equipment.',
      'Rapid oil loss while running.',
    ],
    sources: <SourceRef>[
      SourceRef(
        document: 'AGMA/ANSI industrial gear lubrication practice '
            '(AGMA 9005)',
        section: 'leakage, level and breather guidance (original summary)',
        reviewStatus: ReviewStatus.sourced,
        note: 'Original summary; no text reproduced.',
      ),
    ],
  ),

  // ── Conveyors ──────────────────────────────────────────────────────────
  KnowledgeRecord(
    id: 'conveyor.belt.tracking.v1',
    family: EquipmentFamily.conveyor,
    components: <String>['conveyor belt', 'idlers', 'take-up'],
    symptom: SymptomCategory.abnormalBehaviour,
    symptomText: 'Belt mistracking (runs off centre)',
    context: 'Belt conveyor in normal operation',
    safetyGate: <SafetyQuestion>[
      SafetyQuestion(
        id: 'conv-track-g1',
        text: 'Can the conveyor start unexpectedly while you are near the '
            'belt, or are guards removed on a live unit?',
        escalateOn: <AnswerValue>{AnswerValue.yes, AnswerValue.unknown},
        hazards: <Hazard>{Hazard.unexpectedMovement,
            Hazard.rotatingComponents, Hazard.damagedGuards},
        stopGuidance: 'Conveyors start without warning from remote '
            'controls. Stop the belt, isolate and secure the start '
            'controls per your lockout procedure before going near it — '
            'authorized personnel only, guards in place.',
      ),
    ],
    questions: <Question>[
      Question(
        id: 'conv-track-q1',
        text: 'How does the belt run?',
        observations: <String>['tracks-to-one-side',
            'wanders-randomly', 'runs-centred'],
      ),
      Question(
        id: 'conv-track-q2',
        text: 'Are idlers or rollers visibly misaligned, seized or caked '
            'with material?',
      ),
      Question(
        id: 'conv-track-q3',
        text: 'Is material loading centred on the belt?',
        observations: <String>['off-centre-loading', 'centred-loading'],
      ),
    ],
    causes: <PossibleCause>[
      PossibleCause(
        id: 'conv-track-c1',
        title: 'Misaligned or seized idlers',
        detail: 'One angled or caked idler pushes the belt sideways '
            'persistently — usually at the same spot on every pass.',
        supports: <String>['yes'],
        contradicts: <String>['no'],
        hazards: <Hazard>[Hazard.rotatingComponents],
        safeSteps: <String>['With the belt isolated and locked out, '
            'clean and align the idlers per the conveyor manual; never '
            'straighten a running idler by hand.'],
        stopConditions: <String>['Idler seized or smoking — stop before '
            'the belt is damaged.'],
      ),
      PossibleCause(
        id: 'conv-track-c2',
        title: 'Off-centre loading',
        detail: 'A misaligned chute or loader deposits material to one '
            'side; the belt follows the load.',
        supports: <String>['off-centre-loading'],
        contradicts: <String>['centred-loading'],
        hazards: <Hazard>[Hazard.suspendedLoad],
        safeSteps: <String>['Correct the loading point from outside the '
            'guarded area; chutes and hoppers may hold material — clear '
            'them per the plant procedure, not by hand under a load.'],
        stopConditions: <String>['Material spillage building under the '
            'frame — stop and clear safely.'],
      ),
      PossibleCause(
        id: 'conv-track-c3',
        title: 'Uneven take-up tension or worn belt',
        detail: 'A slack or permanently set belt wanders even with good '
            'idlers; tracking adjustment follows the manufacturer\'s '
            'sequence only.',
        supports: <String>['wanders-randomly'],
        contradicts: <String>['tracks-to-one-side'],
        hazards: <Hazard>[Hazard.storedPressure, Hazard.rotatingComponents],
        safeSteps: <String>['Adjust take-up only as the manual directs, '
            'on an isolated belt, in small equal steps; spring-loaded or '
            'weighted take-ups store energy — authorized personnel.'],
        stopConditions: <String>['Take-up mechanism damaged or belt '
            'climbing the structure — stop.'],
      ),
    ],
    nextSteps: <String>[
      'Mark where the belt drifts (which section, which side).',
      'Record loading point condition and recent chute changes.',
    ],
    escalation: 'Qualified service for take-up work, structural repairs '
        'or any adjustment that needs the guards off — after lockout by '
        'authorized personnel.',
    stopConditions: <String>[
      'Belt edge climbing the frame or tearing.',
      'Any work with the belt able to start.',
    ],
    sources: <SourceRef>[
      SourceRef(
        document: 'CEMA — Belt Conveyors for Bulk Materials',
        section: 'belt tracking, idler alignment and take-up practice '
            '(original summary)',
        reviewStatus: ReviewStatus.sourced,
        note: 'Original summary; no text reproduced.',
      ),
    ],
  ),
  KnowledgeRecord(
    id: 'conveyor.belt.slippage.v1',
    family: EquipmentFamily.conveyor,
    components: <String>['conveyor drive', 'pulley', 'belt'],
    symptom: SymptomCategory.performance,
    symptomText: 'Conveyor loses speed or the belt slips at the drive',
    context: 'Belt conveyor under load',
    safetyGate: <SafetyQuestion>[
      SafetyQuestion(
        id: 'conv-slip-g1',
        text: 'Are you within reach of the drive, pulley or belt while it '
            'can move?',
        escalateOn: <AnswerValue>{AnswerValue.yes, AnswerValue.unknown},
        hazards: <Hazard>{Hazard.unexpectedMovement,
            Hazard.rotatingComponents},
        stopGuidance: 'Step out of reach, stop the conveyor, isolate and '
            'secure the start controls before any inspection — conveyors '
            'start remotely without warning.',
      ),
    ],
    questions: <Question>[
      Question(
        id: 'conv-slip-q1',
        text: 'Where does the problem show?',
        observations: <String>['slip-at-drive', 'material-buildup',
            'belt-runs-fine'],
      ),
      Question(
        id: 'conv-slip-q2',
        text: 'Is there squeal or belt polish at the drive pulley?',
      ),
      Question(
        id: 'conv-slip-q3',
        text: 'Is the take-up tension within the marked range?',
      ),
    ],
    causes: <PossibleCause>[
      PossibleCause(
        id: 'conv-slip-c1',
        title: 'Drive pulley slip (worn lagging or low tension)',
        detail: 'A polished or worn pulley face with low tension slips '
            'under load — belt speed drops while the pulley turns.',
        supports: <String>['slip-at-drive', 'yes'],
        contradicts: <String>['belt-runs-fine'],
        hazards: <Hazard>[Hazard.rotatingComponents],
        safeSteps: <String>['Isolate, then inspect lagging and tension '
            'to the manual; lagging replacement is for authorized '
            'personnel with guards off.'],
        stopConditions: <String>['Pulley nose smoking or belt burning '
            'smell — stop immediately.'],
      ),
      PossibleCause(
        id: 'conv-slip-c2',
        title: 'Material build-up on pulleys or idlers',
        detail: 'Build-up changes effective diameter and grip, and often '
            'arrives with belt slip and tracking trouble together.',
        supports: <String>['material-buildup'],
        contradicts: <String>['belt-runs-fine'],
        hazards: <Hazard>[Hazard.rotatingComponents],
        safeSteps: <String>['Clean build-up only with the drive isolated '
            'and locked out; never clear a rotating pulley by hand.'],
        stopConditions: <String>['Build-up causing belt lift or jam — '
            'stop first.'],
      ),
      PossibleCause(
        id: 'conv-slip-c3',
        title: 'Overload or jam downstream',
        detail: 'A blocked chute or seized roller downstream loads the '
            'drive until it slips — the slip is a symptom, not the fault.',
        supports: <String>['yes'],
        contradicts: <String>['no'],
        hazards: <Hazard>[Hazard.suspendedLoad, Hazard.storedPressure],
        safeSteps: <String>['Stop the conveyor, isolate, and clear the '
            'jam per the plant procedure — material in chutes can release '
            'suddenly; treat hoppers as loaded.'],
        stopConditions: <String>['Motor overload trip — do not reset '
            'repeatedly; find the jam first.'],
      ),
    ],
    nextSteps: <String>[
      'Record where slip occurs (drive, tail, loaded or empty run).',
      'Note recent belt, lagging or tension work.',
    ],
    escalation: 'Qualified service for lagging, take-up or drive work — '
        'after lockout and guard removal by authorized personnel.',
    stopConditions: <String> [
      'Burning smell, smoking pulley or repeated overload trip.',
      'Any contact need with a moving belt.',
    ],
    sources: <SourceRef>[
      SourceRef(
        document: 'CEMA — Belt Conveyors for Bulk Materials',
        section: 'drive pulley traction and take-up practice (original '
            'summary)',
        reviewStatus: ReviewStatus.sourced,
        note: 'Original summary; no text reproduced.',
      ),
    ],
  ),

  // ── Hydraulic equipment ────────────────────────────────────────────────
  KnowledgeRecord(
    id: 'hydraulic.system.performance.v1',
    family: EquipmentFamily.hydraulic,
    components: <String>['hydraulic pump', 'filter', 'relief valve'],
    symptom: SymptomCategory.performance,
    symptomText: 'Hydraulic system is slow, weak or lacks force',
    context: 'Powered hydraulic system in service',
    safetyGate: <SafetyQuestion>[
      SafetyQuestion(
        id: 'hyd-perf-g1',
        text: 'Has any line, fitting or component been loosened while the '
            'system is pressurized, or is a line damaged and leaking under '
            'pressure?',
        escalateOn: <AnswerValue>{AnswerValue.yes, AnswerValue.unknown},
        hazards: <Hazard>{Hazard.storedPressure,
            Hazard.hydraulicInjection},
        stopGuidance: 'A pressure leak can inject fluid into tissue — a '
            'medical emergency. Do not search for leaks with your hand: '
            'stop the unit, isolate and fully relieve pressure per the '
            'manufacturer\'s procedure, and escalate to qualified service. '
            'Never tighten or wipe a pressurized leak.',
      ),
    ],
    questions: <Question>[
      Question(
        id: 'hyd-perf-q1',
        text: 'What does the system pressure gauge show under load?',
        observations: <String>['pressure-low', 'pressure-normal'],
      ),
      Question(
        id: 'hyd-perf-q2',
        text: 'What does the filter condition indicator show?',
        observations: <String>['restriction-indicated',
            'filter-clean', 'no-indicator'],
      ),
      Question(
        id: 'hyd-perf-q3',
        text: 'Is the reservoir fluid level low or foamy?',
      ),
    ],
    causes: <PossibleCause>[
      PossibleCause(
        id: 'hyd-perf-c1',
        title: 'Low fluid level or air entrainment',
        detail: 'Low oil or a foamy reservoir means the pump may be '
            'drawing air: sluggish actuators and erratic behaviour follow.',
        supports: <String>['yes'],
        contradicts: <String>['no'],
        hazards: <Hazard>[Hazard.storedPressure],
        safeSteps: <String>['On a stopped, relieved system, check the '
            'reservoir level at the sight glass and top up with the '
            'specified fluid only — never open a reservoir on a live '
            'system.'],
        stopConditions: <String>['Pump noise with low level — stop before '
            'air damage occurs.'],
      ),
      PossibleCause(
        id: 'hyd-perf-c2',
        title: 'Restricted filter or closed valve',
        detail: 'A loading filter or a half-closed ball valve starves the '
            'circuit; the indicator or a pressure drop across the filter '
            'confirms it.',
        supports: <String>['restriction-indicated', 'pressure-low'],
        contradicts: <String>['filter-clean'],
        hazards: <Hazard>[Hazard.storedPressure],
        safeSteps: <String>['Replace the element only after isolation and '
            'pressure relief per the manual — filter housings are '
            'pressure vessels until proven empty.'],
        stopConditions: <String>['Element change on a live circuit is '
            'prohibited — escalate if isolation is unclear.'],
      ),
      PossibleCause(
        id: 'hyd-perf-c3',
        title: 'Worn pump or relief valve set low',
        detail: 'Clean filter, correct level and still low pressure points '
            'at internal pump wear or a relief valve passing/low — both '
            'need instrumented testing.',
        supports: <String>['pressure-low', 'filter-clean'],
        contradicts: <String>['pressure-normal'],
        hazards: <Hazard>[Hazard.storedPressure],
        safeSteps: <String>['Record gauge readings at load; diagnosis of '
            'pump/relief condition requires qualified technicians with '
            'proper instruments — do not open the pump or adjust the '
            'relief valve yourself.'],
        stopConditions: <String>['Any attempt to adjust a relief valve is '
            'out of scope — escalate.'],
      ),
    ],
    nextSteps: <String>[
      'Log gauge readings at idle and under load, plus fluid temperature.',
      'Record fluid type, last change and filter hours.',
    ],
    escalation: 'Qualified hydraulic service for pump, valve or filter '
        'circuit work — always after isolation and full pressure relief by '
        'authorized personnel.',
    stopConditions: <String>[
      'Any pressurized leak or injection-risk spray.',
      'Adjusting pressure controls without qualified instrumentation.',
    ],
    sources: <SourceRef>[
      SourceRef(
        document: 'ISO 4406 — hydraulic fluid cleanliness code',
        section: 'contamination and filtration context (original summary)',
        reviewStatus: ReviewStatus.sourced,
        note: 'Original summary; no text reproduced.',
      ),
      SourceRef(
        document: 'Manufacturer hydraulic safety manuals / occupational '
            'hydraulic-safety guidance',
        section: 'pressure relief and injection-hazard practice',
        reviewStatus: ReviewStatus.sourced,
        note: 'Original summary; no text reproduced.',
      ),
    ],
  ),
  KnowledgeRecord(
    id: 'hydraulic.system.leakage.v1',
    family: EquipmentFamily.hydraulic,
    components: <String>['hydraulic hose', 'fittings', 'cylinder',
        'valve'],
    symptom: SymptomCategory.leakage,
    symptomText: 'Hydraulic fluid leaking from a fitting, hose, cylinder '
        'or valve',
    context: 'Hydraulic circuit in or near service',
    safetyGate: <SafetyQuestion>[
      SafetyQuestion(
        id: 'hyd-leak-g1',
        text: 'Is the leak a fine spray, mist or jet rather than a slow '
            'weep?',
        escalateOn: <AnswerValue>{AnswerValue.yes, AnswerValue.unknown},
        hazards: <Hazard>{Hazard.hydraulicInjection,
            Hazard.storedPressure},
        stopGuidance: 'Never search for a pressure leak with your hand '
            'and never approach a jet: stop the machine from a safe '
            'position, isolate it, relieve stored pressure per the '
            'manufacturer\'s procedure, and escalate. Fluid injection is a '
            'surgical emergency even if the skin looks intact.',
      ),
    ],
    questions: <Question>[
      Question(
        id: 'hyd-leak-q1',
        text: 'Where does the leak appear?',
        observations: <String>['weeping-fitting', 'hose-damage',
            'rod-seal-weep', 'valve-body-seep'],
      ),
      Question(
        id: 'hyd-leak-q2',
        text: 'Is the leak increasing while the system is under load?',
      ),
      Question(
        id: 'hyd-leak-q3',
        text: 'Is the hose older than its service life or showing cracks, '
            'blistering or abrasion?',
      ),
    ],
    causes: <PossibleCause>[
      PossibleCause(
        id: 'hyd-leak-c1',
        title: 'Loose or damaged fitting / aged hose',
        detail: 'Weeping at a fitting or a cracked, blistered hose section '
            'is the most common external leak and can escalate to a jet '
            'under load.',
        supports: <String>['weeping-fitting', 'hose-damage', 'yes'],
        contradicts: <String>['rod-seal-weep', 'valve-body-seep'],
        hazards: <Hazard>[Hazard.hydraulicInjection,
            Hazard.storedPressure],
        safeSteps: <String> [
          'Stop and relieve pressure before any touch; replace hoses to '
              'the manufacturer\'s spec — never splice or repair a '
              'high-pressure hose in the field.',
        ],
        stopConditions: <String>['Spray, blistered hose, or any leak that '
            'gets worse under load — immediate escalation.'],
      ),
      PossibleCause(
        id: 'hyd-leak-c2',
        title: 'Cylinder rod seal wear',
        detail: 'A weep that wets the rod below the seal during stroke is '
            'a worn rod seal — fluid follows the rod into the environment.',
        supports: <String>['rod-seal-weep'],
        contradicts: <String>['hose-damage'],
        hazards: <Hazard>[Hazard.storedPressure, Hazard.suspendedLoad],
        safeSteps: <String>['Plan a shutdown for seal replacement; support '
            'the load before disturbing any cylinder — suspended loads '
            'must be blocked, not held by hydraulics.'],
        stopConditions: <String>['Load drifts or sinks — block the load '
            'first, then escalate.'],
      ),
      PossibleCause(
        id: 'hyd-leak-c3',
        title: 'Valve body or manifold seepage',
        detail: 'Seepage at a valve body often comes from a tired O-ring '
            'or loose cavity plug — a circuit-level repair.',
        supports: <String>['valve-body-seep'],
        contradicts: <String>['hose-damage', 'rod-seal-weep'],
        hazards: <Hazard>[Hazard.storedPressure],
        safeSteps: <String>['Isolate and relieve the entire circuit, then '
            'a qualified technician re-seals the valve — no field '
            'tightening under pressure.'],
        stopConditions: <String>['Seepage turning into a spray under load '
            '— stop first.'],
      ),
    ],
    nextSteps: <String>[
      'Photograph the leak from a safe distance; note whether it appears '
          'under load only.',
      'Record hose age and any recent service.',
    ],
    escalation: 'Qualified hydraulic service for any hose replacement, '
        'seal job or valve work — after lockout and full pressure relief by '
        'authorized personnel. Suspected injection injury: seek immediate '
        'medical care.',
    stopConditions: <String>[
      'Spray or mist at any pressure.',
      'Any injection event — medical emergency, not a workshop repair.',
    ],
    sources: <SourceRef>[
      SourceRef(
        document: 'Manufacturer hydraulic safety manuals / occupational '
            'hydraulic-safety guidance',
        section: 'leak inspection and injection-hazard practice',
        reviewStatus: ReviewStatus.sourced,
        note: 'Original summary; no text reproduced.',
      ),
    ],
  ),
];

/// Lookup helpers — deterministic, catalogue-order.
List<KnowledgeRecord> recordsFor(EquipmentFamily family) =>
    kKnowledgeRecords
        .where((KnowledgeRecord r) =>
            r.family == family && r.runnable)
        .toList(growable: false);

/// Finds the reviewed record for a family + symptom (+ optional component
/// filter). Returns null when nothing matches — the caller shows the honest
/// insufficient-information state instead of inventing content.
KnowledgeRecord? findRecord({
  required EquipmentFamily family,
  required SymptomCategory symptom,
  String? component,
}) {
  for (final KnowledgeRecord r in kKnowledgeRecords) {
    if (!r.runnable) continue;
    if (r.family != family || r.symptom != symptom) continue;
    if (component != null &&
        component.isNotEmpty &&
        !r.components.any((String c) =>
            c.toLowerCase().contains(component.toLowerCase()))) {
      continue;
    }
    return r;
  }
  return null;
}
