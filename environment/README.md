# Airport Environment Package — isolated, reusable 3D assets (Godot 4.8)

A modular living-airport environment kit for Airport Empire: terminal,
control tower, hangar, service building, perimeter, roads/parking,
landscaping, distant surroundings, lighting/props and a reusable NPC
population system — plus static and living demonstration scenes.
Built for the project's Compatibility (OpenGL 3.3) renderer and Android
landscape target: shared materials, low-segment primitive meshes,
`MultiMesh` for repeats, lightweight pivot-animated NPCs and authored
route graphs. The static world scenes contain no scripts; the NPC scenes
use only the six first-party GDScript files documented below. There are
no plugins and no external/downloaded assets.

> Status: **structurally validated and GDScript-parse tested; not yet
> engine-rendered** (see "Verification" — capture the listed screenshots
> once Godot 4.8 is available). Nothing in production is modified by this
> package; integration is a separate, owner-approved step.

## Contents (86 files)

```
environment/
  README.md
  materials/                         47 shared StandardMaterial3D (.tres)
    concrete_light/mid/dark · asphalt · asphalt_light · service_road
    grass · grass_light · grass_dark · terrain_far        (mowing stripes, distance)
    glass_blue (metallic) · blue_grey_panel · white_metal · grey_metal
    dark_roof · accent_blue · paving_stone · background_wall(_blue) · background_roof
    marking_white · marking_yellow        (thin paint strips, no decals)
    chainlink (transparent, unshaded, double-sided)
    gravel · mulch · foliage(_light) · vegetation_dark · trunk · rock · hill_rock
    garden_accent · water_feature
    lamp_lens / beacon_red (emission) · orange_cone · solar_panel · water_tank
    npc_skin_light/medium/dark · npc_hair_dark/brown · npc_hivis_yellow/orange
    npc_navy · npc_shoe                     (editor defaults; runtime profiles vary colour)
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
    airport_environment_demo.tscn    104 — static full assembly: context runway,
                                     apron + joints, taxiway link, all buildings,
                                     closed perimeter loop with south gate,
                                     landscaping, lights/props; own
                                     WorldEnvironment + Sun + Camera3D
    living_airport_demo.tscn         140 authored nodes — the static airport
                                     plus distant surroundings, 37-point NPC
                                     route graph, obstacles and a 36-person
                                     desktop / 18-person mobile population;
                                     filmic tonemap + mild colour adjustment,
                                     overview and terminal cameras
    props/
      light_pole.tscn (6)            floodlight_tower.tscn (12)
      runway_edge_light.tscn (3)     windsock.tscn (8)
      airfield_sign.tscn (8)         traffic_cones.tscn (15, 5 cones)
      bollards.tscn (15, 5 bollards) security_camera.tscn (5)
  world/                               reusable surroundings
    distant_hills_segment.tscn       7 — layered hill masses, scrub/rocks (MultiMesh)
    tree_belt_segment.tscn           5 — 58 m belt; MultiMesh trunks/canopies/shrubs
    background_buildings_cluster.tscn 54 — distant blocks, window bands, beacon/water tank
    perimeter_service_road.tscn      19 — 48 m service road, shoulders, drain, reflectors
    formal_garden.tscn               46 — lawn, paths, fountain, beds, hedges, benches, lights
    parking_canopy.tscn              26 — columns/roof, solar panels, EV posts, bike racks
    service_yard.tscn                27 — pad, crates, barrels, cable reel, cabinets, pallets
    distant_scenery.tscn             23 instances — hills/tree belts/background blocks,
                                     perimeter roads, gardens, canopies and service yard
  npcs/
    scenes/passenger.tscn            \
    scenes/visitor.tscn               | six articulated role variants (48 nodes,
    scenes/ground_crew.tscn           | 34 mesh instances each, ~1.9k unique-resource
    scenes/security_officer.tscn      | triangles): torso/head/hair/cap, pivot arms
    scenes/maintenance_worker.tscn    | with elbows, pivot legs with knees, shoes,
    scenes/cleaning_staff.tscn        / optional hi-vis/badge/backpack/rolling luggage
    scripts/npc_agent.gd             CharacterBody3D behaviour + procedural pivot animation
    scripts/npc_profile.gd           role/appearance/speed preset resource
    scripts/npc_route_point.gd       named waypoint marker (id, connections, wait, zone)
    scripts/npc_route_graph.gd       built graph + Dijkstra route planning
    scripts/npc_obstacle.gd          circular local-avoidance volume
    scripts/npc_population_manager.gd scalable spawner + camera-distance activity manager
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
- NPC humans face local **−Z** at yaw 0. Place a standalone agent's root at
  floor level (`y≈0.2` on the demo slabs); it flattens route targets to its
  own Y so it does not climb/fall between apron, paths and sidewalks.
  The living demo's 37 route points are on the terminal forecourt, apron,
  courtyard/gardens, parking/sidewalk/gate, tower/hangar/service routes and
  the inside perimeter service roads.

## Materials & licensing

- Every mesh is a built-in Godot primitive (`BoxMesh`, `CylinderMesh`,
  `SphereMesh`, `PlaneMesh`, `TorusMesh`) generated procedurally — **no
  downloaded, scanned or copyrighted assets; no attribution required**.
  Details are geometry (panels, mullions, ribs, stripes) rather than textures,
  which suits the Compatibility renderer and keeps memory tiny.
- All static scenes share `environment/materials/*.tres`; edit a `.tres`
  once and every asset updates. Palette: grey concrete/asphalt, natural
  greens, white/grey/blue architecture, safety yellow/orange accents.
  Materials use albedo + roughness (and metallic/emission where useful) for
  affordable PBR-style variation in the Compatibility renderer. No image
  textures or normal maps are used: on this mobile target, layered geometry,
  roughness/metallic separation, shadows and authored colour variation were
  preferred over large texture sets. NPC appearance is parameterised by
  `AirportNpcProfile`/agent exports; at runtime each person receives a few
  small unique StandardMaterial3D instances so skin, hair, clothing, hi-vis,
  caps and luggage can vary without extra meshes.

## Performance notes (mobile-conscious)

- Static assets are roughly 0.1–1.7k unique-resource triangles each
  (low-segment cylinders/spheres); each NPC variant is ~1.9k. Repeats use
  `MultiMesh` (fence posts, trees/canopies/shrubs, garden planting, rocks,
  reflector posts); mesh resources are deduped inside scenes and materials
  are shared via ext-resources. The living demo assembles the whole airport
  plus scenery at a modest triangle/node budget — measure on target hardware
  before adding vehicles or denser planting.
- NPC population is deliberately capped, not hundreds: the manager's AUTO
  mode uses **36 people on desktop and 18 on Android/iOS/mobile** (custom
  budget also available). Exact role allocation at 36 is passenger 16,
  visitor 6, ground crew 5, security 3, maintenance 3, cleaning 3; at 18 it
  is 6/3/3/2/2/2. Up to three passenger groups travel as leader + followers.
- Distance activity management runs only every 0.35 s against the camera:
  FULL = physics + animation every frame, REDUCED = behaviour/animation at
  one third rate, FROZEN = physics process disabled. Standalone agents can
  self-manage by camera distance; manager-spawned agents are controlled by
  the manager. There are no particles and no per-frame pathfinding:
  Dijkstra runs only when a journey is planned.
- Static props have no scripts, particles or extra lights. Transparency is
  limited to the fence pane (and the existing glass material definition);
  NPC clothing materials are opaque. Add collision/lights/camera control in
  the consuming scene where wanted — NPC bodies sit on layer 4 and mask
  layer 2, so future static environment colliders can be placed on layer 2
  without making people collide with each other.
- Suggested use: instance these scenes; for very large repeats consider
  merging static runs in the host scene (out of scope for this package).

## Living world & NPC system

### World surroundings (`environment/world/`)
Reusable modules compose the airport setting instead of one giant scene:
layered distant hills and rock/scrub, MultiMesh tree belts, a background
building cluster with window bands/beacon/water tank, 48 m perimeter service
roads with shoulders/drainage/reflectors, a formal garden (paths, fountain,
planted beds, hedges, benches, lights), a parking canopy with solar/EV/bike
details, and a service yard (crates, barrels, cable reel, cabinets, pallets).
`distant_scenery.tscn` instances them around the fenced airport so the
playable centre stays readable while the horizon has depth.

### NPC roles and appearance
Six lightweight articulated scenes share one rig structure with independent
defaults: **passenger** (rolling luggage/backpack options), **visitor**
(public/garden routes), **ground crew** (hi-vis + cap), **security**
(navy uniform + cap + badge), **maintenance** (hi-vis + cap) and **cleaning**
(teal uniform + cap). The population manager creates an
`AirportNpcProfile` per person, varying skin tone, hair style/colour,
shirt/pants/shoe colours, height (~0.93–1.05), luggage/backpack, caps,
hi-vis and badges — so groups do not look identical. Each rig has shoulder/
elbow and hip/knee pivots, a head pivot, shoes, optional cap, badge,
backpack and a rolling suitcase with handle/wheels.

### Behaviour (`npc_agent.gd`)
`AirportNpcAgent` (CharacterBody3D) is a small state machine:
**idle** (breathing/arm sway), **walking** (destination steering with
arrival slowing), **waiting** (point-specific dwell with role gestures:
security/passenger head scans, cleaning sweep bend, maintenance crouch,
ground-crew arm signal), **turning** (explicit turn-in-place for sharp
route corners) and **following** (group followers track a leader plus a
rotated slot offset and stop at follow distance). Movement combines route
waypoints, peer separation (configured radius/strength), optional circular
obstacle avoidance (`AirportNpcObstacle`) and smooth yaw facing. Signals:
`state_changed`, `destination_reached`. Host scenes can drive it directly
via `set_route_graph`, `set_destination_points`, `set_direct_destinations`,
`set_follow_target`, `set_peers` and `set_activity_mode`.

### Navigation (`npc_route_graph.gd` / `npc_route_point.gd`)
No NavigationServer/navmesh is required. Add `AirportNpcRouteGraph`, place
`AirportNpcRoutePoint` Marker3D children with a `point_id`, bidirectional
`connections`, `wait_seconds` and `zone`, then give agents a start point and
destination point IDs. The graph builds once and runs Dijkstra only when a
journey is planned. The living demo supplies 37 points and five obstacle
volumes around terminal/tower/hangar/service footprints; every point pair
is reachable in that graph (longest shortest route ≈286 m).

### Population manager (`npc_population_manager.gd`)
Instance `AirportNpcPopulationManager`, assign the six role scenes (or the
`role_scenes` array), route graph, camera and spawn container, then either
let it spawn on ready or call `spawn_population()`. It creates staff loops
(ground crew around tower/apron/hangar/service; security perimeter patrol;
maintenance service/hangar; cleaning terminal/service), visitor loops
(terminal/gardens/parking) and passengers (individuals plus leader/follower
groups), then passes the peer list to every agent for separation and manages
FULL/REDUCED/FROZEN activity by camera distance. Use `get_target_population`
and the desktop/mobile/custom exports to scale to device performance.

## Verification performed

- **Structural validation PASS** (scripted, all 32 scenes + 47 materials):
  `load_steps` accounting, unique sub-resource ids, every `ExtResource` /
  `SubResource` reference resolves, every ext-resource path exists inside
  the package, node tree paths/parents valid, `MultiMesh` buffers exactly
  `instance_count × 12` floats (Godot 4.8 `TRANSFORM_3D` format), NPC rig
  node paths present in all six role scenes, and script references limited
  to the six first-party files under `environment/npcs/scripts/`.
- **GDScript parse PASS**: all six NPC scripts parse with gdtoolkit
  (`gdparse` exit 0). This is syntax evidence only — not a substitute for
  running the scenes.
- **Route/population logic checks PASS** (Python mirror of the authored
  data): the living demo's 37-point graph is fully connected (666/666 point
  pairs reachable; longest shortest route ≈286 m), every point ID used by
  `npc_population_manager.gd` exists, and population allocation sums
  exactly to the configured 36 desktop / 18 mobile / 26 custom budgets.
- **Engine rendering: NOT TESTED in the authoring sandbox** — no Godot 4.8
  binary was downloadable there (egress/SSL failures on three attempts).
  Formats follow the 4.8-stable source tree. No screenshot or on-device
  frame-time claim is made until the scenes are run in Godot 4.8.

## Screenshot list (capture in Godot 4.8 before integration sign-off)

Open `environment/scenes/living_airport_demo.tscn` (and the static demo)
and capture:

1. `living_demo_overview.png` — main camera: whole landscaped airport,
   distant scenery, roads/parking and moving NPCs.
2. `living_terminal_npcs.png` — enable `TerminalCamera` as Current:
   passengers/groups at the canopy with luggage, staff movement.
3. `living_staff_roles.png` — close views of ground crew, security,
   maintenance and cleaning staff (hi-vis, badge, caps).
4. `living_garden_gate.png` — formal garden, parking canopies, gate queue.
5. `env_demo_overview.png` — static demo default camera (previous package).
6. `env_each_asset.png` — each `scenes/*.tscn`, `world/*.tscn` and
   `npcs/scenes/*.tscn` opened individually (front ¾ view).

## How to test / use

1. Open the project in Godot 4.8; open any `environment/**/*.tscn`
   individually — no import errors, no missing resources expected.
2. Run `environment/scenes/living_airport_demo.tscn` directly (F6) and
   observe walking/idle/waiting/turning/group-following NPCs, staff loops
   and passenger groups. For the close terminal view, select
   `TerminalCamera` in the editor and enable **Current** (or make it
   current from your test harness), then run again.
3. Instance assets into a level scene (drag from FileSystem); set Y-rotation
   per the orientation notes above. Do not instance the demos'
   ground/runway slabs into production without review — they are context
   for the demonstrations only.
4. For NPCs in your own scene: add `AirportNpcRouteGraph` + route points,
   then either instance a role scene and set `route_graph_path` /
   `destination_point_ids`, or add `AirportNpcPopulationManager` with the
   six role scenes assigned. Select a material in
   `environment/materials/` to restyle static assets; edit the Inspector
   exports on an NPC/profile to restyle people.

## Limitations / known notes

- Flat-shaded primitives with material-only detail (no textures, decals or
  normal maps); believable at gameplay distance, stylised up close by
  design. Chain-link is a translucent pane; replace with an
  alpha-scissored texture if the project later adds one.
- Humans are articulated primitive rigs animated procedurally in code
  (pivot walk/idle/wait poses), not skeletal meshes or AnimationPlayer
  clips. Poses are lightweight and state-driven, but hands do not grip
  suitcase handles exactly and there are no facial expressions.
- Navigation is an authored waypoint graph plus local separation/circle
  avoidance — not a dynamic NavigationServer navmesh. New obstacles or
  layout changes require moving/adding route points. Distant FROZEN agents
  resume in place when the camera returns; they are not simulated unseen.
- Doors/gate are closed/static and there are no moving vehicles; parked
  context only. Static buildings have no collision shapes (add
  StaticBody3D on layer 2 in the host scene where blocking is wanted;
  NPC bodies use layer 4/mask 2). Demo placement is illustrative;
  production layout integration is a separate task.

## Hero terminal section (new)

`environment/hero/scenes/hero_terminal_demo.tscn` is a self-contained
hero demo (curved-roof glass terminal, two occupied angled stands with
airliner + jet bridges, apron, landside roads/parking/sign/landscaping,
runway environment, three validated cameras) built from the modular
hero scenes in `environment/hero/scenes/`. Start with
`environment/hero/HERO_NOTES.md` for the asset inventory, placement
Y-offsets, verification evidence and limitations (engine run/screenshots
still pending — see `environment/repaired/AUDIT.md`, including the
isolated repairs of the five stray-line-defective original scenes and
the MultiMesh buffer-layout finding).
