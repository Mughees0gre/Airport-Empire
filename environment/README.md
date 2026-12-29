# Airport Environment Package — isolated, reusable 3D assets (Godot 4.8)

A modular, production-ready environment kit for Airport Empire: terminal,
control tower, hangar, service building, perimeter, roads/parking,
landscaping and lighting/props — plus a demonstration assembly scene.
Built for the project's Compatibility (OpenGL 3.3) renderer and Android
landscape target: shared materials, low-segment primitive meshes,
`MultiMesh` for repeats, **zero scripts, zero plugins, zero external assets**.

> Status: **static-review validated; not yet engine-rendered** (see
> "Verification" — capture the listed screenshots once Godot 4.8 is available).
> Nothing in production is modified by this package; integration is a
> separate, owner-approved step.

## Contents (46 files)

```
environment/
  README.md
  materials/                         28 shared StandardMaterial3D (.tres)
    concrete_light/mid/dark · asphalt · asphalt_light
    grass · grass_light · grass_dark        (mowing stripes, ground)
    glass_blue (metallic) · blue_grey_panel · white_metal · grey_metal
    dark_roof · accent_blue
    marking_white · marking_yellow        (thin paint strips, no decals)
    chainlink (transparent, unshaded, double-sided)
    gravel · mulch · foliage · foliage_light · trunk · rock
    lamp_lens / beacon_red (emission) · orange_cone · solar_panel · water_tank
  scenes/
    terminal_building.tscn           57 mesh instances — main hall, wings,
                                     glass curtain + mullions, sign band,
                                     skylights, entrance canopy + columns,
                                     two parked jet bridges
    control_tower.tscn               18 — base block, tapered square shaft,
                                     glass cab, balcony, roof radar, beacon
    aircraft_hangar.tscn             46 — segmented doors with ribs/windows,
                                     sloped roof + monitor clerestory,
                                     columns, saddled fuel tank
    service_building.tscn            25 — offices, roller-shutter dock,
                                     HVAC, storage tank, solar panel
    perimeter_fence_segment.tscn     7 — 24 m chain-link bay, MultiMesh posts
    perimeter_gate.tscn              31 — 24 m bay, closed sliding leaf,
                                     red/white barrier arm, control box + lamp
    roads_parking.tscn               74 — road with curbs/lines/dashes,
                                     24-bay parking with wheel stops, sidewalk,
                                     planters/verges (60 m module)
    landscaping.tscn                 25 — 36×24 m plot; MultiMesh trees (7
                                     trunks/14 canopies), shrubs (11), rocks (6)
    airport_environment_demo.tscn    104 — full assembly: context runway,
                                     apron + joints, taxiway link, all buildings,
                                     closed perimeter loop with south gate,
                                     landscaping, lights/props; own
                                     WorldEnvironment + Sun + Camera3D
    props/
      light_pole.tscn (6)            floodlight_tower.tscn (12)
      runway_edge_light.tscn (3)     windsock.tscn (8)
      airfield_sign.tscn (8)         traffic_cones.tscn (15, 5 cones)
      bollards.tscn (15, 5 bollards) security_camera.tscn (5)
```

## Placement & orientation (all scenes, local space)

- Origin at ground centre of each asset; all geometry built upward (+Y).
  Place on `y=0` (demo uses `y≈0.2` on slabs).
- Fences/roads run along **local X**; buildings face **local +Z**
  (terminal glass/doors/jet bridges toward +Z; hangar doors toward +Z;
  service loading dock toward −Z; gate barrier/leaf face ±Z).
- Instances orient by rotating Y; see the demo scene for worked examples
  (fence corners, 90° building rotations, landscaping reuse at 6 positions/scales).
- Dimensions are real-metre scale: terminal ≈ 58×20 m plinth, 36 m hall to
  ≈8 m; tower ≈30 m with beacon; hangar 36×24 m to ridge ≈13.5 m;
  perimeter segments span 24 m so a loop tiles exactly
  (demo: 168×144 m with gate bay centred on the south side).

## Materials & licensing

- Every mesh is a built-in Godot primitive (`BoxMesh`, `CylinderMesh`,
  `SphereMesh`, `PlaneMesh`, `TorusMesh`) generated procedurally — **no
  downloaded, scanned or copyrighted assets; no attribution required**.
  Details are geometry (panels, mullions, ribs, stripes) rather than textures,
  which suits the Compatibility renderer and keeps memory tiny.
- All scenes share `environment/materials/*.tres`; edit a `.tres` once and
  every asset updates. Palette: grey concrete/asphalt, natural greens,
  white/grey/blue architecture, safety yellow/orange accents.

## Performance notes (mobile-conscious)

- Roughly 0.1–1.7k triangles per asset (low-segment cylinders/spheres);
  the whole demo assembles to well under ~50k triangles before instancing.
- Repeats use `MultiMesh` (fence posts, trees/canopies, shrubs, rocks);
  deduped mesh resources inside scenes; materials shared via ext-resources.
- No scripts, no particles, no transparency except the fence pane and
  glass (opaque metallic). Props are plain meshes — add lights/camera
  control in the consuming scene, not here.
- Suggested use: instance these scenes; for very large repeats consider
  merging static runs in the host scene (out of scope for this package).

## Verification performed

- **Structural validation PASS** (scripted, all 17 scenes + 28 materials):
  `load_steps` accounting, unique sub-resource ids, every `ExtResource` /
  `SubResource` reference resolves, every ext-resource path exists inside
  the package, node parents/sibling names valid, `MultiMesh` buffers exactly
  `instance_count × 12` floats (Godot 4.8 `TRANSFORM_3D` format), no script
  references anywhere.
- **Engine rendering: NOT TESTED in the authoring sandbox** — no Godot 4.8
  binary was downloadable there (egress/SSL failures on three attempts).
  Format follows 4.8-stable source (`scene/resources/multimesh.cpp`,
  `servers/rendering` buffer layout, `Node3D.look_at` convention).

## Screenshot list (capture in Godot 4.8 before integration sign-off)

Open `environment/scenes/airport_environment_demo.tscn` and capture:

1. `env_demo_overview.png` — default camera: whole airfield assembly.
2. `env_terminal.png` — terminal front ¾ view (glass, canopy, jet bridges).
3. `env_tower_hangar.png` — control tower + hangar from the apron.
4. `env_gate_roads.png` — south gate, barrier and roads/parking module.
5. `env_landscaping_props.png` — plot detail with trees, poles, cones.
6. `env_each_asset.png` — each `scenes/*.tscn` opened individually
   (front ¾ view) to confirm standalone framing/materials.

## How to test / use

1. Open the project in Godot 4.8; open any `environment/scenes/*.tscn`
   individually — no import errors, no missing resources expected.
2. Instance assets into a level scene (drag from FileSystem); set Y-rotation
   per the orientation notes above. Do not instance the demo's ground/runway
   slabs into production without review — they are context for the demo only.
3. Iteration: select a material in `environment/materials/` to restyle all
   assets; edit node transforms inside a scene to adjust details.
4. Run the demo scene directly (F6) to preview the full assembly with its
   built-in lighting/camera.

## Limitations / known notes

- Flat-shaded primitives with material-only detail (no textures/decals);
  believable at gameplay distance, stylised up close by design.
- Chain-link is a translucent pane (reads correctly at distance); replace
  with an alpha-scissored texture if the project later adds one.
- Doors/gate are closed and static (no animation rigs) — intended for
  environment dressing; gameplay interaction belongs to the consuming scene.
- No collision shapes: add StaticBody3D in the host scene where blocking is
  wanted (slabs/buildings intentionally left collision-free here).
- Demo placement (runway west of apron, buildings north/east/west, gate
  south) is illustrative; production layout integration is a separate task.
