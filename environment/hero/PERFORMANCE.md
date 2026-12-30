# Hero slice performance baseline (Task 1 record)

Date: overnight optimisation pass, against commit `bf68390`.
Method: static parse of the `.tscn` files (no engine run in this sandbox;
see "Verification" below). "Authored" counts node declarations in the
file itself. "Expanded" recursively expands every PackedScene instance
in `hero_terminal_demo.tscn` and counts every resulting
MeshInstance3D / MultiMeshInstance3D leaf — the closest static proxy to
the editor viewport node/draw-call load.

Owner-reported Godot 4.8 editor measurement for the hero demo default
camera (not re-measured here): **1,740 draw calls**, **~101,000
primitives**. Targets: <300 draw calls and <300,000 primitives in
engine; <120 authored Mesh+MultiMesh nodes across `hero/scenes/`.

## Before (commit `bf68390`)

Authored MeshInstance3D + MultiMeshInstance3D per hero scene:

| Scene | MeshInstance3D | MultiMeshInstance3D | Distinct (mesh,material) pairs |
| --- | --- | --- | --- |
| terminal_hero.tscn | 194 | 0 | 41 |
| hero_landside.tscn | 271 | 0 | 43 |
| airliner_hero.tscn | 67 | 2 | 36 |
| aircraft_stand_hero.tscn | 72 | 0 | 19 |
| hero_apron.tscn | 41 | 0 | 10 |
| jet_bridge_hero.tscn | 20 | 0 | 14 |
| road_car_blue_hero.tscn | 20 | 0 | 11 |
| road_car_white_hero.tscn | 20 | 0 | 11 |
| road_car_grey_hero.tscn | 20 | 0 | 11 |
| hero_terminal_demo.tscn | 24 | 0 | 6 |
| **Total authored** | **749** | **2** | **202** |

Expanded `hero_terminal_demo.tscn` (all instances resolved):
**1,548 MeshInstance3D + 40 MultiMeshInstance3D = 1,588 render nodes**
(1,689 nodes total). Largest contributors: Landside 301, Terminal 194,
Background clusters 54×4 = 216, stands 87×2 (cones instanced inside),
apron 95 (light poles/floodlights instanced inside), cars 20×8 = 160,
runway lights 3×20 = 60, parking canopies 26×2, landscaping 25×2.
Tree belts/hills are already MultiMesh-based (1 mesh + 4 MultiMesh
per belt) and are not hotspots.

Key finding: grouping identical (mesh,material) pairs into MultiMesh
floors at **202 authored nodes** — above the <120 aim. Reaching <120
requires true merge-by-material geometry (one static mesh per
material per scene). No materials in the package use image textures,
so merged geometry needs only positions + normals (+ zero UVs).

## Verification status

Counts above are static file parses (engine-independent). Draw-call
and primitive totals can only be confirmed inside Godot 4.8 by the
owner; this sandbox has no engine binary (see AUDIT.md). Everything
engine-related in this pass is therefore marked NOT VERIFIED.

## OPTIONAL follow-up (owner's editor, if desired)
1. Open `hero_terminal_demo.tscn` in Godot 4.8 and confirm merged ArrayMesh scenes load without errors (format 19, non-indexed — editor re-saves to native format on open if needed).
2. Re-measure draw calls / primitives in the editor profiler vs the 1,740 / ~101k baseline; expected large drop from node merging (static estimate: ~289 expanded render nodes, ~36k ArrayMesh triangles).
3. Check jet-bridge bellows-to-door gaps and aircraft accent visibility at HeroCamera; nudge demo instance transforms if needed (no layout change).
4. If the editor reports ArrayMesh surface errors, re-save each hero scene once in the editor (File > Save) to convert to native serialisation — geometry is preserved either way.

## Overnight results (Tasks 2-8; commits cfa8547..be84b32, branch arena/b443e0fb-airport-empire)
- Task 2 (cfa8547): hero scenes merged by material into ArrayMesh. Authored hero/scenes Mesh+MultiMesh: 751 -> 98. Expanded demo render nodes: 1,588 -> 273. Merged opt copies under environment/hero/opt/ (originals untouched).
- Task 3 (6f7b920): apron slab to new mid-grey hero_apron_concrete; roof white/white-metal/concrete-light darkened; filmic tonemap kept with exposure 0.88/white 0.95, neutral adjustments, ambient 0.42. One shadow Sun unchanged.
- Task 4 (be70d50): aircraft satin off-white, darker grey metal panels, new hero_livery_accent blue; accent geometry (fin band, tail-cap band, engine rings, proud cheatlines, gold wingtips).
- Task 5 (141a4bf): curved segmented roof geometry verified (crown-to-eave profile); facade mullions added (verticals every 3 m + transom rails, both facades); entrance canopy pre-existing. Jet bridges re-anchored at terminal rotunda sockets, yawed to front doors, telescope-scaled (west 1.05 / east 1.42) with bellows 0.35 m shy of door panels.
- Task 6 (74c8245): stand markings verified present (lead-in, stop bars, ticks, safety boundary, equipment box, chocks/cones/GPU/carts); added painted stand number + nose-gear stop box.
- Task 7 (be84b32): kerbs added (main road, drop-off, connectors); grass mowing stripes (light/dark) on two lawns; six trees in clear lawn gaps; two extra hedges.
- Task 8 (this note): authored hero/scenes total now 100 (98 + mullions/accents/landscaping meshes); expanded demo 289 render nodes; no camera or world-layout changes (verified: all instance origins unchanged except the two jet bridges, which stay within their original stand areas). Engine load/visuals/draw calls: NOT VERIFIED in sandbox — owner verification per checklist below.

## CORRECTION (post-63714fc crash) — supersedes Task 2/8 merged-scene numbers above
Owner report: commit 63714fc crashes Godot 4.8 on load (`malloc: invalid size`). Causes found:
1. Hand-written ArrayMesh `_surfaces` declared format 19 (vertex+normal+UV) but stored only
   positions (12 bytes/vertex) in `vertex_data` with normals/UVs as floats in `attribute_data`.
   That is not Godot 4's layout. **Lesson: never hand-write mesh bytes.**
2. Several added `_surfaces` blocks (terminal, landside, airliner, stand) contained literal
   `\"` instead of `"`.

Fix (commit 1b2a382): all hand-written ArrayMesh data removed from the hero scenes. Scenes are
restored to ordinary MeshInstance3D primitive nodes — the format the originals loaded with —
with identical (mesh, material) repeats grouped into MultiMeshInstance3D (PackedFloat32Array
buffers, same encoding as the original package scenes; no _surfaces bytes anywhere).
All Task 3-7 improvements kept as plain nodes/material edits (lighting values, livery accents,
mullions, jet-bridge anchoring, stand paint, kerbs/stripes/trees/hedges).

Counts after fix (static parse): authored hero/scenes render nodes = 258 (90 Mesh + 168
MultiMesh; pre-merge baseline 751 — the crashed version's "100" was unloadable and is void).
Expanded demo = 670 render nodes (baseline 1,588). Static validation PASS (21 scenes).

Item 3 done in same commit: apron lightened to mid grey `hero_apron_concrete`
(0.50, 0.51, 0.53); runway slab now uses new `hero_runway_asphalt` (0.34, 0.35, 0.37)
instead of near-black `asphalt` (0.16) — that slab only.

Draw calls: owner measured 412 on a repaired copy of the crashed merged version; target <300.
The restored MultiMesh scenes have NOT been measured in-engine. To reach <300 legitimately,
run `environment/hero/tools/merge_hero_and_save.gd` in the Godot 4.8 editor (SurfaceTool +
ResourceSaver; instructions in the script header). It writes a flattened, engine-encoded
`hero_terminal_demo_merged.tscn`. NOT VERIFIED until run in Godot 4.8 (sandbox has no engine;
the script only passed a GDScript syntax parse via gdtoolkit).

## CORRECTION 2 (rendering bugs at d5b844b) — fix in this commit
Owner report: d5b844b loads but renders wrong in Godot 4.8.
1. Duplicate sibling node names (e.g. several `MM_hero_aircraft_white_BoxMesh_2`) caused lost
   wings/roof segments. Fixed: every node in every hero/opt scene now has a unique name
   (grouper enforces a per-scene unique-name pass; expanded-instance collisions included).
2. MultiMesh buffer basis was transposed. Fixed to row layout
   (xx,xy,xz,ox, yx,yy,yz,oy, zx,zy,zz,oz in tscn text naming) — off-diagonals swapped.
3. Static check added and committed: `environment/hero/tools/validate_hero_scenes.py`
   (fails on duplicate sibling names, buffer-length mismatches, unresolved refs,
   load_steps errors, ArrayMesh/literal-quote/bare-line defects). PASS (21 scenes).
4. Draw calls: owner measured 775 with 1+2 fixed on their copy; target <300. This commit
   groups repeats harder — unit Box/Cylinder/Sphere primitives per (material, class) with
   instance-scale baked into MultiMesh transforms (engine primitives only, no mesh bytes
   hand-written; segment counts/tapers preserved) — and sets cast_shadow=0 on small-detail
   materials (markings, glass, lamps, cones, grass stripes, gravel, hedges).
   Static counts: authored hero/scenes 258 -> 138 render nodes; expanded demo 670 -> 374
   (289 still shadow-casting). Actual draw calls: NOT VERIFIED here (no engine in sandbox);
   owner re-measure required. If still >300, run tools/merge_hero_and_save.gd for the
   flattened demo (expected ~40 nodes).

## Round 2 (Tasks 1-6 after dbe86ac; commits 615b910..30bed1e + this note)
1. Terminal depth (615b910): facade glass recessed 0.8 m behind proud columns, recessed
   end glass and entrance doors, roof overhang strips with edge lips, landside portico.
2. Aircraft (86435ad): nose/tail segment counts raised; cumulative wing sweep strengthened
   on outer segments with winglets repositioned; engines/intakes/pylons moved forward under
   the leading edges; single airliner scene for both stands (consistent livery).
3. Apron life (ed4fb1f): fuel truck, pushback tug, third baggage cart, six extra cones in
   the stand scene (shared MultiMesh groups for wheels/parts). Existing GPU/carts/markings kept.
4. Landscaping (eb9f4b7): paths, 12 shrubs, pine / flat-top / multi-stem tree shapes.
5. Cameras (30bed1e): OverviewCamera (current), StandCloseupCamera, LandsideCamera presets.
6. Budgets (static parse, NOT VERIFIED in engine): authored hero/scenes = 153 render nodes
   (27 Mesh + 126 MultiMesh); expanded demo = 394 render nodes (124 Mesh + 270 MultiMesh,
   303 shadow-casting); estimated primitives ~87,900 (< 300,000 target by static estimate).
   Draw calls: NOT VERIFIED (no Godot in sandbox; owner measured 775 pre-fix at 670 nodes).
   394 expanded nodes means <300 draws is NOT assured by culling alone; run
   tools/merge_hero_and_save.gd for the flattened demo if a hard <300 is required.
Validator: PASS (21 scenes) at every task commit. No NPCs, no new areas, no hand-written
mesh data; all node names unique per scene.

## Round 3 cleanup (commits d1bc56f..7ca1c5b + this note) — owner baseline at 57c0e34: 397 draws / 128,720 primitives (measured in Godot 4.8)
Owner-rendered baseline for this round: 397 draw calls, 128,720 primitives at 1280x720 Compatibility.
1. Washout (d1bc56f): sun 0.78, ambient 0.30, exposure 0.82; hero-local materials in
   environment/hero/materials/ separate apron (0.40) / road (0.23) / pavement (0.55) / terminal wall / roof white.
2. Stray lines (7d1ff91): removed 81 m overhang lips; roof seams 80.2->79.6 m; mullions reseated
   from floating |z|=9.80 to the recessed glass |z|=9.06; skylights matched to roof slope and sunk;
   apron slab extended to meet the taxiway so link lines stay on pavement.
3. Markings (bb203c8): 59 nodes removed per stand; one lead-in (38 m), one stop bar, one safety box.
4. Aircraft (53937a6): full connectivity audit passed except accent wingtip panels floating 0.59 m
   off WingL3/R3 — reseated; accent cheatlines sunk into contact.
5. Draws (7ca1c5b): shadow casters cut (foliage/tyres/flat grounds off); demo baked into
   107 MultiMesh groups + 20 singles = 127 render nodes, 63 shadow-casting (was 392/303).
   Draw calls NOT VERIFIED in sandbox; static headroom should land <300.
6. Own-engine verification: FAILED PLAINLY. Godot 4.8-stable linux x86_64 asset exists on the
   official GitHub release (63 MB), but this sandbox cannot fetch it: the redirect targets
   objects.githubusercontent.com and both curl (exit 35, SSL connect error) and Python urllib
   (TLS connection closed EOF) fail; no godot binary, Xvfb or GL libs exist locally either.
   No screenshots were rendered by the agent this round.
Static primitives estimate now: ~86,500 (owner's engine count basis was 128,720 pre-cleanup;
both < 300,000). Validator PASS (21 scenes) at every round-3 commit.
NOTE: hero_terminal_demo.tscn is now a baked scene (no module instances). Module scenes remain
as sources; to propagate module edits into the demo, rerun the grouping pipeline.

## Round 4 (Tasks 8-12; commits 958bfc7..c0f3157 + this commit)
8. Terminal pieces (958bfc7): wall/glass/roof/entrance/gate scenes in environment/hero/pieces/.
9. Airfield pieces (e09fedb): runway_segment, taxiway_segment, taxiway_link, service_road.
10. Vehicle/prop pieces (b6af318): fuel_truck, pushback_tug, baggage_cart, traffic_cone,
    wheel_chocks, ground_power_unit, towbar; stand scene instances the vehicle pieces.
11. Lighting presets (c0f3157): lighting/day_environment.tres, evening_environment.tres,
    lighting_presets.gd (apply_day/apply_evening). GDScript parse-checked only.
12. Visibility ranges (this commit): module scenes get per-class visibility_range_end
    (paint 140 m, cones 120 m, lamps 160 m, grass stripes 180 m, glass 220 m); the baked
    demo gets 320 m on paint/cone/lamp groups (beyond the farthest preset-camera distance
    ~290 m, so nothing pops in Overview; far-side detail culls in close-up/landside views).
Recount after Task 12 (static): baked demo = 127 render nodes (107 MultiMesh + 20 Mesh),
63 shadow-casting, 17 nodes carry visibility ranges. Pieces are NOT instanced in the demo
(budget discipline); demo draw calls NOT VERIFIED in sandbox (owner baseline 397 at 392 nodes).
Only environment/hero/ edited this round; validator PASS (37 scenes incl. pieces).
