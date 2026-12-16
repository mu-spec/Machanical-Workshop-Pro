/// Reviewed component-inspection checklists (Phase 07, m65).
///
/// Equipment-specific only where general practice is genuinely supported:
/// bearings, seals, drives, guards/fasteners, hydraulic hoses and belt
/// conveyors. Every checklist is a **visual, external, guarded** inspection
/// with explicit safety prerequisites — it never opens a machine, never
/// touches a live part, and completing it never constitutes clearance to
/// operate (stated as [kInspectionNoClearanceStatement]).
///
/// Items record description, applicability, safety prerequisite, outcome,
/// user note, optional attachment and an unresolved flag — all owned by the
/// caller (the inspection screen / repository); these types are the
/// vocabulary.
library;

/// Outcome states for one checklist item.
enum InspectionOutcome {
  satisfactory('Satisfactory'),
  requiresAttention('Requires attention'),
  notInspected('Not inspected'),
  notApplicable('Not applicable');

  const InspectionOutcome(this.label);

  final String label;
}

/// One item in a reviewed checklist.
class ChecklistItem {
  const ChecklistItem({
    required this.key,
    required this.description,
    this.safetyNote = '',
    this.initial = InspectionOutcome.notInspected,
  });

  final String key;
  final String description;

  /// Shown with the item when it applies (e.g. "only after isolation").
  final String safetyNote;
  final InspectionOutcome initial;
}

/// A component checklist.
class ChecklistDefinition {
  const ChecklistDefinition({
    required this.key,
    required this.title,
    required this.applicability,
    required this.prerequisites,
    required this.items,
  });

  final String key;
  final String title;

  /// Which equipment families / contexts this checklist applies to.
  final String applicability;

  /// Safety prerequisites shown before the first item — mandatory framing.
  final List<String> prerequisites;
  final List<ChecklistItem> items;
}

/// Honest statement rendered at completion — a checklist is never a safety
/// certificate.
const String kInspectionNoClearanceStatement =
    'A completed checklist records what you observed at one moment. It is '
    'not a safety certificate and does not authorize anyone to operate the '
    'equipment — clearance stays with your workshop\'s qualified personnel '
    'and the manufacturer\'s procedures.';

const String kInspectionIllustrativeNotice =
    'These items are reviewed general guidance for external, visual '
    'inspection with the equipment isolated per your procedures. Actual '
    'inspection steps require job-specific risk assessment and the '
    'manufacturer\'s documentation.';

/// The shipped checklists.
const List<ChecklistDefinition> kChecklists = <ChecklistDefinition>[
  ChecklistDefinition(
    key: 'bearing.external',
    title: 'Bearing — external visual check',
    applicability: 'Pumps, fans, gearboxes, conveyors — bearing housings '
        'visible with guards fitted',
    prerequisites: <String>[
      'Equipment stopped and isolated per your lockout procedure by '
          'authorized personnel before any close inspection.',
      'Guards remain fitted; this is a look-listen-feel-from-outside check '
          'only — no probing of running machinery.',
    ],
    items: <ChecklistItem>[
      ChecklistItem(
        key: 'clean',
        description: 'Housing free of heavy dust, product build-up and '
            'old grease',
      ),
      ChecklistItem(
        key: 'mounting',
        description: 'Mounting bolts visible, seated, none obviously loose '
            'or missing',
      ),
      ChecklistItem(
        key: 'seepage',
        description: 'No oil or grease weeping past the seals',
      ),
      ChecklistItem(
        key: 'discoloration',
        description: 'No heat discoloration or baked grease on the housing',
        safetyNote: 'If the housing is hot to a safe non-contact check, '
            'record "requires attention" and stop — do not touch.',
      ),
      ChecklistItem(
        key: 'noise-record',
        description: 'Any growl or rumble noted while it ran is recorded '
            'in the observation note',
      ),
    ],
  ),
  ChecklistDefinition(
    key: 'seal.external',
    title: 'Seal — external visual check',
    applicability: 'Pumps and gearboxes with visible shaft seals',
    prerequisites: <String>[
      'Equipment stopped and isolated per your procedure; surfaces may be '
          'hot — allow cool-down.',
      'No loosening of any pressurized or oil-filled joint.',
    ],
    items: <ChecklistItem>[
      ChecklistItem(
        key: 'weep',
        description: 'No active weep or drip at the shaft seal',
      ),
      ChecklistItem(
        key: 'staining',
        description: 'No fresh staining trail below the seal',
      ),
      ChecklistItem(
        key: 'cracking',
        description: 'Seal area free of cracks, hardening or damage',
      ),
      ChecklistItem(
        key: 'floor',
        description: 'Floor beneath is dry — leak residue cleaned per '
            'workshop procedure',
      ),
    ],
  ),
  ChecklistDefinition(
    key: 'drive.belt-coupling',
    title: 'Belt / coupling — external check',
    applicability: 'Belt drives and couplings with guards fitted',
    prerequisites: <String>[
      'Equipment stopped and locked out; guards stay fitted for this '
          'inspection — removal is a separate authorized task.',
      'Never reach toward a belt, pulley or coupling that can move.',
    ],
    items: <ChecklistItem>[
      ChecklistItem(
        key: 'guards',
        description: 'Drive guards complete, secure, no cracks or missing '
            'fasteners',
      ),
      ChecklistItem(
        key: 'belt-condition',
        description: 'Belt free of fraying, chunks missing and glazing '
            '(visible through guard openings)',
        safetyNote: 'Look only — belt replacement needs isolation and '
            'guard removal by authorized personnel.',
      ),
      ChecklistItem(
        key: 'misalignment',
        description: 'Pulleys and belts appear aligned; no obvious offset',
      ),
      ChecklistItem(
        key: 'tension-mark',
        description: 'Tension marks / indicators within the marked range '
            'if provided',
      ),
      ChecklistItem(
        key: 'debris',
        description: 'No build-up between belts, on pulleys or in the '
            'guard',
      ),
    ],
  ),
  ChecklistDefinition(
    key: 'guards.fasteners',
    title: 'Guards & fasteners — walk-around',
    applicability: 'All machines before and after service work',
    prerequisites: <String>[
      'Walk-around with the equipment de-energized where your procedure '
          'requires it; do not open any enclosure.',
    ],
    items: <ChecklistItem>[
      ChecklistItem(
        key: 'all-guards',
        description: 'All guards present and secured; no missing panels',
      ),
      ChecklistItem(
        key: 'no-interlock-defeat',
        description: 'No bypassed or taped-over interlock switches',
        safetyNote: 'A defeated interlock is an immediate escalation: stop '
            'and report — do not operate.',
      ),
      ChecklistItem(
        key: 'fasteners',
        description: 'No visibly loose or missing external fasteners',
      ),
      ChecklistItem(
        key: 'labels',
        description: 'Nameplate and safety labels legible',
      ),
      ChecklistItem(
        key: 'area',
        description: 'Area around the machine clear of spillage and '
            'obstructions',
      ),
    ],
  ),
  ChecklistDefinition(
    key: 'hydraulic.hose',
    title: 'Hydraulic hose & fitting — external check',
    applicability: 'Hydraulic power units, cylinders and hose runs',
    prerequisites: <String>[
      'System stopped and fully depressurized per the manufacturer\'s '
          'procedure before any close approach.',
      'Never search for a leak with your hand; a fine spray is a stop-and-'
          'escalate condition (injection hazard).',
    ],
    items: <ChecklistItem>[
      ChecklistItem(
        key: 'spray',
        description: 'No spray, mist or active jet anywhere on the circuit',
      ),
      ChecklistItem(
        key: 'hose-surface',
        description: 'Hoses free of blisters, cracks, abrasion and '
            'hardening',
      ),
      ChecklistItem(
        key: 'fittings',
        description: 'Fittings dry, none visibly loose or corroded',
      ),
      ChecklistItem(
        key: 'routing',
        description: 'Hoses routed away from hot surfaces and moving parts; '
            'no chafing at supports',
      ),
      ChecklistItem(
        key: 'sleeves',
        description: 'Protective sleeves and spiral wrap in place',
      ),
    ],
  ),
  ChecklistDefinition(
    key: 'conveyor.belt',
    title: 'Belt conveyor — external walk-down',
    applicability: 'Belt conveyors',
    prerequisites: <String>[
      'Conveyor stopped and start controls secured per your lockout '
          'procedure — conveyors start remotely without warning.',
      'Stay clear of the belt path; no idler is straightened by hand while '
          'the belt can move.',
    ],
    items: <ChecklistItem>[
      ChecklistItem(
        key: 'tracking',
        description: 'Belt runs centred on the idlers along the inspected '
            'length',
      ),
      ChecklistItem(
        key: 'spillage',
        description: 'No spillage building under the frame or at loading '
            'points',
      ),
      ChecklistItem(
        key: 'idlers',
        description: 'No visibly seized, missing or badly misaligned idlers '
            '(visual only)',
      ),
      ChecklistItem(
        key: 'damage',
        description: 'Belt free of tears, missing chunks and exposed cords',
      ),
      ChecklistItem(
        key: 'guards',
        description: 'Tail pulley and drive guards present and secure',
      ),
    ],
  ),
];

ChecklistDefinition? findChecklist(String key) {
  for (final ChecklistDefinition c in kChecklists) {
    if (c.key == key) return c;
  }
  return null;
}

/// True when every item has been touched (no item left `notInspected`
/// unless explicitly `notApplicable`). Completion is a *record state*, never
/// an operating clearance — see [kInspectionNoClearanceStatement].
bool isChecklistComplete(Map<String, InspectionOutcome> outcomes) {
  if (outcomes.isEmpty) return false;
  for (final ChecklistDefinition c in kChecklists) {
    for (final ChecklistItem item in c.items) {
      final InspectionOutcome? o = outcomes[item.key];
      if (o == null || o == InspectionOutcome.notInspected) return false;
    }
  }
  return true;
}

/// Keys recorded as unresolved — surfaced in the service report.
List<String> unresolvedKeys(Map<String, InspectionOutcome> outcomes) {
  final List<String> out = <String>[];
  for (final ChecklistDefinition c in kChecklists) {
    for (final ChecklistItem item in c.items) {
      if (outcomes[item.key] == InspectionOutcome.requiresAttention) {
        out.add(item.key);
      }
    }
  }
  return out;
}
