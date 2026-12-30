# Hero terminal section — usage & verification notes

First major environment milestone: one finished, reusable hero section
(curved-roof glass terminal + two occupied aircraft stands + apron +
landside roads/landscaping + lighting + reference-matching cameras),
built as modular scenes in `environment/hero/scenes/` with shared
materials in `environment/materials/hero_*.tres`. See
`environment/repaired/AUDIT.md` for the defect audit of the previous
demo and the isolated repairs.

## Run it (Godot 4.8, Compatibility renderer)

Open `environment/hero/scenes/hero_terminal_demo.tscn` and play the
scene (F6). Three camera presets are included; `OverviewCamera` is current:

- **OverviewCamera** `(105, 68, 128) -> (0, 2, 8)` — high wide view of
  the whole slice: terminal, both stands with aircraft/jet bridges,
  apron and runway.
- **StandCloseupCamera** `(44, 5.5, 8) -> (27, 3, 23)` — close-up of
  the east stand: nose, forward fuselage, engine under the wing and
  jet bridge at the door.
- **LandsideCamera** `(-34, 9, -84) -> (8, 3, -24)` — from the main
  access road toward the landside facade, canopy and tower.

All three forwards were validated numerically at generation time
(error 0.000000 against the intended direction).

## Assets

| Scene | Contents | Notes |
| --- | --- | --- |
| `terminal_hero.tscn` | 80 m terminal: 15-segment curved barrel roof, full-height glass both facades, columns/transoms/braces, warm interior cores, sign bands, gate pods, landside canopy/doors | Airside faces +Z, landside −Z. Ground slab top at local y 0.9 |
| `airliner_hero.tscn` | Narrow-body airliner (~35 m): fuselage/nose/tailcone, MultiMesh window rows (21/side), cheatlines, doors, swept 4-segment wings + winglets, engines, fin with gold stripe, landing gear | Nose faces −Z, wheels touch local y 0 |
| `jet_bridge_hero.tscn` | Rotunda, fixed + telescoping tunnels with ribs/window strips, cab/bellows, wheeled bogie | Tunnel extends local +Z; bellows face at local z ≈ 15.75 |
| `aircraft_stand_hero.tscn` | Stand markings: red/white safety envelope, yellow lead-in/stop bars, equipment box, no-park hatch, chocks, GPU + cable, 2 baggage carts, cones | Overlay scene: place on an apron surface (see Y table) |
| `road_car_(blue\|white\|grey)_hero.tscn` | Road car variants (body colour differs): body/trim, glass cabin + roof panel, lights, wheels/hubs | Forward +X, wheels touch local y 0 |
| `hero_apron.tscn` | 150×58 m apron slab with joints, service road/walkway, south taxiway with markings, drains, instanced light poles/floodlights | Slab top at local y 0.18 |
| `hero_landside.tscn` | Sidewalk, drop-off road + crosswalks, 2 parking fields, connector roads, main access road with median/sidewalks, "International Airport" sign, palms/round trees/hedges/lamps | Sign front faces −Z (toward main road) |
| `hero_terminal_demo.tscn` | Self-contained demo: ground, runway + taxiway links + edge lights, instanced clean segment scenes (hills, tree belts, city clusters), tower, hero modules, 8 static cars, WorldEnvironment + Sun | Does **not** instance any of the five stray-line-defective originals |

New shared materials: `hero_roof_white`, `hero_roof_grey`, `hero_glass`,
`hero_glass_dark`, `hero_interior_warm` (emissive), `hero_aircraft_white`,
`hero_aircraft_yellow`, `hero_tyre`. Everything else reuses the existing
palette in `environment/materials/` for one consistent look.

## Placement contract (Y offsets that matter)

| Pair | Offset | Why |
| --- | --- | --- |
| `hero_apron` slab top | local y **0.18** | reference surface for the airfield side |
| `aircraft_stand_hero` over `hero_apron` | instance y **+0.19** | markings/equipment sit just proud of slab |
| `airliner_hero` on stand/apron | instance y **+0.18** | gear wheels touch slab top |
| `jet_bridge_hero` on apron | instance y **+0.18** | bogie wheels touch slab top |
| `terminal_hero` | instance y **0** | own ground slab (top y 0.9) |
| `hero_landside` elements | instance y **0** | road boxes sit on local y 0 ground plane |

Demo layout: terminal `(0,0,-10)`, apron `(0,0,28)`, landside
`(0,0,-38)`, stands/aircraft at `(±24,·,30)` yawed **−42°** (angled
nose-in), jet bridges placed/yawed (48°) so the cab bellows meet the
forward-left aircraft doors (computed from the door positions, ±0.3 m
standoff), runway along X at `z=+92` (south/airside) with taxiway links
at `x=±24` joining apron taxiway (`z≈57–67`) to the runway.

## Verification evidence (honest scope)

- **Structural validator PASS** over all hero + repaired scenes:
  zero bare/invalid lines, every `ExtResource`/`SubResource` resolves,
  external resources exist inside `environment/`, `load_steps` counts
  match, node parents declared before use, no duplicate node paths,
  MultiMesh buffer lengths = `instance_count × 12`, and the three demo
  camera forwards match their intended directions.
- **Geometric preview renders** (custom z-buffer renderer over the
  authored scene data — **not** Godot): Hero/Apron/Landside views were
  inspected for layout, overlaps and orientation; this caught and
  fixed the runway being on the landside, a camera blocked by the
  airport sign, floating jet-bridge bogies, cockpit panes buried in
  the nose sphere, and an underswept fin stripe.
- **Engine: NOT TESTED.** No Godot binary is available in the sandbox
  used for this pass (GitHub release assets are egress-blocked; see
  AUDIT.md). Do not treat the previews above as engine screenshots.

## What to verify on first Godot open (acceptance checklist)

1. Play `hero_terminal_demo.tscn`; confirm no load errors and capture
   real screenshots from Hero/Apron/Landside cameras.
2. Check glass transparency sorting: warm interior cores should tint
   evenly through both facades (transparent glass over opaque emissive
   planes — standard Godot order, but confirm on Compatibility).
3. Check jet-bridge cab/bellows contact at both aircraft doors and
   that bogies rest on the apron.
4. Check the landside sign text legibility from LandsideCamera and
   that no camera is blocked by props.
5. Confirm the instanced original segments (hills/tree belts/city/
   landscaping/parking canopy/tower/props) match expectations —
   note their MultiMesh instances render with transposed basis
   (AUDIT Finding 4): positions correct, foliage yaw mirrored.

## Mobile / performance notes

- Static scenes only — no scripts, no per-frame cost in the hero set.
- Shared materials throughout (8 new hero materials + existing palette);
  no image textures, so memory is negligible and Compatibility-renderer
  safe. Flat-shaded primitive construction is deliberate (gameplay
  distance stylisation, consistent with the existing package).
- Airliner windows are one MultiMesh per side (1 draw call each);
  foliage repeats in instanced segments are MultiMesh-based.
- Heaviest scenes by node count: `hero_landside` (~296 nodes, mostly
  small static meshes/shared materials), `terminal_hero` (~194),
  `airliner_hero` (~69), `aircraft_stand_hero` (~75). All suitable for
  the existing 36/18 NPC population budget model; no expensive effects
  (no volumetrics, no per-object lights beyond the Sun + emissive
  materials).
