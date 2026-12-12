# Design drift analysis — rejected direction vs. approved reference

**Purpose:** a precise account of what changed between the rejected Concept A and the owner-approved
reference, so no trace of the old direction leaks into implementation.

| Area | Rejected (Concept A) | Approved reference | Action |
|---|---|---|---|
| Canvas | `#F4F6F5` cool off-white | `#EFF3F9` cool blue-grey | Replace token |
| Surface | `#FFFFFF` | `#FFFFFF` + `#F9FAFD` row tint | Add `surface50` |
| Brand | Teal `#12665F` | **Precision blue `#0057B8`** | Replace entirely |
| Accent | Rust `#B65B22` | Amber **only** inside status chips and offcut cells | Scope down |
| Headings | `#192C35` slate-blue | **`#0A1930` deep navy**, weight 800 | Replace |
| Secondary text | `#536671` | `#5F6E85` | Replace |
| Typeface | IBM Plex Sans / Mono | **Manrope** (+ optional JetBrains Mono) | Replace |
| Heading weight | 600 semibold | **800 extra-bold, tight tracking** | Replace |
| Screen margin | 20dp | **16dp** | Replace |
| Card radius | 16dp | **18dp** | Replace |
| Card fill | White + 1px border, no gradient | **Blue gradient on task cards** | Add gradient |
| Shadows | "Restrained" | **Soft, wide, present on all cards** | Strengthen |
| Iconography | Phosphor, 1.7dp stroke | **Material Symbols Rounded**, variable weight | Replace |
| Hero imagery | Photographic, pale studio ground | **Transparent cut-outs on gradients**, studio-lit | Replace |
| Depth | Flat, hairline-led | **Layered: gradient cards, frosted panels, ghost headers** | Replace |
| Nav active state | Teal text only | **Blue pill + blue label** | Replace |
| Primary button | Flat 48dp | **52dp gradient** | Replace |
| Search field | 12dp radius rectangle | **Pill, 52dp** | Replace |
| Status | Text + colour | **Tinted chips** | Replace |
| Density | Very low, spacious to a fault | **Spacious but information-dense cards** | Adjust |
| Feel | Editorial, quiet, technical | **Commercial product, confident, engineered** | Replace |

## What survived the change

These were *organisational* decisions, and the owner approved them in principle:

- Four-destination navigation, settings in the header.
- Four-verb model: Identify · Fabricate · Diagnose · Engineer.
- Home limited to three task cards.
- Five layout archetypes and the 62-screen inventory.
- Results live on their own screen, never a toast.
- Units rendered beside values, never implied.
- Absence over disclaimers for unverified features.
- Architecture, data model, engines, offline-first stance.

## Why the first direction was rejected — an honest reading

The rejected concepts were **too quiet**. They treated restraint as premium: hairline borders, no
shadows, monochrome, editorial spacing. That reads as "well-designed" to a designer and as
"cheap" to a workshop owner comparing against commercial engineering apps, which use bold blue,
photoreal renders, gradient cards and strong depth.

The approved reference is confident: saturated brand colour, heavy display type, 3D hero artwork on
every first-impression surface, layered depth. The lesson carried forward:

> Premium, for this product and this audience, means **richness and material realism**, not
> minimalism. Restraint belongs in the information architecture — not in the surface treatment.

This is recorded so the failure mode is not repeated in any future screen.
