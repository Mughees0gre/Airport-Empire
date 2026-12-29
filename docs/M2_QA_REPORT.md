# M2 QA Investigation Report — `m2-gates` @ `679533a`

Independent QA investigation of M2 (2 gates, 1 shared runway, 4 flights),
Godot 4.8. **No production code was changed and no bug was fixed by QA.**
All M2 files were inspected read-only on branch `m2-gates`; this report is
the only deliverable.

| Field | Value |
|---|---|
| Commit tested (static/sim) | `m2-gates` @ `679533a2020e278cb7600b73d54d64967f26b2bb` — "Add M2 airport gates scene with shared runway flight flow" (2026-12-29) |
| Base | `main` @ `db5adaa3a3aa53317c119697717995deb11cb82c` (M1 + merged `ReservationManager`) |
| Change vs `main` | **Additions only, 5 files (+820 lines):** `scenes/AirportM2.tscn`, `scripts/m2/flight_manager.gd` (+`.uid`), `tests/test_m2_flight_flow.gd` (+`.uid`). Verified by `git diff main..m2-gates`: M1 scene/scripts, `ReservationManager`, its tests, and `project.godot` are **byte-identical** to `main`. |
| Plan followed | `docs/M2_QA_PLAN.md` (incl. 2026-12-29 owner overrides: `DEPARTED` only after `Takeoff` ends; runway requests strictly first-come-first-served; inactive flights hidden) |
| **Recommendation** | **FAIL** — one reproduced, deterministic defect (stacked visible aircraft while waiting, §4) blocks visual acceptance. The underlying flight logic otherwise traces correctly; no other blocking defect was found by static review / simulation. Engine re-test is still required after a fix (see §7). |

---

## 1. Test environment and method — read this before trusting any verdict

| Item | Detail |
|---|---|
| Engine execution | **NOT TESTED in Godot.** This sandbox has no Godot binary (`which godot` → none) and downloading Godot 4.8 from GitHub releases fails here (release-asset host is outside the sandbox egress allow-list; attempted 2026-12-29, no file downloaded, same failure as in M1/M2-plan QA). **No screenshot, editor run, or Android run was possible.** |
| What was run | (a) `git fetch`/`git diff`/`git show` on `origin/m2-gates` @ `679533a`; (b) `gdparse` (gdtoolkit 4.8.0) on all M2/M1 GDScript files — **all exit 0** (parse-only, not an engine test); `gdlint` — style-only findings (class-order ×1 in `flight_manager.gd:2`, max-line-length ×37 in the new test file — not engine errors); (c) a Python simulation transcribed line-for-line from `flight_manager.gd` + `ReservationManager` rules + `Aircraft` arc-length path movement at 60 fps (labelled **SIM** below — a model, **not** engine proof); (d) scene-data parsing of `AirportM2.tscn` paths/transforms. |
| Existing test suites | Present but **NOT RUN** (no engine): `tests/test_reservation_manager.gd` (14 cases) and the new `tests/test_m2_flight_flow.gd` (4 tests: full flow, FCFS, gate-failure/retry, departure timing). Run commands (from their headers): `godot --headless --path . --script tests/test_reservation_manager.gd` and `godot --headless --path . --fixed-fps 60 --script res://tests/test_m2_flight_flow.gd`. Their authors' reported passes were **not** independently reproduced here. |
| Verdict vocabulary | **PASS** = verified by an actual executed test · **FAIL** = defect reproduced (static trace + simulation, deterministic) · **NOT TESTED** = insufficient evidence / not executed · **STATIC REVIEW ONLY** = code read and traced, not executed. No in-engine visual pass is claimed anywhere in this report. |

SIM caveats: zero-handle Bézier segments are straight lines, so arc-length
sampling along the polyline matches `sample_baked`; same-frame tie races
(e.g. a turnaround expiring the same frame a gate frees) depend on
`_process` order (assumed Aircraft nodes before `FlightManager`, matching
scene-tree order) — this affects only which of two same-frame requests is
recorded first, not the invariants reported.

---

## 2. Results by investigation area

### 2.1 Aircraft movement

| Check | Verdict | Evidence |
|---|---|---|
| Follow assigned per-gate paths | **STATIC REVIEW ONLY** (no defect found) | `AirportM2.tscn` paths verified by parsing: shared `Landing (0,8,-45)→(0,0.7,-30)→(0,0.7,12)` (:181), `RunwayExit1/2` to `(±8,0.7,12)` (:184,:193), `TaxiIn1/2` to `(18/-18,0.7,12)` (:187,:196), `TaxiOut1/2` via `(0,0.7,12)` to `(0,0.7,-30)` (:190,:199), shared `Takeoff→(0,10,50)` (:202). `flight_manager.gd` selects paths by `gate_index` (:117-127 `_load_paths`, :217-223 start) and chains them in `_on_path_finished` (:225-252) in the correct order. SIM: every flight traverses Landing→RunwayExit→TaxiIn→(dwell)→TaxiOut→Takeoff with exact endpoints. Engine/visual: NOT TESTED. |
| Stop and resume correctly while waiting | **STATIC REVIEW ONLY** (no defect found) | Waiting flights have no active path (`Aircraft._process` early-returns when not moving; manager only calls `follow_path` on grant, `flight_manager.gd:210-223`). SIM: queued flights' positions are frozen until granted; departure waiters stay parked at their stand. Engine: NOT TESTED. |
| Waiting aircraft maintain separation / can multiple aircraft occupy the same position? | **FAIL** | **Yes — multiple aircraft occupy exactly the same position while waiting.** All inactive aircraft are visible at `(0,8,-45)` for up to ~48 s of sim time (full investigation §4). Active (moving/parked) aircraft kept ≥ 18.0 m apart in SIM; the stacking is exclusively not-yet-active flights. |
| Nose faces travel | **STATIC REVIEW ONLY** | New paths reuse unchanged `aircraft.gd`/`Aircraft.tscn` (nose at local −Z, `look_at` along travel; verified for M1). No M2-specific change. Engine/visual: NOT TESTED. |

### 2.2 Runway management

| Check | Verdict | Evidence |
|---|---|---|
| Only one aircraft using the runway at a time | **STATIC REVIEW ONLY** (no defect found) | Single-holder enforced by `ReservationManager` (`reserve_runway` → `RUNWAY_OCCUPIED`); flight layer only starts `Landing`/`TaxiOut` after a grant (:199-223). SIM per-frame audit: never >1 runway holder, 0 frames with >1 visible aircraft on the strip. Engine: NOT TESTED. |
| FIFO queue preserves arrival order | **STATIC REVIEW ONLY** (no defect found) | Explicit FIFO: `_runway_queue.append` if absent, serve only `pop_front()` head, break if reserve fails (:191-208); `runway_requests`/`runway_grants` logged. SIM (4 flights): requests `[FL001,FL002,FL001,FL003,FL002,FL004,FL003,FL004]` == grants in identical order. The shipped FCFS test asserts this but was NOT RUN here. Note: ordering is by *runway-request* enqueue time; a departure whose turnaround ends in the same frame as a gate release can enqueue after a just-assigned arrival (observed in SIM at t≈19.4 s and t≈40.2 s) — that is still FCFS by enqueue order, not a violation. |
| Runway becomes available after the correct phase | **STATIC REVIEW ONLY** (no defect found) | Arrival: released exactly at `RunwayExit` end, i.e. at clear points `(±8,0.7,12)` beyond the strip edge `x=±6` (:231-237, signal then grants next flight). Departure: held through `TaxiOut`+`Takeoff`, released at `Takeoff` end (:247-249). Free during `TURNAROUND` (:161-176; SIM confirms a landing proceeds while another flight is parked). Engine: NOT TESTED. |

### 2.3 Gate allocation

| Check | Verdict | Evidence |
|---|---|---|
| Both gates operate independently | **STATIC REVIEW ONLY** | `Stand1 (18,0.7,12)` (:163) and `Stand2 (-18,0.7,12)` (:171); mirrored taxiways/paths; manager index 0→Gate 1, 1→Gate 2 by auto-assignment order. SIM: both gates used concurrently (FL001→G1, FL002→G2, …). Engine/visual: NOT TESTED. |
| Two aircraft assigned to the same gate? | **STATIC REVIEW ONLY** (no defect found) | `reserve_gate` auto/explicit exclusivity + one-gate-per-aircraft in the unchanged `ReservationManager`; flight layer checks `Result.OK` before assigning (:178-189). SIM: never two holders per gate. Unit suite exists but NOT RUN here. |
| Full airport (4 flights, 2 gates) handled correctly? | **STATIC REVIEW ONLY for logic; FAIL for waiting-aircraft presentation** | Logic: FL003/FL004 wait in `REQUESTED` (no gate, no runway), are assigned in spawn order when a gate frees at `TaxiOut` end (:254-261), and all complete (SIM, §2.4). Presentation: those waiting flights are visibly stacked at spawn — §4. |

### 2.4 Flight lifecycle

| Check | Verdict | Evidence |
|---|---|---|
| Expected state progression | **STATIC REVIEW ONLY** (one naming observation) | `REQUESTED→GATE_ASSIGNED→LANDING→TAXIING→AT_GATE→TURNAROUND→READY_TO_DEPART→DEPARTED` implemented as coded (:19-28, transitions :161-252). **Observation (not a failure):** during `TaxiOut` and `Takeoff` the state remains `READY_TO_DEPART` with the visual step distinguished by `Step` (:218-221, :242-249) — `DEPARTED` is correctly withheld until `Takeoff` ends (owner override satisfied), but the state name no longer literally means "ready/waiting" while moving. Recorded for Freebuff awareness; no test in the suite objects. |
| Gate/runway released correctly, exactly once each | **STATIC REVIEW ONLY** (no defect found) | Gate: once, at `TaxiOut` end (:244). Runway: exactly twice per flight (arrival `RunwayExit` end :236; departure `Takeoff` end :248) — i.e. once per use. Repeat-release rejection is covered by the manager tests (NOT RUN here) and traced in SIM signal order. `flight.gate_index` is not reset after gate release but is unused afterwards (`get_gate` reads the manager) — cosmetic only. |
| All test flights eventually depart (no deadlock) | **STATIC REVIEW ONLY** (SIM: completes) | SIM 4-flight run: all `DEPARTED` at t≈83.3 s (5000 frames @60 fps), final gates/runway free, no stuck wait state — including the both-gates-full hand-over sequence (plan FLOW-11 scenario). No circular wait found statically: gate is reserved before any runway request, and a departing flight releases its gate before `Takeoff` while still holding the runway. Engine: NOT TESTED (shipped test has a 30000-frame watchdog). |

### 2.5 Regression (M1)

| Check | Verdict | Evidence |
|---|---|---|
| M1 functionality preserved | **STATIC REVIEW ONLY** (strong diff evidence; engine NOT TESTED) | `git diff main..679533a` = 5 added files only; `Airport.tscn`, `Aircraft.tscn`, `aircraft.gd`, `flight_controller.gd`, `ReservationManager`, `project.godot` (main scene still M1 `Airport.tscn`, `uid://dutyosumpaj6u`) all unchanged. M2 runs from its own scene (`AirportM2.tscn` is **not** the main scene — running the project normally still runs M1). M1's `M1 complete` print was **not** re-executed here: NOT TESTED in engine. |
| Scene loading / runtime errors | **NOT TESTED** | No engine run was possible, so "no errors" cannot be claimed. Static checks found no missing nodes/resources: all 8 `Path3D` names loaded in `_load_paths` exist in the scene; `load_steps=22` = 2 ext + 19 sub + scene; exports (`aircraft_scene`, `paths_root`, `aircraft_root`) are set in-scene; `gdparse` clean. Residual static risks in §6. |

---

## 3. Test-case results (plan IDs → verdicts)

| Case(s) | Area | Verdict |
|---|---|---|
| GATE-01…07 | Two gates, positions, mapping, paths, one runway | STATIC REVIEW ONLY — scene data correct as parsed (§2.1/2.3); engine NOT TESTED |
| RM-01…08 | ReservationManager units | NOT TESTED — suite exists (14 cases) but was not executed (no engine); manager unchanged from `main` |
| QUEUE-01…10 | FIFO runway queue | STATIC REVIEW ONLY — queue code correct by trace; SIM grants==requests; shipped FCFS test NOT RUN |
| RWY-01…04, 06…11 | Holds, release timing/points, exactly-once, `DEPARTED` timing | STATIC REVIEW ONLY — release points traced to correct events; SIM invariants hold; engine NOT RUN |
| MOVE-01…06, 08 | Per-gate movement cycles | STATIC REVIEW ONLY — endpoints/order verified from scene + SIM; visual NOT TESTED |
| MOVE-07 / FLOW-10 (departure half) | Hidden at `DEPARTED` | STATIC REVIEW ONLY — `visible=false` at `Takeoff` end (:251) is correct |
| **FLOW-09 / FLOW-10 (inactive half)** | **Inactive flights hidden, no spawn stacking** | **FAIL — reproduced (§4)** |
| FLOW-01…08, FLOW-11 | Four flights, full-airport, deadlock | STATIC REVIEW ONLY — SIM completes all 4 (83.3 s); engine NOT RUN |
| REG-01…06 | M1 regression | STATIC REVIEW ONLY (diff) / NOT TESTED (engine run, `M1 complete` count) |
| EDGE-01…08 | Failures/edges | NOT TESTED (except duplicate-spawn rejection traced at :111-113) |

No case is marked PASS anywhere above, because no Godot execution was
possible. `gdparse` exiting 0 on all files is the only executed check.

---

## 4. Stacked-aircraft investigation (the reported issue) — **FAIL, reproduced**

### 4.1 Expected behaviour
Per `docs/M2_QA_PLAN.md` FLOW-09/FLOW-10: a flight that is not yet active
(`REQUESTED`, or `GATE_ASSIGNED` waiting for the runway) must be **hidden**,
its aircraft must not pile up visibly at the spawn point `(0,8,-45)`, and it
becomes visible only when its `Landing` starts.

### 4.2 Root cause (static trace, deterministic)
In `scripts/m2/flight_manager.gd`:

- `spawn_flight()` **every** flight: `aircraft.position = SPAWN_POSITION`
  `(0,8,-45)` (:43, :120), instantiates `Aircraft.tscn` and adds it to the
  tree — **without ever setting `visible = false`**. The `Aircraft` root is
  a plain `Node3D` (visible by default).
- The only `visible = false` in the entire M2 code is at `Takeoff` end
  (:251, when the flight is already `DEPARTED`).
- On spawn, FL001 is immediately granted the runway and starts `Landing`
  from that same point; FL002 (`GATE_ASSIGNED`, runway queued) and
  FL003/FL004 (`REQUESTED`, no gate) simply sit at `(0,8,-45)`, visible.

This is not a race or a rendering glitch: with the default scene settings
(`spawn_on_start=true`, `spawn_count=4`) **four aircraft instances are
co-located and visible at `(0,8,-45)` at t=0**, and the inactive ones stay
there until their own `Landing` is granted.

### 4.3 Reproduction conditions and timeline
Reproduction (any of): (a) run `scenes/AirportM2.tscn` in Godot 4.8 with
default settings and watch the spawn/approach-start area `(0,8,-45)` during
the first ~48 s; or (b) headless probe — instantiate the scene with
`spawn_on_start=false`, `spawn_flight` FL001–FL004, await 2 frames, print
`id / state / visible / global_position` — expected (buggy) output: all
four `visible=true` at `(0,8,-45)`.

SIM timeline (60 fps model of the shipped logic; engine times will match
to within frame quantization because stage lengths/speed are data-driven):

| Sim time | Visible aircraft at `(0,8,-45)` | Note |
|---|---|---|
| t = 0 (spawn frame) | FL001+FL002+FL003+FL004 (4 co-located) | FL001 granted `Landing` instantly |
| 0.02–6.68 s | FL002+FL003+FL004 (3 stacked) | FL001 moving away; FL002 runway-queued, FL003/4 gateless |
| 6.68–27.52 s | FL003+FL004 (2 stacked) | FL002 landing; FL003/4 still `REQUESTED` |
| 27.52–48.35 s | FL004 alone, visible pre-activation | FL003 landing; FL004 still waiting for a gate |
| after 48.35 s | none inactive-visible | FL004 landing; stack gone only because all have activated |

Measured in SIM: minimum pairwise distance between **visible** aircraft =
**0.0 m**; frames with >1 visible aircraft on the runway strip = **0**
(the stack is at the airborne spawn point `y=8`, not on the strip).

### 4.4 Why the shipped tests do not catch this
`tests/test_m2_flight_flow.gd` is strong on logic invariants (holds per
step, FCFS order, gate/runway counts, `DEPARTED` timing, turnaround
frames) but has **no visibility/stacking assertions**: its only
`visible` use is the runway-strip physical check, which explicitly
excludes the spawn point (`pos.y < 1.5`, test :95), and its gate-retry
test asserts a waiting aircraft *"stays at the spawn point"* (:316) without
asserting it is hidden. The suite is therefore expected to pass headless
while this visual defect ships — predicted from reading the test, **not**
verified by running it (no engine here).

### 4.5 Severity and status
**Major (S2) visual/acceptance defect, P0 case FLOW-09.** Flight logic,
reservation safety, and runway exclusivity are unaffected (the stacked
aircraft are inactive; active traffic never collides in SIM). **The issue
is NOT fixed in `679533a`** — no hide-on-spawn/show-on-activation exists.
Suggested retest after a fix: FLOW-09/FLOW-10 probe above in-engine at
t≈0 s, ≈10 s, ≈30 s showing inactive flights `visible=false`, plus a
screenshot of the spawn area; confirm activation still appears exactly at
`Landing` start and disappearance at `DEPARTED` (:251 behaviour retained).

---

## 5. Screenshots / logs

- **Screenshots:** none — no engine available in the QA sandbox. None are
  fabricated; the spawn-area appearance must be captured during the
  in-engine retest (§7).
- **Engine logs:** none — the two headless suites were NOT RUN.
- **Simulation log (model, not engine):** excerpt in Appendix B. Key
  machine-checked outcomes: 5000 frames to all-`DEPARTED` (83.33 s),
  requests==grants (8 each), 0 two-on-strip frames, final gates/runway
  free, visible-at-spawn intervals as in §4.3.

---

## 6. Remaining risks / observations (STATIC REVIEW ONLY)

1. **State naming during departure movement:** state stays
   `READY_TO_DEPART` throughout `TaxiOut`+`Takeoff` (step carries the
   phase). Override-compliant, but any future UI/logic reading the state
   alone will misread a moving plane as "waiting". (S3)
2. **Head-of-line blocking (latent):** `_try_serve_runway` breaks on *any*
   non-OK reserve code for the queue head (:203-204). In traced normal
   operation the only possible code is `RUNWAY_OCCUPIED`, cleared by the
   release signal; but if a head flight ever returned e.g.
   `ALREADY_HOLDS_RUNWAY` (duplicate-request bug elsewhere), all queued
   flights would stall silently. Watch during retest; not reproduced.
3. **Same-frame enqueue races** (turnaround expiry vs gate release, SIM
   t≈19.4/40.2 s): grant order still equals recorded request order either
   way, so FCFS holds; exact order is engine `_process`-order dependent —
   determinism across runs should be confirmed in-engine (EDGE-06).
4. **`AirportM2.tscn` is not the main scene:** running the project runs
   M1's `Airport.tscn`. Testers must run the M2 scene explicitly —
   a wrong-scene run can masquerade as "M2 doesn't start / M1 still
   prints". (Documentation/process risk, S3.)
5. **No in-engine evidence at all for:** scene load errors, actual
   `M2 complete` print, turnaround timing in frames (test expects
   ±0.1 s at `--fixed-fps 60`), camera framing of Gate 2, turn snapping,
   nose orientation, Android behaviour. All remain NOT TESTED.
6. **Test-suite blind spot** (§4.4): add FLOW-09/FLOW-10 visibility and
   pairwise-separation assertions to `test_m2_flight_flow.gd` (by
   Freebuff/QA follow-up task — QA did not modify tests here).

---

## 7. Recommendation

**FAIL** — sign-off is blocked by the reproduced stacked-aircraft defect
(§4, plan FLOW-09/FLOW-10). Everything else investigated — path assignment
per gate, runway exclusivity and release points, FIFO grants, gate
exclusivity and hand-over, lifecycle incl. `DEPARTED`-after-`Takeoff`, and
M1 preservation by diff — showed **no defect by static review and logic
simulation**, but **none of it is engine-verified** (NOT TESTED), so it
cannot be upgraded to PASS from this sandbox.

Required before re-review (evidence, not a prescribed fix):
1. Fix inactive-flight visibility in Freebuff's M2 work (hide before
   `Landing` starts; show on activation; keep hide at `DEPARTED`).
2. In-engine Godot 4.8 run of **both** suites
   (`test_reservation_manager.gd`, `test_m2_flight_flow.gd`) with exit
   codes/output attached, plus a spawn-area screenshot/probe at
   t≈0/10/30 s proving FLOW-09/10.
3. M1 regression in-engine: exactly one `M1 complete` (REG-01).
Only then can this report be superseded by a PASS / CONDITIONAL PASS.

---

## Appendix A — commands actually run by QA

```bash
git fetch origin m2-gates main            # m2-gates @ 679533a2020e278cb7600b73d54d64967f26b2bb
git diff --stat origin/main origin/m2-gates        # 5 files, +820, additions only
git diff origin/main origin/m2-gates -- <M1 files, project.godot, ReservationManager>  # empty
gdparse scripts/m2/flight_manager.gd tests/test_m2_flight_flow.gd ...   # all exit 0
gdlint  scripts/m2/flight_manager.gd tests/test_m2_flight_flow.gd       # style only
python3 <transcribed-logic simulation, 60 fps>   # §4.3 / Appendix B (NOT Godot)
# Godot engine attempt: no binary present; 4.8 download from GitHub releases
# blocked by sandbox egress (release-asset host) -> suites NOT RUN.
```

## Appendix B — simulation event timeline (model excerpt, 60 fps)

```
t=0.000  spawn FL001..FL004 — all visible at (0,8,-45); FL001 granted, LANDING
t=5.883  FL001 LANDING end (0,0.7,12) -> RUNWAY_EXIT
t=6.683  FL001 RUNWAY_EXIT end (8,0.7,12); runway released -> FL002 LANDING granted
t=7.700  FL001 at Gate 1 (18,0.7,12) -> TURNAROUND (5.0 s)
t=13.350 FL002 RUNWAY_EXIT end (-8,0.7,12); runway released -> FL001 TAXI_OUT granted
t=19.367 FL001 TAXI_OUT end (0,0.7,-30); Gate 1 released -> FL003 assigned Gate 1, queued
t=27.517 FL001 TAKEOFF end -> DEPARTED (first DEPARTED; hidden)
t=34.183 FL003 RUNWAY_EXIT end; runway released -> FL002 TAXI_OUT granted
t=48.350 FL002 TAKEOFF end -> DEPARTED
t=69.183 FL003 TAKEOFF end -> DEPARTED
t=83.333 FL004 TAKEOFF end -> DEPARTED   (5000 frames; all done)
requests = grants = [FL001, FL002, FL001, FL003, FL002, FL004, FL003, FL004]
visible-at-spawn: 0.02–6.68s {FL002,FL003,FL004} · 6.68–27.52s {FL003,FL004} · 27.52–48.35s {FL004}
```
