# Airport Empire — UI production design system

> **Status:** design package for project-owner review. **Nothing here is
> integrated into production scenes.** Implementation remains Freebuff's,
> after approval. Branch: `arena/ui-visual-refinement`.
> Machine-readable tokens: `assets/design/design_tokens.json`.
> Technique/performance audit: `docs/VISUAL_REFINEMENT_AUDIT.md`.
>
> **World consistency:** palette and materials are derived from the two
> official references (airport masterplan + four-angle reference sheet) —
> silver-white terminal roofs, blue-grey glass, warm concrete aprons, lush
> field green, aviation blue. No other game's interface, logos, or assets
> are copied. The supplied pre-alpha screenshot was studied only as a
> cautionary contrast (flat grey, cluttered chrome) — its layout is not used.

---

## 1. Screen index (1280×720)

| # | Screen | File | Milestone honesty |
| --- | --- | --- | --- |
| 1 | Main gameplay HUD | `ui_m2_mockup.svg` | **M2** — slim top bar, flight list, selected-flight panel, runway strip |
| 2 | Flight operations panel | `screen_flight_operations.svg` | **M2** — flight table, runway queue, gate summary |
| 3 | Financial information panel | `screen_finances.svg` | Design concept — economy is **M3**, not in M2 (labelled on screen) |
| 4 | Gate information panel | `screen_gates.svg` | **M2** — Gate 1/2 cards, automatic assignment explainer |
| 5 | Runway status panel | `screen_runway.svg` | **M2** — holder, queue, strip diagram |
| 6 | Land purchasing interface | `screen_land_purchase.svg` | Design concept — **M3** (prices match the reference sheet parcels) |
| 7 | Expansion management screen | `screen_expansion.svg` | Design concept — later milestone (labelled on screen) |
| 8 | Pause / settings menu | `screen_pause_settings.svg` | Design concept — settings system not built yet |
| 9 | Contextual building-selection panel | `screen_building_selection.svg` | **M2** selection pattern; upgrade action is an **M3 proposal** (labelled) |

PNG screenshots of every screen: `assets/design/screenshots/`.
Component/state/motion reference: `assets/design/component_sheet.svg`.

Locked M2 facts honoured on every screen: two gates, one shared runway,
automatic gate assignment, plain player wording (no coordinates, axis
labels, or internal state names), fictional airlines/aircraft only.

## 2. Colour tokens

UI surfaces (graphite/charcoal system):

| Token | Value | Use |
| --- | --- | --- |
| Panel gradient | `#272F36 → #1D2228` | All panels (one cached gradient texture) |
| Top bar gradient | `#20262D → #171B1F` | Slim top information bar |
| Raised | `#262E35` | Selected rows, buttons, chips |
| Divider | `#394049` (fading gradient) | Separators, borders |
| Text / muted | `#E8ECEE` / `#9AA3AB` | Primary / secondary text |
| Accent (aviation blue) | `#6E9BB8` | Selection, primary action, links — the only brand accent in the HUD |
| Status amber / green / red | `#D9A441` / `#7FB069` / `#C26A5E` | Operational status only — never decoration |

World palette (from the references, for scene/UI harmony):

| Token | Value | Source in reference |
| --- | --- | --- |
| Terminal roof silver | `#D8DEE2` | Curved white terminal roofs |
| Terminal glass | `#7FA3C0` | Blue-grey glazed façades |
| Apron concrete | `#8E9494`, joint `#7E8585` | Warm grey aprons |
| Field green gradient | `#77875F → #57684E` | Landscaped surrounds (muted, not saturated) |
| Asphalt gradient | `#3B3F45 → #2A2D32` | Runway/taxiways |
| Brand gold | `#D9A441` | Reference-sheet logo only; **not** used as HUD brand fill |

Materials (for later scene work): concrete roughness .95, asphalt .9,
painted markings .6, glass .15 α.85 (ambient reflection only — no SSR),
metal trim .35/.85. One existing directional light; no added lights; no
post-processing (Godot 4.8 Compatibility has no HDR/SSAO — see audit).

## 3. Typography

Barlow (SIL Open Font License), weights 400/600 only, sizes 24/16/13/11:

- **24/600** — screen-critical numbers/names (flight code, balance).
- **16/600** — panel titles, status lines.
- **13/400** (+600 for values) — body rows.
- **11/400** (+600) — labels, footers; 1px tracking on sheet labels only.
- Sentence-case headings (`Flights`, `Selected flight`) — no tracked
  uppercase shouting in the HUD.
- **Tabular numerals** on every money, time, percentage, and flight code.
- Natural aviation wording: "Waiting for runway", "Ready for departure",
  "Runway in use". No internal state names anywhere.

## 4. Spacing, grid, radii, elevation

- 8px grid; 16px safe inset; panels inset 16px from screen edges.
- Radii: panels 8, controls 6, chips pill (status chips only).
- Elevation: E1 (list/cards) dy2 blur4 25%; E2 (details/modal) dy6 blur10
  38%; 1px top highlight (white 7%); panels 92–97% opacity over a dimmed,
  vignetted backdrop (20% on HUD, up to 62% behind modal).
- Airport stays ≥75% of the HUD screen; full panels dim the backdrop
  further instead of hiding the world under opaque slabs.

## 5. Components

Top bar (56px; 48px pause button) · panel (E1/E2, gradient + highlight) ·
flight row (dot·code·aircraft·status·gate) · selected-row accent edge ·
gate card (icon, state chip, aircraft, progress) · KPI card · bar row ·
ledger row · status chip · progress bar · primary/ghost/disabled/danger
buttons · toggle (44×24) · segmented control (quality) · modal ·
context panel with accent edge · bottom status strip.

## 6. Icon rules

One family: 2px stroke, round caps/joins, transparent fill, drawn on an
18–20px grid (flight, gate, runway, money, clock, lock, check). Status is
always dot + text label — colour never carries meaning alone.

## 7. Interaction states

- **Default / selected:** raised fill + 4px accent edge (rows) or accent
  stroke (gate card, parcel).
- **Pressed:** 80ms, slightly darker (spec in component sheet).
- **Hover:** PC-testing nicety only; never required on Android.
- **Disabled/locked:** muted fill/text, lock icon + reason in words
  ("Not enough funds yet"). Locked parcels/projects show price + lock.
- **Waiting:** amber dot pulses 1600ms ease-in-out (opacity 1→.35→1).

## 8. Motion

Panel-in 180ms, details reveal 160ms (`cubic-bezier(.2,.7,.2,1)`),
pressed 80ms, reward float M3-only 900ms. All motion is transform/opacity
— no layout thrash, no shader cost.

## 9. Mobile scaling & safe areas

Design canvas 1280×720 landscape (`canvas_items` + `expand` in
`project.godot`). Minimum touch target 48dp. 16px safe inset on all sides
(notch/home-indicator safe). Panels dock to edges so `expand` growth adds
backdrop, not stretched UI. PC testing uses the same layout; hover is
progressive enhancement only.

## 10. Performance contract

Every effect is baked/authored (gradients, vignette in texture, contact
shadows, one cached UI gradient). Zero added lights, zero post passes, no
planar reflections/SSAO/volumetric fog (unsupported in Compatibility
anyway), no high-res textures. Full per-technique costs: audit §4–§5.

## 11. Review gate

All nine screens + this system are **for review before production
integration**. No scene, script, or economy logic was touched. M3-labelled
screens (finances, land, expansion, upgrades) are design concepts only and
must not be read as M2 features.
