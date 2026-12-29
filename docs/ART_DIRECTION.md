# Airport Empire — Art Direction

> **Status:** Design-only visual identity guide for M2/M3. It does **not** change
> any scene, script, material, or `project.godot` setting. Proposed 3D scenery
> changes are recommendations for the scene owner (Freebuff) to approve and apply
> in the M2 scene integration — see §10.
>
> **Base inspected:** `origin/main` at `db5adaa` (includes `docs/M2_ARCHITECTURE.md`,
> `scripts/simulation/reservation_manager.gd`, M1 `scenes/Airport.tscn` /
> `scenes/Aircraft.tscn`, `ARCHITECTURE.md`, `project.godot`).
> **Engine:** Godot 4.8, GL Compatibility renderer, Android/mobile + PC testing,
> landscape. **Companion docs:** `docs/UI_M2_M3_DESIGN.md`,
> `assets/design/ui_m2_mockup.svg`, `assets/design/ui_m3_mockup.svg`.

---

## 1. Identity in one sentence

**A bright, toy-like low-poly airport seen from a high 3/4 top-down camera,
governed by a dark “apron slate” UI** — sky blue and signal yellow carry the
world; slate panels, white type, and small semantic accents carry the interface.
It should read instantly as *runway / gates / aircraft*, never as a generic
mobile-dashboard template.

Design pillars:

1. **Read the airport first.** The 3D field stays visible behind translucent
   panels; the HUD never covers both gate pads or the runway centreline.
2. **Two gates, one runway — always legible.** East vs. west is labelled in
   words and position, never colour alone (§2, §8).
3. **Flat colour, chunky silhouettes.** No textures, gradients-as-decoration,
   photoreal detail, or glossy glass. Shape and colour do the work.
4. **Calm operations-board UI.** Slate panels, one primary action per panel,
   generous touch targets, status written out (`FREE`, `OCCUPIED`, `LOCKED`,
   `HELD`) instead of icon-only codes.

### 1.1 Reference-informed direction (tycoon references, studied 2026-12-29)

Four external tycoon/management references were studied for *common language
only* — no branding, logos, names, or exact layouts are copied. The shared
direction adopted here:

- **Saturated flat low-poly world** (reference: isometric airport map):
  lush green field, near-black asphalt with crisp white markings, white
  terminal volumes with **cyan striped roofs**, white aircraft with one
  coloured tail/nose accent, a blue/white control tower with a signal-yellow
  cab cap. Target field colours are proposed in §3.5 (scene-owner change).
- **Chunky toy buttons** (reference: idle-tycoon HUD): big rounded squares
  (14–18 px radius) with a soft darker “bottom chunk” shadow edge, bold
  white glyphs, and one short label where ambiguity is possible. Icon-first,
  thumb-reachable along the bottom corners; the only sanctioned near-gradient
  is a subtle two-tone top-light on these buttons — no glossy glass.
- **Top resource bar + finance ribbons** (references: idle-tycoon top bar;
  inn-management daily strips): runway/gate status and (in M3) money live in
  a persistent top bar with large tabular numerals; income/expense appear as
  slim coloured ribbons (green `+`, red `−`) directly under it / in Finance.
- **Management data panel** (reference: inn “data” tab): tabbed panel with
  coloured category bars, daily-balance summary bar, and uniform list rows
  (icon + line items + one green action button). Airport Empire applies this
  to Finance/history (M3) and to gate/flight lists (M2).
- **Flight details pattern** (reference: flight-schedule screen): selected
  flight shown as a details card — aircraft glyph, fictional type, prominent
  gate, state-coloured time blocks. The reference’s dense weekly timetable
  grid is **not** adopted for the mobile HUD (too dense at phone size); it is
  noted as a possible future wide-screen/M4 scheduling view only. Its real
  airline codes and aircraft types are not used — Airport Empire flight codes
  and types remain fictional (§3.3).

---

## 2. Locked world facts (do not redesign around these)

Source: `scenes/Airport.tscn`, `docs/M2_ARCHITECTURE.md` §1.1/§3.5 (decided).

| Element | Locked fact |
| --- | --- |
| Runway | One shared runway. Box `(12, 0.2, 70)` at `(0, 0.1, 0)` → `X ∈ [-6, 6]`, `Z ∈ [-35, 35]`, runs along **Z**. |
| **Gate 1** | **East (+X)** — `Stand` at **`(18, 0.7, 12)`**. Taxiway `X ∈ [6, 21]`, `Z ∈ [10, 14]`. |
| **Gate 2** | **West (−X)** — **`(-18, 0.7, 12)`**, mirrored across the runway. Taxiway `X ∈ [-21, -6]`, `Z ∈ [10, 14]`. |
| Landing | Shared `Landing` path `(0,8,-45) → (0,0.7,-30) → (0,0.7,12)`: approach from **−Z**, roll toward **+Z**. |
| Takeoff | Shared `Takeoff` path `(0,0.7,-30) → (0,0.7,20) → (0,10,50)`: travel toward **+Z**. |
| Camera | `Camera3D` at `(0, 55, 40)` looking at origin → **+Z is nearest the camera** (bottom of screen in top-down schematics), −Z is far (top). |
| Arrival taxi | `Landing` ends at `(0, 0.7, 12)` on the runway; aircraft leaves east (+X) for Gate 1 or west (−X) for Gate 2. M2 planning splits this into `RunwayExit` (to a clear point past `X = ±6`) then `TaxiIn` — runway is held until `RunwayExit` ends (`M2_ARCHITECTURE.md` §3.5–3.6). |
| Departure taxi | Gate → `TaxiOut` → `(0, 0.7, 12)` → back along runway to `(0, 0.7, -30)` → shared `Takeoff`. Runway is held from the start of `TaxiOut` to the end of `Takeoff`; the gate is released when `TaxiOut` ends (aircraft on runway). |

```text
                     -Z  (far · landing approach comes from here)
                          │
   Gate 2  ●──────────────┼──────────────●  Gate 1
  (-18,12) WEST           │           (18,12) EAST
                          │
                     +Z  (near camera · takeoff travel/climb-out)
        one shared runway, X[-6,6] Z[-35,35] — centre column
```

Accessibility rule implied by the geometry: **both gates reach the runway at
`Z = 12` from opposite sides and both are usable whenever unlocked and free.**
No design (label, panel, pad colour, or mockup) may swap east/west, put both
gates on one side, or imply a second landing path, second runway, or extra gate.

---

## 3. Colour palette

### 3.1 Locked scene colours — extracted from the actual `.tscn` files

New materials and UI accents **must reuse these first** so world and HUD feel
like one product. Values below are the real albedo/background values in
`Airport.tscn` / `Aircraft.tscn` / `WorldEnvironment`, converted to HEX.

| Token | HEX | Godot `Color(r,g,b)` (approx.) | Source in scene | Role |
| --- | --- | --- | --- | --- |
| `--sky` | `#87BFEB` | `0.53, 0.75, 0.92` | `WorldEnvironment` background | Sky, horizon, app backdrop tint |
| `--ground` | `#A0A0A0` | `0.628, 0.628, 0.628` | `Ground` plane (100×100) | Ground/apron base |
| `--asphalt` | `#303234` | `0.189, 0.195, 0.203` | `Runway` material override | Runway surface |
| `--taxiway` | `#404045` | `0.25, 0.25, 0.27` | `Taxiway` material override | Taxiway strips (both gates) |
| `--stand` | `#F2D133` | `0.95, 0.82, 0.20` | `StandMarker` (unshaded) | Gate pad / stand marker |
| `--marking` | `#FFFFFF` | default white albedo | Runway marking boxes (unshaded) | Centreline dashes, edges, gate numbers |
| `--aircraft` | `#E6E6EB` | `0.90, 0.90, 0.92` | `Aircraft/Body` | Fuselage/body |
| `--accent` | `#D91A1A` | `0.85, 0.10, 0.10` | `Aircraft/Nose` | Nose + airline accent stripe/tail |

Deliberately **excluded:** the warm `#FFF5B1` stored in one marking
*surface* material. Those marking nodes also carry a white `material_override`,
which takes precedence in Godot, so the warm tint never renders. Do not build a
“warm threshold” token or UI colour from it; markings are white (`--marking`).

### 3.2 Derived UI palette (proposed — presentation layer only)

Derived by darkening `--asphalt`/`--sky` family hues so panels sit naturally
over the bright world. These are UI tokens, not new scene materials.

| Token | HEX | Use |
| --- | --- | --- |
| `--ui-panel` | `#16232E` | Panel fill (94–97% opacity), top/bottom bars |
| `--ui-panel-2` | `#223443` | Raised cards, selected rows, modal body |
| `--ui-line` | `#3D5A73` | 1–2 px borders, dividers |
| `--ink` | `#0E1720` | Panel shadow/edge, text on light chips |
| `--text` | `#F4F8FB` | Primary text on slate |
| `--text-muted` | `#A9BFD1` | Secondary text, captions (≥13 px only) |
| `--primary` | `#2D9CDB` | Primary action (Assign / Confirm / Unlock) |
| `--primary-ink` | `#FFFFFF` | Text on `--primary` |
| `--success` | `#2FBF71` | FREE, runway free, income `+`, saved |
| `--warning` | `#F2A93B` | REQUESTED, QUEUED/waiting, turnaround in progress |
| `--danger` | `#DB3A3A` | REJECT, occupied/error text, expense `−` (close to `--accent`, kept for UI legibility) |
| `--gold` | `#FFC94D` | Money balance and rewards only (harmonises with `--stand`, brighter for numerals) |
| `--locked` | `#8A9BA8` | LOCKED gate, disabled-but-explained controls |
| `--chip-free` / `--chip-busy` / `--chip-lock` | `#1E4D38` / `#4D3A14` / `#3A4754` (tints of success/warning/locked) | Status chip backgrounds behind white text |

Usage ratio target in every mockup: **~70% world colour (sky/ground/asphalt/
white aircraft), ~20% slate UI, ~10% semantic accents** (yellow pads/gold money,
green/amber/red status). If a screen is mostly accent colour, it is wrong.

### 3.3 Fictional airline liveries (proposal — no real airlines/aircraft)

All flight/aircraft names in mockups and docs are invented. The simulation keys
flights by `StringName` (e.g. `&"SK318"`); display strings add a space only in
labels where noted in `UI_M2_M3_DESIGN.md`.

| Fictional code | Airline (invented) | Aircraft type (invented) | Livery accent |
| --- | --- | --- | --- |
| `SK318` | Skylark Air | V200 *Lark* | `--accent` red nose/tail (matches current `Aircraft.tscn`) |
| `NV042` | Northwind | K90 *Kestrel* | Sky blue `#2D9CDB` tail/stripe |
| `OR771` | Orbit Air | M410 *Merlin* | Teal `#1F9E8A` tail/stripe |
| `TL204` | Trailine | V200 *Lark* | Mustard `#E3A008` tail/stripe |

Rules: white fuselage (`--aircraft`) always; **one** accent colour per aircraft
used on nose band, tail fin, and a thin fuselage stripe; accent never covers
wings + body + tail together. Type name is shown beside the flight code so the
player learns silhouettes, not just numbers.

### 3.4 Contrast & colour-alone rule

- White `--text` on `--ui-panel`: high contrast — body text lives on slate.
- Dark `--ink` text only on light chips (`--stand`, `--gold`, white pads).
- `--text-muted` is captions/labels only, never the sole carrier of a deadline,
  price, or status.
- **Status is never colour-only.** Every coloured dot/chip is paired with a
  word (`FREE`, `OCCUPIED — SK318`, `RESERVED — LANDING`, `LOCKED`,
  `RUNWAY HELD — OR771`). This also protects colour-vision-deficient players
  and anyone reading a small phone screen in sunlight.

### 3.5 Target environment palette — proposal (reference-informed, not yet in scene)

The M1 scene’s grey ground (`--ground #A0A0A0`) is a placeholder. The polished
tycoon target below is what the mockups show; applying it is a scene-owner
material change, after which the locked table in §3.1 should be updated to
match — until then §3.1 remains the truth for the shipped scene. Runway,
taxiway, stand, marking, sky, and aircraft tokens do **not** change.

| Proposed token | HEX | Use |
| --- | --- | --- |
| `--grass` | `#69B84F` | Ground/field (replaces placeholder grey in target look) |
| `--grass-light` | `#84CC68` | Flat ground patches, far field |
| `--grass-dark` | `#4E9A3D` | Tree canopies, field edge, apron shadow patches |
| `--roof-cyan` | `#25A9C7` | Terminal roof base |
| `--roof-stripe` | `#BFEAF5` | Terminal roof stripes (geometry bands, not texture) |
| `--building` | `#F2F5F7` | Terminal/tower walls (near `--aircraft`) |
| `--glass` | `#2FA8C9` | Window bands on terminal/tower (flat, opaque) |

Trees/cones follow the same flat rule: chunky cone/sphere canopies in
`--grass-dark`, trunks in plain brown `#8A5A33` if added. No textured ground,
no photoreal grass — the reference look is flat colour fields separated by
asphalt, exactly as in §4.

---

## 4. Low-poly 3D style rules

### 4.1 Geometry

- **Boxes and prisms first.** The current game is already box-built (runway,
  taxiway, stand marker, aircraft body/nose boxes). Keep that language:
  chamfered/rounded boxes read as “low-poly model kit” and stay cheap on the
  Compatibility renderer.
- **Exaggerated, top-down-readable silhouettes.** Aircraft are oversized
  relative to the pads so type + livery are identifiable from the gameplay
  camera. Wings are broad flat slabs, tails are single vertical fins, engines
  (if added) are short cylinders capped flat — never detailed multi-part models.
- **Flat ground planes, no sculpted terrain.** Rolling detail, if any, is a few
  large flat-shaded low wedges/blocks at the field edge, outside the play area.
- **Markings are geometry, not textures:** thin boxes (`0.3 × 0.05 × 5` dashes
  already in scene) in `--marking` white, unshaded. Taxiway centrelines in
  `--stand` yellow; gate numbers as simple white block numerals or canvas
  labels (§6), not painted textures.
- **Repeat with variation, not detail:** runway dashes, pad corners, and small
  apron blocks repeat identically; variety comes from aircraft liveries and
  status colours, not from clutter props.

### 4.2 Materials & lighting

- `StandardMaterial3D` flat albedos from §3.1; **unshaded** for pads/markings
  (as the current stand marker/markings already are) so status colour is exact
  in any light. Shaded (per-pixel) for runway/taxiway/ground/aircraft bodies to
  keep the existing look.
- **One directional light + ambient, as now:** keep the existing
  `DirectionalLight3D` and `WorldEnvironment` (sky `#87BFEB`, ambient energy
  `0.5`). Clear-midday feel; no golden-hour grading, no dynamic day/night in
  M2/M3 scope.
- **No expensive effects:** no volumetrics, no high-res shadows, no particle
  weather/smoke in the prototype. The only sanctioned “effects” are UI-scale:
  pad pulse when a gate is selectable/free, a small `+$/−$` float on money
  change, and aircraft-path motion itself.
- Compatibility-renderer budget: keep decorative node counts tiny; merge static
  markings under the existing `Markings` node pattern. Test on a real Android
  device early (`ARCHITECTURE.md` §10) — the editor look is not proof.

### 4.3 Runway, taxiways, gates, terminal

- **Runway:** `--asphalt` slab, white centreline dashes, white edge feel via
  dashes only (no extra geometry needed). One runway, shared — UI wording is
  always “the runway”, never Runway 1/2.
- **Taxiways:** `--taxiway` slabs along `Z = 12` on both sides, yellow
  centreline. East taxiway exists in M1 (`(13.5, 0.1, 12)`); the west taxiway
  for Gate 2 (`(-13.5, 0.1, 12)`, `BoxMesh(15, 0.2, 4)`) is part of Freebuff’s
  M2 scene work — this guide specifies its look/position, it does not add it.
  Keep taxiway tops at the same height as the runway top; no overlapping
  coplanar slabs junction-by-junction (avoid z-fighting flicker where taxiway
  meets runway: abut, don’t stack).
- **Gate pads:** `--stand` yellow marker (`BoxMesh(4.5, 0.04, 5.5)`) under each
  stand, plus a slightly larger apron slab in `--taxiway`/ground tone so the
  yellow reads as a painted stand box, not a floating tile. Pad status is told
  by a floating label chip (§8) + pad tint pulse, not by repainting the pad a
  different base colour permanently.
- **Gate/terminal appearance (proposal for M2 scene owner):** a low, flat-roofed
  terminal block behind (north, −Z side of) each pad: white walls
  (`--building`, target §3.5), **cyan striped roof** (`--roof-cyan` bands with
  `--roof-stripe`, target look; interim slate `#223443` is acceptable until the
  target materials land), a row of flat window boxes (`--glass`), and a
  gate-number sign in `--stand` on slate.
  One small control-tower block near the field centre-north for orientation.
  Buildings are **scenery only** — they must not cover pads, paths, or the
  runway, and are never a third “gate”.
- **Ground props (sparingly):** a handful of flat-colour blocks (baggage carts,
  cones in `--accent`/`--stand`, chunky light poles) kept off taxi paths.
  Per `ARCHITECTURE.md` §10: no simulated passenger crowds; people, if ever
  shown, are a few static low-poly figures. Default for M2/M3: none.

### 4.4 Aircraft appearance

Build on the current `Aircraft.tscn` boxes (`Body 3×1×4` white, `Nose` red at
`Z = -2.2` — nose toward −Z in local space, i.e. forward along the path):

- Fuselage: elongated box/capsule-prism in `--aircraft`, nose band in the
  airline accent (§3.3), cockpit as a single dark slate box inset on top-front
  (`#223443`), never a transparent canopy material stack.
- Wing: one broad flat slab through the fuselage mid-point, slight dihedral
  via two angled slabs if budget allows; tailplane slab + single vertical fin
  in accent colour. Wheels: two/three small dark boxes (`--asphalt`), visible
  mainly in profile — at gameplay zoom they are silhouette, not detail.
- Orientation reads from above: nose accent + fin make heading obvious (nose
  leads along the path; landing/departing aircraft point toward **+Z** —
  down-screen toward the camera — parked aircraft nose toward the taxiway).
- No spinning props/blur discs needed at this scale; a static 2-blade slab or
  none at all (jet-style) is fine and cheaper. Choose per aircraft type in the
  data definitions when M4 adds types; M2 keeps one hull, four liveries.

---

## 5. Lighting & atmosphere

- **Sky:** flat `#87BFEB` environment background (existing). Mockups may use a
  two-stop sky gradient (`#87BFEB → #C9E6FA` at the horizon) **only as
  presentation art**; the shipped scene keeps the flat colour unless the scene
  owner approves a sky change.
- **Light:** existing directional light, warm-white, no shadows-heavy setup;
  ambient `0.5`. Aircraft/pads must not blow out to pure white against
  `--ground` — white fuselage needs the slate outline/shadow side to separate.
- **Atmosphere:** clean air, no fog in M2/M3 (fog would mute the far landing
  approach at −Z, which the player must see). If haze is ever added, it is a
  very light far-plane tint approved with camera framing (§9).
- **Time/mood:** permanent clear midday. Night mode, weather, and seasons are
  out of scope for the prototype (`ARCHITECTURE.md` §2) and are not designed here.

---

## 6. Typography

No font asset ships in the repo today, so the design must not depend on a
downloaded display face:

- **Typeface:** a humanist/geometric **sans stack** — in Godot, use the platform
  default font with bold weight for headings, or a licensed open sans added as
  a proper asset later (record source/licence per `ARCHITECTURE.md` §12).
  Mockup SVGs specify `Arial, Helvetica, "Noto Sans", sans-serif` stack so they
  render identically in browser preview and print.
- **Hierarchy at the 1280×720 reference size** (logical px; scales with
  `canvas_items` stretch already set in `project.godot`):

  | Role | Size / weight | Case | Use |
  | --- | --- | --- | --- |
  | Display money | 24–28 px bold, tabular figures | — | Balance pill (M3) |
  | Panel title | 19–22 px bold | UPPER | `FLIGHT REQUESTS`, `FINANCE` |
  | Card title (flight/airport) | 18–20 px bold | Flight codes upper | `SK318 · V200 Lark` |
  | Body | 15–17 px regular | Sentence | Rewards, ETAs, reasons |
  | Label/chip | 12–14 px bold | UPPER, letterspaced in mockups | `FREE`, `LANDING`, `HELD` |
  | Caption | 13–14 px regular | Sentence | Footnotes, “placeholder” notes |

  Absolute floor: **no essential text below 13 px** at reference size.
- **Numbers:** tabular lining figures for money/timers so balances don’t jitter;
  currency as `$1,150` (comma separator, no decimals in M3 prototype);
  countdowns as `mm:ss`.
- **Names:** flight = fictional code + type (`SK318 — V200 Lark`); gates always
  numbered **with side word** in panels (`Gate 1 · EAST`, `Gate 2 · WEST`) so a
  mirrored-context mistake is visible in text, not just on screen position.
- Uppercase is for labels/titles only — body copy stays sentence case for
  readability on phones.

---

## 7. Iconography & motion

- **Geometric, stroke-light icons** drawn from the same box/triangle language
  as the 3D models: paper-plane/takeoff glyph for flights, runway strip for
  the shared runway, pad square for gates, lock for locked, coin/`$` for money,
  clock arc for turnaround/queue. No emoji, no bitmap icon packs.
- **One icon + one word:** icons support the adjacent text label; they never
  replace it (pause/settings gear are the only accepted icon-only buttons, and
  they carry tooltips/accessibility names in implementation).
- **Motion (presentation only, <300 ms):** panels slide/fade ≤200 ms; free-gate
  pads pulse slowly (one gentle scale/alpha cycle ~1.6 s) only while a flight
  awaits assignment; money delta floats up and fades (~900 ms). No bounces,
  spins, or screen-shake — this is an operations game, calm is the brand.
- Respect reduced-motion if the platform exposes it: pulse/float become fades.

---

## 8. UI visual language (bridge to the UI specification)

Full dimensions/states live in `docs/UI_M2_M3_DESIGN.md`; the visual rules are:

- Panels: `--ui-panel` fill at 94–97% opacity, 12–14 px corner radius, 1–2 px
  `--ui-line` border, subtle drop edge. Corners are gently rounded (friendly),
  not pill-slabs and not sharp dashboard rectangles — echoing chamfered models.
- Buttons (chunky tycoon style, §1.1): primary = `--primary` fill/white text,
  56–64 px tall; secondary = `--ui-panel-2` fill/`--text` text with `--ui-line`
  border; danger-text = transparent fill, `--danger` text/border (Reject);
  disabled = `--locked` text on `--ui-panel-2` **with the reason written
  beside/below it**. Corner/nav buttons are >=52 px rounded squares with a
  soft darker bottom edge (drawn as a 4 px offset rect/shadow, not gloss).
- Chips/pills: state chips are dark tints (§3.2) with 12–14 px bold uppercase
  text and a small shape glyph (● free, ▲ landing/departing, ■ occupied,
  drawn lock shape — as vector shapes, not emoji) so state survives greyscale.
- World labels: small slate chips anchored over each gate pad and the runway,
  connected by a short leader dot — the bridge between the 3D field and panels.
  Labels name the gate/flight they describe (`GATE 1 · EAST — SK318`).
- Money appears **only** in M3 surfaces (balance pill, finance panel, history,
  unlock dialog, toasts). M2 mockups show no currency anywhere, per milestone scope.

---

## 9. Camera & framing note (design requirement, not a scene change)

With Gate 2 mirrored at `X = -18`, the existing camera `(0, 55, 40)` squeezes
both pads toward the screen edges in the mockups’ field of view. Requirement
for the M2 scene owner to verify on device: **both pads, both taxiways, and the
runway ends stay inside the landscape safe area at 16:9 and at taller phones
(18:9/20:9 `expand`)**, with HUD panels open. If a slight pull-back/up-tilt is
needed, that is a one-line camera transform change by the scene owner — this
guide flags it, it does not apply it.

---

## 10. Handoff & boundaries

**This guide recommends; it does not implement.** Specifically:

- Scene/script owners keep sole write access to `scenes/Airport.tscn`,
  `scenes/Aircraft.tscn`, all `.gd` files, and `project.godot`
  (`ARCHITECTURE.md` §11: no concurrent scene edits; Freebuff integrates M2).
- If the palette, gate positions, or direction conventions here ever conflict
  with `M2_ARCHITECTURE.md` or the scene, **the scene/architecture win** and
  this guide must be corrected — raise it, don’t silently diverge.
- Suggested implementation order for the scene owner: (1) verify camera framing
  with both pads; (2) west taxiway + stand marker mirroring the east pair;
  (3) terminal/tower blocks; (4) aircraft wing/tail/cockpit slabs + liveries;
  (5) HUD scenes under `res://scenes/ui/` per the UI spec. Each step is a
  separate reviewed change.

---

## 11. Accuracy checklist (art direction)

- [x] Gate 1 = **+X** `(18, 0.7, 12)` east; Gate 2 = **−X** `(-18, 0.7, 12)` west.
- [x] One shared runway; shared `Landing` (from −Z) and `Takeoff` (toward +Z); +Z nearest camera.
- [x] Both gates reachable from `(0, 0.7, 12)` along `Z = 12`.
- [x] No extra gates, no second runway, no real airline/aircraft names.
- [x] Scene colours quoted from the actual `.tscn` values; warm hidden marking tint excluded.
- [x] Reference-informed (§1.1) without copying any other game's branding, logos, exact layouts, real airline/aircraft names, or real airport codes.
- [x] Design-only: no production file modified by this document.
