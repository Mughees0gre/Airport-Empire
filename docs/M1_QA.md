# M1 QA — `m1-movement` @ `c53a6e4`

Independent QA review of Airport Empire milestone M1 (aircraft movement cycle),
Godot 4.8. **No production code was changed for this report.**

| Field | Value |
|---|---|
| Target | `m1-movement` branch, commit `c53a6e4b1449a276df67a07d755fe96e41a80801` ("Add M1 aircraft movement cycle") |
| Base for comparison | `main` @ `7c08811e14216bd896cfb292aef3feaeb3bdb671` ("Configure environment") |
| Engine claimed by project | Godot 4.8 (`project.godot`: `config/features=PackedStringArray("4.8", "GL Compatibility")`) |
| Files reviewed | `scripts/aircraft.gd` (59 lines), `scripts/flight_controller.gd` (87 lines), `scenes/Aircraft.tscn`, `scenes/Airport.tscn`, plus `git diff 7c08811 c53a6e4` (6 files: the 2 scripts, 2 scenes, 2 `.uid` files) |
| QA date | 2026-12-28 |
| QA methods | Static read + `gdparse` (gdtoolkit 4.8.0) + a Python re-implementation of both scripts against Godot 4.8's own `Curve3D` baking/`sample_baked`/`Basis.looking_at` semantics + programmatic scene/diff parsing. **The Godot engine itself was NOT run** — see §4. |
| Overall verdict | **CONDITIONAL PASS** — every required behaviour passes on static + simulated evidence, and no defect that breaks the required sequence was found in the shipped scenes. The condition: one smoke run in the real Godot 4.8 editor/engine is still required before merge sign-off, because this sandbox could not run the engine (see §4) and `ARCHITECTURE.md` §11.7/§12 forbids claiming a run that did not happen. |

> Provenance note: the requested push target was `arena2/m1-qa`. This QA
> session is pinned by the workspace to branch
> `arena/b443e0fb-airport-empire`, so this report is committed/pushed there
> instead (never `main`). The content under review is unchanged either way.

---

## 1. Required-behaviour results

Evidence key: **SIM** = verified in the Python logic simulation (§4);
**READ** = verified by reading code/scene data and Godot 4.8 engine source;
**DIFF** = verified programmatically with `git diff`/scene-block comparison.

| # | Requirement | Verdict | Evidence |
|---|---|---|---|
| R1 | Aircraft lands | **PASS** | READ+SIM. `Landing` path (`Airport.tscn:160-161`, curve :21-26): `(0,8,-45) → (0,0.7,-30) → (0,0.7,12)`. It descends to runway height `y=0.7` at `z=-30` (runway spans `z=-35..35`), then rolls out on the runway to `z=12`. Baked length 58.682 m. SIM (60 fps): `path_finished` in `LANDING` at `(0,0.7,12)`, t≈5.87 s, in all 5 cycles. |
| R2 | Taxis to stand `(18, 0.7, 12)` | **PASS** | READ+SIM. `TaxiIn` path (curve :28-33): `(0,0.7,12) → (18,0.7,12)`, length 18.0 m. `Stand` node is at exactly `(18,0.7,12)` (:150-151). SIM: `TAXI_IN` finishes at `(18, 0.7, 12.0)` in all 5 cycles. |
| R3 | Waits 5 s at the stand | **PASS\*** | READ+SIM (\*not timed in-engine). `flight_controller.gd:18` `PARKING_SECONDS = 5.0`; timer created one-shot with that wait (:44-48), started on taxi-in finish (:66-68), guarded by state check on timeout (:75-78). Aircraft cannot move while parked: `_finish()` clears `_is_moving` before emitting (:43-45 of `aircraft.gd`), so `_process` early-returns. SIM: dwell at `(18,0.7,12)` measured **5.000 s in every cycle at both 60 fps and 30 fps**, position bit-identical throughout. |
| R4 | Returns to `Z=-30` | **PASS** | READ+SIM. `TaxiOut` path (curve :35-40): `(18,0.7,12) → (0,0.7,12) → (0,0.7,-30)`, length 60.0 m. SIM: `TAXI_OUT` finishes at `(0,0.7,-30)` in all 5 cycles. |
| R5 | Takes off toward +Z | **PASS** | READ+SIM. `Takeoff` path (curve :42-47): `(0,0.7,-30) → (0,0.7,20) → (0,10,50)`, length 81.408 m. Baked-point scan: `z` is monotonically non-decreasing (−30 → 50), `y` flat then climbing to 10. SIM: `TAKEOFF` finishes at `(0,10,50)` in all 5 cycles; nose dot-travel ≥ 0.995 (see R7). |
| R6 | Exactly 5 cycles, then prints `M1 complete` and stops | **PASS\*** | READ+SIM (\*print/stop not observed in-engine). `CYCLES_TO_RUN = 5` (`flight_controller.gd:17`); `_complete_cycle()` (:81-87) increments only on takeoff finish, prints exactly `print("M1 complete")` and sets `COMPLETE` at ≥5, otherwise restarts at `LANDING`. SIM at 60 fps: 5 finishes of **each** stage, 1 print at t≈134.3 s (ideal 134.05 s), final state `COMPLETE`, aircraft frozen at `(0,10,50)` with no further movement over 10 extra simulated seconds. At 30 fps and at dt=0.5 s stress: still exactly 5 cycles / 1 completion. |
| R7 | Red nose faces direction of travel | **PASS** | READ+SIM. `Aircraft.tscn`: nose mesh is red (`albedo_color=(0.85,0.1,0.1,1)`, :12-13), sized `(1.2,0.5,0.8)`, offset to local `(0,0,-2.2)` (:26) — i.e. at the **−Z** end, protruding 0.6 m past the body end. `aircraft.gd:57-59` `look_at(global_position + forward, UP)`; Godot 4.8 `Node3D.look_at`/`Basis.looking_at` (use_model_front=false) points local **−Z** at the target, so the nose leads. SIM nose-vs-travel dot products (60 fps): LANDING min 0.988, TAXI_IN 1.000, TAXI_OUT min 0.894 (only while bisecting the 90° corner, see N2), TAKEOFF min 0.995; means ≥ 0.999. |
| R8 | Existing camera unchanged | **PASS** | DIFF. Programmatic block comparison base vs `c53a6e4`: `Camera3D` node block byte-identical. The only deleted line in all of `Airport.tscn` is the old `[gd_scene …]` header (replaced to add `load_steps=23`); everything else is additions. |
| R9 | Existing runway, markings, environment unchanged | **PASS** | DIFF. `Runway`, `WorldEnvironment`/`Environment`, `Ground`, `DirectionalLight3D`, `Markings` blocks byte-identical; all 7 `RunwayMarkings*` transforms identical; `project.godot` diff is empty. New additions only: `Taxiway`, `Stand`/`StandMarker`, `Paths/*`, `Aircraft` instance, `FlightController` node. |
| R10 | No errors | **CONDITIONAL PASS — NOT RUN in engine** | `gdparse` (gdtoolkit 4.8.0) parses both scripts with exit 0. No null/out-of-range/colinear-`look_at` paths are reachable with the shipped scenes (see §3 checks), and the simulation produced no error conditions. **But Godot itself was not executed in this sandbox** (§4), so editor/runtime console errors are unverified. `gdlint` reports only 2 style findings (see §5, F3). |

### Supporting static checks behind R1–R10

- **Stage chaining is position-continuous within a cycle.** Landing end =
  TaxiIn start `(0,0.7,12)`; parking position = TaxiOut start `(18,0.7,12)`;
  TaxiOut end = Takeoff start `(0,0.7,-30)`. SIM found **zero** frame-to-frame
  position jumps > 1 m inside a cycle at 60/30 fps.
- **Signal re-entrancy is safe.** `_finish()` sets `_is_moving=false`
  *before* emitting `path_finished` (`aircraft.gd:43-45`), so the
  controller's synchronous `follow_path()` for the next stage (which sets
  `_is_moving=true`) is not clobbered when `_process` resumes. A stage can
  therefore finish exactly once — the property R6 depends on.
- **Overshoot-proof.** `_distance = minf(_distance + speed*delta, _length)`
  (`aircraft.gd:37`) plus clamped `sample_baked` offsets (:53-54) mean even
  dt=0.5 s frames land exactly on endpoints (verified in SIM).
- **Offsets are clamped** to `[0, length]`, so no "Offset out of range"
  engine errors from `sample_baked`. Shortest baked interval in shipped
  curves is 0.052 m — far above the FLT_EPSILON zero-interval error path in
  Godot's `_find_interval`.
- **No colinear `look_at`.** Largest |forward·UP| over all shipped paths is
  0.438 (landing descent); Godot only warns when forward ∥ UP. SIM recorded
  0 such warnings.
- **Exported paths resolve.** `FlightController` `NodePath`s
  (`Airport.tscn:177-181`) point at existing nodes (`../Aircraft`,
  `../Paths/Landing|TaxiIn|TaxiOut|Takeoff`); `_paths` dictionary keys match
  the four stages `_begin_stage` is ever called with (`LANDING`, `TAXI_IN`,
  `TAXI_OUT`, `TAKEOFF`); `PARKING` timeout and completion guards are correct
  (`flight_controller.gd:75-78, 81-87`).
- **Scene resource mechanics.** `Aircraft.tscn`: `load_steps=6` = 1 ext + 4 sub
  + scene. `Airport.tscn` main-scene UID `uid://dutyosumpaj6u` preserved
  (matches `project.godot` `run/main_scene`). References are by `path=`, so
  the missing `uid=` attributes in ext_resources resolve by path (see N4).
- **Aircraft initial placement** in `Airport.tscn:172-173` `(0,8,-45)` equals
  the landing-path start; `FlightController._ready` → `_start_cycle()` →
  `follow_path` re-places it there and aims the nose before the first drawn
  frame, so no wrong-facing first frame is expected (READ).

---

## 2. Script / scene review notes

### `scripts/aircraft.gd` (READ + SIM + gdparse)

Clean single-purpose mover: owns no sequencing, reports `path_finished`.
Typed, clamped, guarded `look_at` (`length_squared() > 0.0001`, :58). Two
latent robustness gaps (E1/E2 in §3) apply only to inputs the shipped scene
never supplies.

### `scripts/flight_controller.gd` (READ + SIM + gdparse)

State machine is exhaustive for the required sequence
LANDING → TAXI_IN → PARKING(5 s) → TAXI_OUT → TAKEOFF → (×5) → COMPLETE.
Cycle counting happens in exactly one place (takeoff finish), which is what
makes "exactly 5" hold. Speed is a single 10 m/s constant for every stage
(:19) — the requirements do not forbid this. Parking timer is created in
code (`_ready`, :44-49) rather than in the scene; it is one-shot and the
timeout handler re-checks `state == PARKING`.

### `scenes/Aircraft.tscn` (READ)

Body `(3,1,4)` light-grey box centred at origin; red nose box at −Z end
(above). At stand/runway height `y=0.7` the body bottom sits at `y=0.2`,
exactly flush with runway top (0.2), taxiway top (0.2) and stand-marker top
(0.20) — no floating or sinking on those surfaces (arithmetic from scene
transforms, READ). Script `.uid` files exist for both scripts.

### `scenes/Airport.tscn` (READ + DIFF + parsed values)

All four curves use zero in/out handles, so each segment is a straight line
between control points (Bézier with coincident control points) — verified
against Godot 4.8 `Curve3D::sample`. Baked lengths: Landing 58.682 m /
431 pts, TaxiIn 18.000 / 137, TaxiOut 60.000 / 465, Takeoff 81.408 / 571
(0.2 m bake interval, the 4.8 default). Stand node at `(18,0.7,12)` with
yellow marker; taxiway mesh spans `x=6..21, z=10..14` at `z=12`.

---

## 3. Edge cases

"Triggered by shipped scenes?" refers to the scenes exactly as committed at
`c53a6e4`.

| # | Edge case | Verdict | Detail |
|---|---|---|---|
| E1 | Zero-length path (all control points coincident) | **FAIL (latent)** — not triggered by shipped scenes | Script logic handles `_length <= 0` by finishing immediately (`aircraft.gd:26-27`), and the SIM replica advances cleanly. **But** in real Godot 4.8, `sample_baked` on a multi-point coincident curve hits `_find_interval`'s FLT_EPSILON branch and prints the engine error *"Zero length interval."* (verified in 4.8 `scene/resources/curve.cpp`). A single-point curve is safe (`sample_baked` early-returns). Shipped paths are all ≥ 18 m with distinct points, so unreachable today. |
| E2 | Null/missing inputs (null `Path3D`, null `curve`, unset exported `NodePath`) | **FAIL (latent)** — not triggered | `follow_path` dereferences `path.curve` unchecked (`aircraft.gd:21,51`); `_ready` unchecked-casts `get_node(...)` results and connects on them (`flight_controller.gd:36-43`). Any such misconfiguration errors at startup. In the shipped scene every export resolves (checked), so no error is expected — but there is no defensive handling. |
| E3 | Empty curve (0 points) | **FAIL (latent)** — not triggered | Godot `sample_baked` errors *"No points in Curve3D."* and returns `(0,0,0)`; the script would then place the aircraft at the path origin and immediately finish (length 0). Not reachable in shipped scenes. |
| E4 | Vertical travel direction (forward ∥ UP) | **PASS for shipped paths** | Would trigger Godot's colinear warning + arbitrary-perpendicular fallback. Max \|forward·UP\| on shipped paths = 0.438, so unreachable. Noted for future path authors. |
| E5 | Huge/zero delta, low FPS | **PASS** | dt=0.5 s SIM stress: endpoints still exact (clamp), still exactly 5 cycles / 1 completion; parking dwell quantises within one frame (≈4.5–5.5 s at 2 fps — expected frame quantization, exact 5.000 s at 30/60 fps). delta=0 simply makes no progress. |
| E6 | Speed ≤ 0 or < ~0.01 m path | **PASS (unreachable)** | Speed 0/negative would never finish; a <0.01 m path would skip `look_at` via the guard. Controller hard-codes 10 m/s and shipped paths are ≥ 18 m. API-misuse only. |
| E7 | Spurious `path_finished` outside a moving stage | **PASS** | `_is_moving` gate prevents re-emission; controller's `match` ignores finishes in `PARKING`/`COMPLETE`/`IDLE`; parking-timeout re-checks state. Exactly-once completion is structurally sound. |
| E8 | Re-entering the tree / `_ready` twice | **NOTE (low)** | Re-adding `FlightController` would re-run `_ready`: duplicate signal connect would error, a second timer would be created, and `cycle_count` is not reset. Normal scene reload creates fresh instances, so this needs deliberate node recycling to trigger. |
| E9 | Cycle-boundary reset | **NOTE (low, visual)** | Between cycles the aircraft teleports `(0,10,50) → (0,8,-45)` (≈95 m, one frame, 4 times in SIM) because the next `LANDING` stage's `follow_path` snaps to its start. The requirements don't forbid a reset and a single-aircraft loop needs one, but on screen it will read as a pop. Final position after cycle 5 is frozen mid-air at `(0,10,50)`, as "stops" implies. |
| E10 | Instant yaw at Landing→TaxiIn join | **NOTE (low, visual)** | At `(0,0.7,12)` heading swaps +Z → +X in one frame: the new path's `follow_path` placement uses only forward look-ahead from its start, so the turn is a snap, not a swing. Nose faces travel immediately after (dot = 1.000 on TAXI_IN), so R7 still passes. |
| E11 | TaxiOut 90° corner at `(0,0.7,12)` | **NOTE (low, visual)** | The ±0.5 m look-ahead blends heading over ~1 m (≈0.1 s): SIM minimum nose-vs-instant-travel dot = 0.894 (≈26°) exactly at the corner instant, 0.999+ mean. Aircraft arcs its nose through the turn rather than snapping — acceptable, but it does not track the polyline corner exactly. |
| E12 | Runway-marking clipping | **NOTE (low, cosmetic)** | Body bottom `y=0.2` vs marking tops `y=0.255`: the aircraft overlaps marking boxes by 0.055 m when crossing `x=0` strips. Markings are pre-existing/unchanged and stand height `y=0.7` is mandated, so this is a pre-existing-geometry cosmetic issue, not an M1 regression. Similarly the first 6 m of taxi (x 0→6) runs over the runway surface, not the taxiway mesh (mesh starts at x=6) — geometrically level, visually fine. |

---

## 4. What was run vs. what was only read

### Actually run (in this sandbox)

1. **Git inspection** — `git fetch origin m1-movement`; `git show`/`git diff`
   `7c08811..c53a6e4`; programmatic comparison proving camera / runway /
   markings / environment / `project.godot` blocks are unchanged (only the
   `gd_scene` header line differs in `Airport.tscn`).
2. **GDScript parsing** — `gdparse` from gdtoolkit 4.8.0 (installed from
   PyPI) on both scripts: **exit 0, no parse errors**. `gdlint` run too:
   2 style findings only (§5 F3).
3. **Logic simulation (Python)** — line-for-line transcription of both
   scripts, driven at 60 fps, 30 fps, and dt=0.5 s, plus a zero-length-path
   variant. Curve sampling replicated Godot 4.8's algorithm from its source
   (`_bake_segment3d_even_length` with 0.2 m bake interval, max depth 10;
   `sample_baked` = clamped linear interpolation between baked points;
   `Basis.looking_at` −Z-forward semantics). Results quoted in §1/§3.
   This is a faithful model, **not** the engine.
4. **Scene-value parsing (Python)** — curve endpoints/lengths, monotonicity
   of takeoff `z`, baked-interval minima, and surface-height arithmetic.

### Only read (not executed)

- **The Godot 4.8 engine/editor was NOT run.** There is no Godot binary in
  the sandbox, and downloading one was blocked: the GitHub 4.8-stable Linux
  asset redirects to `release-assets.githubusercontent.com`, which is
  outside this sandbox's egress allow-list (TLS failure on both attempts);
  PyPI's `godot` package (123 KB) is an unrelated graph library, and
  building the engine from the `codeload` source was not attempted
  (toolchain/dependency footprint beyond this sandbox). Godot 4.8 **source**
  was fetched (sparse clone of `godotengine/godot@4.8-stable`) and read for
  `Curve3D`/`Basis.looking_at` semantics — reading source is not running it.
- Consequently **unverified in-engine**: actual console output (incl. the
  literal `M1 complete` print and any editor warnings on scene load),
  rendered appearance/camera framing, real-frame timer behaviour, and the
  visual snapping/clipping notes (E9–E12), which are computed from
  transforms/geometry rather than observed on screen.
- Per `ARCHITECTURE.md` §11.7 ("Do not claim code was tested unless it was
  actually run in the target Godot version") and §12 (Definition of Done:
  "opens in the pinned Godot version… runs without relevant errors"), R6/R10
  above are therefore marked conditional rather than plain PASS.

---

## 5. Findings (none block the required M1 sequence)

- **F1 (latent, low)** — E1/E2/E3: degenerate path inputs (coincident-point
  or empty curves, null paths/exports) would produce engine errors despite
  the script's `_length <= 0` shortcut. Shipped scenes never supply them.
- **F2 (visual, low)** — E9/E10/E11/E12: inter-cycle teleport, instant yaw
  into TaxiIn, ~1 m nose blend at the TaxiOut corner, 0.055 m marking
  overlap. Cosmetic; consider smoothing/turn radius in a later milestone if
  the owner wants it.
- **F3 (style only)** — `gdlint`: `class-definitions-order` at
  `aircraft.gd:2` and `flight_controller.gd:2` (`extends` before
  `class_name`). Parses and runs fine in Godot; style-tool preference only.
- **N4 (observation, very low)** — `Airport.tscn` header says
  `load_steps=23` while ext+sub resources total 21 (+1 scene = 22 by
  `Aircraft.tscn`'s convention); the base scene shipped with no
  `load_steps` at all, so the loader tolerates this — expect the editor to
  rewrite it on next save. `Aircraft.tscn` also has no scene UID (references
  elsewhere are by path, which resolves). Worth a glance in-editor, not
  expected to error.

---

## 6. Recommendation

**Accept M1's movement logic subject to one Godot 4.8 smoke run** by the
project owner/developer: open the project in 4.8, run the main scene,
confirm (1) no console errors/warnings on load or during the loop,
(2) five land→stand→(5 s)→runway→takeoff cycles, (3) a single
`M1 complete` print followed by a stopped aircraft, and (4) the red nose
leading throughout — ideally with a quick look at the two turn snaps
(E10/E11) and the cycle-reset pop (E9) to decide if they're acceptable for
M1. Everything that can be established without the engine — path geometry,
state machine, cycle counting, parking duration, nose orientation maths,
and preservation of camera/runway/markings/environment — **passes**.
