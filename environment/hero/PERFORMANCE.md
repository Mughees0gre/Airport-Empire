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
