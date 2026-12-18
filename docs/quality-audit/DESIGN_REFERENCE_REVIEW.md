# Reference review and source mapping — not a rendered visual comparison

Review authority is `docs/final-design/Design_System.md`: owner-approved physical Home first, accepted Welcome/Units/Foundation second, original 13 crops third, V4 proposals pending approval. All 13 numbered crops, both physical Home images and Welcome/Units image were viewed as references. No current-app images or recordings were supplied; a source file containing a color or widget cannot establish actual pixel geometry, artwork quality, touch/scroll behavior or visual parity. Other supplied assets and every implementation widget have not yet been individually compared.

| Reference | Reference observation | Candidate implementation for subsequent source/device review |
|---|---|---|
| `Home_APK_top.webp`, `Home_APK_scrolled.webp` | Blue task cards, industrial renders, Home header, four-tab nav and recent projects/empty state | `app/lib/features/home/presentation/home_screen.dart`, `widgets/task_card.dart`, `widgets/recent_projects_section.dart`, `app/lib/features/shell/presentation/app_bottom_nav.dart` |
| `Welcome_Units_V2.png` | Two views: welcome/skip with three benefits, then metric/imperial selection and equivalence diagram | `app/lib/features/onboarding/presentation/`, `app/lib/features/settings/presentation/units_screen.dart` |
| `01-home.webp` | Compact reference for Home task cards and recent project | `home_screen.dart`, task-card and header widgets; physical Home has precedence |
| `02-tools.webp` | Two-column grid of six tool destinations, white cards, selected Tools tab | `app/lib/features/tools/presentation/tools_screen.dart`, `widgets/tool_tile.dart`, `domain/tool_module.dart` |
| `03-bearing-finder.webp` | Dimension/designation switch, labelled bearing dimensions and tolerance | `app/lib/features/identify/presentation/bearing_finder_screen.dart` |
| `04-matches.webp` | Distinguishable 6204 variants and Compare/Save actions | `app/lib/features/identify/presentation/matches_screen.dart`, `compare_screen.dart` |
| `05-cut-plan.webp` | Proportioned cut layout, metrics, parts, export/save | `app/lib/features/cutting/presentation/cut_plan_screen.dart`, `widgets/solver_layout_painter.dart` |
| `06-project-detail.webp` | Project status, reducer visual, linked work rows and quote | `app/lib/features/projects/presentation/project_detail_screen.dart` |
| `07-bolt-thread.webp` | Bolt artwork, identify/reference actions and standards | `app/lib/features/identify/presentation/fastener_screen.dart`, `thread_reference_screen.dart` |
| `08-machine-doctor.webp` | Industrial motor hero and three task actions | `app/lib/features/machine_doctor/presentation/machine_doctor_hub_screen.dart` |
| `09-projects.webp` | Project filters, list/cards and create action | `app/lib/features/projects/presentation/projects_screen.dart`, `widgets/` |
| `10-calculators.webp` | Six grouped tiles plus more calculators | `app/lib/features/tools/presentation/calculators/calculator_library_screen.dart` |
| `11-3d-viewer.webp` | Model viewport, rotate/explode/measure/layers controls | `app/lib/features/library3d/presentation/viewer_screen.dart`, `viewer_painter.dart` |
| `12-material-library.webp` | Distinct material-category artwork and entries | `app/lib/features/tools/presentation/materials/materials_library_screen.dart` |
| `13-settings.webp` | Settings grouped rows, icon chips and back navigation | `app/lib/features/settings/presentation/settings_screen.dart`; About is explicitly unavailable (`QA-022`) |

Source-level observations: `app/lib/core/theme/app_colors.dart` declares blue `#0057B8`, canvas `#EFF3F9`, navy and white tokens consistent with the documented direction; `app/lib/core/theme/app_typography.dart` names Manrope. This establishes declarations only, not that every widget uses them or that fonts load correctly. `home_screen.dart` uses a `CustomScrollView` with header and search inside its sliver; its introductory comment claiming fixed header/search does not match that source structure. Whether this matches the owner's physical scrolling behavior must be observed; do not treat the comment as a design requirement or silently redesign.

Remaining visual work: compare all states at matched device dimensions to approved images; inspect asset ownership/licensing and selected artwork versus rejected alternatives, every dialog/sheet, dark/light and system insets, animation, keyboard/scroll, contrast, focus, semantics, touch targets and 320dp/200% text. A current screenshot/recording and owner clarification are required for visual acceptance, not for all source-level inspection.
