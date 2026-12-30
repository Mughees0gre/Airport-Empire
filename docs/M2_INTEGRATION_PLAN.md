# M2 Integration Plan

Status: plan only. No integration started. No code from other branches is in the world yet.
Branch: `m2-gates`. Base at time of writing: `5656e5a` (merged into `main`).

## 1. Goal

One M2 world scene with:

- One shared runway, two stands at `(18, 0.7, 12)` and `(-18, 0.7, 12)`.
- Stands and taxi path points as `Marker3D` nodes that the flight manager reads.
- The flight rules and tests from `m2-gates` unchanged.
- M1 (`scenes/Airport.tscn`) untouched.

Current facts on `m2-gates`:

- `scenes/AirportM2.tscn` is one flat test scene. It holds the meshes, `Stand1`,
  `Stand2`, `Paths`, `Flights`, and `FlightManager`.
- `scripts/m2/flight_manager.gd` reads path nodes by name from `Paths` and stand
  positions from `GATE_POSITIONS` constants.
- Branch `world-foundation` splits the scene into modules (`World.tscn` with
  `Terrain`, `Airfield`, `Terminal`, `Landside`, `LandParcels`, `Traffic`, `Simulation`,
  `CameraRig`, `UI`). It is pushed to `origin/world-foundation` but not merged.
- Arena branches exist on `origin`. Their files are not merged here.

## 2. Scale and layout rules

These rules hold for the whole world:

- 1 unit = 1 metre. Distance is metres, speed is metres per second (m/s).
- A plane is about 35 m long (about 35 units). Use the real model size for the
  wingspan.
- The terminal is near the origin. Airside is +Z. Landside is -Z.
- The runway runs along X. Its long axis is the X axis.
- Both stands are on the terminal side (the +Z side of the runway):
  `Stand1` at `(18, 0.7, 12)` and `Stand2` at `(-18, 0.7, 12)`.

Size check for a 35 m plane:

- Between `Stand1` and `Stand2` there is 36 m centre to centre. Check the
  clearance between two parked planes.
- Check the clearance from a parked plane to the terminal and to the runway strip.
- A 35 m plane cannot turn as tight as a 5 m test plane. Check every path curve
  (`Landing`, `RunwayExit1/2`, `TaxiIn1/2`, `TaxiOut1/2`, `Takeoff`).

Current test scene does not meet all of these rules yet:

- The test plane in `scenes/AircraftM2.tscn` is about 5 m long.
- The runway mesh in `scenes/AirportM2.tscn` is 12 m wide and 70 m long, and its
  long axis runs along Z, not X.
- The runway strip and the runway edges must fit a 35 m plane.

Fix these in the `Airfield` and model work (section 6, step 3), before
`flight_manager.gd` switches to markers. Keep the rules above; do not change the
units.

## 3. Target world scene tree

```text
World (scenes/world/World.tscn)
- Terrain        ground, sun, sky/environment, ground detail
- Airfield       runway, taxiways, aprons, decals, Stands, Paths
  - Stands
    - Stand1 (Marker3D) at (18, 0.7, 12)
    - Stand2 (Marker3D) at (-18, 0.7, 12)
  - Paths
    - Landing (Path3D) with child Marker3D LandingStart at (0, 8, -45)
    - RunwayExit1 (Path3D) with child Marker3D RunwayClear1 at (8, 0.7, 12)
    - RunwayExit2 (Path3D) with child Marker3D RunwayClear2 at (-8, 0.7, 12)
    - TaxiIn1, TaxiIn2 (Path3D)
    - TaxiOut1, TaxiOut2 (Path3D)
    - Takeoff (Path3D) with child Marker3D TakeoffEnd at (0, 10, 50)
- Terminal       terminal blocks, glass, gate signs, tower
- Landside       landside buildings and road (Arena 2)
- LandParcels    land plots (Arena 2 / Arena 3)
- Traffic        road and apron vehicles (Arena 2)
- Simulation     Flights, FlightManager (scenes/simulation/Simulation.tscn)
- CameraRig      ManagementCamera and Camera3D
- UI             CanvasLayer (Arena 1)
```

`scenes/AirportM2.tscn` becomes a thin wrapper that instances `World.tscn`, so the
existing test path and scene path stay the same.

## 4. Marker3D names and the flight manager contract

The flight manager must read positions from `Marker3D` nodes, not from constants.
The constants stay in `flight_manager.gd` as fallback defaults until the markers pass
their tests.

| Marker3D path (from World) | Purpose | Coordinate |
|---|---|---|
| `Airfield/Stands/Stand1` | Gate 0 stand | `(18, 0.7, 12)` |
| `Airfield/Stands/Stand2` | Gate 1 stand | `(-18, 0.7, 12)` |
| `Airfield/Paths/Landing/LandingStart` | Hidden spawn point and start of landing | `(0, 8, -45)` |
| `Airfield/Paths/RunwayExit1/RunwayClear1` | Runway release point for gate 0 | `(8, 0.7, 12)` |
| `Airfield/Paths/RunwayExit2/RunwayClear2` | Runway release point for gate 1 | `(-8, 0.7, 12)` |
| `Airfield/Paths/Takeoff/TakeoffEnd` | End of takeoff, aircraft hides here | `(0, 10, 50)` |

Path node names are unchanged: `Landing`, `RunwayExit1`, `RunwayExit2`, `TaxiIn1`,
`TaxiIn2`, `TaxiOut1`, `TaxiOut2`, `Takeoff`.

Flight manager read order in `_load_paths()`:

1. Find `Airfield/Stands`, and read `Stand1` and `Stand2` as `Marker3D`. Store
   `global_position` for each gate index.
2. Find `Airfield/Paths`, and read the 8 `Path3D` nodes by name as today.
3. Read `LandingStart`, `RunwayClear1`, `RunwayClear2`, and `TakeoffEnd` markers.
4. Spawn position = `LandingStart.global_position`.
5. Runway release test = aircraft is past the `RunwayClear` marker (used to keep the
   runway clean of visible aircraft).
6. If a marker is missing, fall back to the current constant and report one warning.

Tests to add before the flight manager reads markers:

- Each marker exists and is a `Marker3D`.
- Marker `global_position` equals the contract coordinate within 0.01 m.
- A 4-flight flow test passes after the flight manager switches to markers.
- A moved marker changes behaviour: move `Stand1` by 1 m, confirm gate 0 stand
  check fails, then restore.

Do not rename existing `Paths/*` nodes. Pad parents only (`Stands`).

## 5. Speed at 1 unit = 1 metre

Rules:

- Distance is metres. `Curve3D` baked length is in metres.
- Speed is metres per second (m/s). Time is seconds.
- Step time = path baked length / speed.
- Distance moved per fixed 60 fps frame = speed / 60.

Current `flight_manager.gd`:

- `SPEED = 10.0` means 10 m/s = 36 km/h for every step.
- The test path lengths match the small test plane. Example: `Landing` is about
  55 m, so it takes about 5.5 s. `TaxiIn1` is 10 m, about 1.0 s.
- Turnaround is `DEFAULT_TURNAROUND_SECONDS = 5.0`.

The unit is already the metre in M1 and M2. The problem is the sizes: the test
plane is about 5 m long, not 35 m. When the `Airfield` is rebuilt for a 35 m plane,
the runway length, the taxiway lengths, and the path curves grow. Recheck every
step time and every speed value after that rebuild.

When real aircraft speeds are added (Arena 3 data, M4), use one speed per step, not one
global value:

| Step | Suggested value | Note |
|---|---|---|
| `LANDING` | 60 m/s (216 km/h) | approach and touchdown |
| `RUNWAY_EXIT` | 15 m/s | slow down on the runway exit |
| `TAXI_IN` | 10 m/s | safe on the apron |
| `TAXI_OUT` | 10 m/s | safe on the apron |
| `TAKEOFF` | 55 m/s | accelerate and lift off |

Conversion rule: if data stores km/h, m/s = km/h / 3.6.

Effects to check when speed changes:

- Order of runway use must stay first-come (FIFO). The tests already check this.
- Wait times: faster landing and takeoff shorten the runway hold, so more flights
  move in the same time.
- `RunwayClear` marker must still sit outside the runway strip (`abs(x) > 8`) so a
  new plane is never granted the runway while another visible plane is on the strip.
- With a 35 m plane, check that the `RunwayClear` point also clears the wings and
  the tail of the leaving plane.
- Camera framing and path curves must still look correct at the new speed.
- Tests use fixed values (`SPEED = 10.0`) unless a test sets a speed on purpose.

## 6. Integration order

Do one step at a time. Run the tests after each step.

1. **Core M2 (`m2-gates`, now on `main`).** Keep the hidden-until-runway rule, the
   overlap test, the 4-flight and 8-flight tests, and the screenshots. Freeze them
   as the baseline.
2. **Arena 3: world data and reservation manager.** Review `ReservationManager`
   (`origin/arena/e6694a68-airport-empire`) and the world data API
   (`docs/WORLD_DATA_API.md`). Run `tests/test_reservation_manager.gd` and
   `tests/test_world_data.gd` on a review branch. Merge only after they pass and the
   API matches this plan. Do not edit Arena 3 files.
3. **World split and scale (`world-foundation`).** Bring in `scenes/world/*`,
   `CameraRig`, and `scenes/simulation/Simulation.tscn`. Rebuild the `Airfield` to
   the rules in section 2: runway along X, both stands on the terminal side at
   +Z, and a 35 m airliner. Run `tests/test_world_structure.gd`,
   `tests/test_camera_rig.gd`, and the full M2 flight tests. Then add the
   `Marker3D` nodes and change `flight_manager.gd` to read them (section 4).
4. **Environment visuals (Arena 2).** Bring approved assets into the matching
   module only: `Terminal`, `Airfield`, `Landside`, `LandParcels`, `Traffic`,
   vegetation. Check draw calls (under 300), visible triangles (under 300,000),
   and frame rate on the named phone (30 FPS target) after each asset group. Do
   not edit another agent's asset files to make them fit.
5. **Arena 1 UI.** Put approved UI scenes under `World/UI`. Keep the flight rules in
   the flight manager; the UI only calls it and shows state.
6. **Final QA.** Run all tests at `--fixed-fps 60`, confirm M1 prints `M1 complete`,
   capture screenshots, test on Android, then ask the owner before any merge to `main`.

## 7. Risks and open items

- `world-foundation` moved `FlightManager` into `Simulation.tscn`, so tests must find
  it with `find_child("FlightManager", true, false)`.
- The flat M2 test scene is not at the 35 m plane scale yet: the test plane is about
  5 m long, and the runway is 12 m wide, 70 m long, and runs along Z (section 2).
- Marker coordinates and path coordinates must stay in one place. If a designer moves
  a stand mesh, the marker must move with it.
- The Android export and frame-rate target are not verified yet.
- Arena 1, 2, and 3 deliverables are not approved for merge yet.
