# M2 QA Plan — Airport Management (2 gates, 1 shared runway, 4 flights)

Status: **TEST PLAN ONLY — preparation document. No M2 implementation has been
tested.** Prepared read-only; no production scene, script, test, or
`project.godot` was modified by QA, and Freebuff's `m2-gates` branch was not
touched (it does not exist on the remote yet — see §2).

| Field | Value |
|---|---|
| Project | Airport Empire — Godot **4.8**, GDScript, GL Compatibility (OpenGL 3.3), Android/mobile target with PC testing |
| Architecture source | `docs/M2_ARCHITECTURE.md` (on `main` @ `db5adaa3a3aa53317c119697717995deb11cb82c`) |
| Baseline inspected | `main` @ `db5adaa`: M1 implementation (identical to `m1-movement` @ `c53a6e4` for scenes/scripts/`project.godot` — verified by `git diff`), plus `scripts/simulation/reservation_manager.gd` and `tests/test_reservation_manager.gd` (byte-identical to `origin/arena/e6694a68-airport-empire` @ `cceacd3`) |
| M2 implementation branch | `m2-gates` (Freebuff) — **NOT AVAILABLE** at inspection time (2026-12-29, see §2). Inspection pending. |
| Sole M2 developer | Freebuff. QA does not modify production files, does not commit to `m2-gates`, does not merge. |
| QA deliverable | This file only: `docs/M2_QA_PLAN.md` |

Delivery note: this session is pinned to branch `arena/b443e0fb-airport-empire`
by the workspace, so this plan is pushed there instead of a new
`arena/m2-qa` branch. It is the only file added by this QA task.

> **Revision 2026-12-29 — owner overrides (these supersede
> `docs/M2_ARCHITECTURE.md` where they differ):** (1) `DEPARTED` is set
> **only after `Takeoff` ends** — a flight on `TaxiOut`/`Takeoff` is departing
> but is not yet `DEPARTED`. (2) Waiting runway requests are served
> **strictly first-come-first-served** (decided; no arrival/departure
> priority). Added/strengthened cases: RWY-10, RWY-11, FLOW-09, FLOW-10,
> FLOW-11, and the occurrence-count check in REG-01. All other content is
> unchanged from the first version of this plan.

---

## 1. Verdict vocabulary (used in this plan and in all future M2 QA reports)

| Verdict | Meaning |
|---|---|
| **PASS** | Verified by an actual test execution (headless Godot 4.8 run or scripted scene run) with the output/exit code recorded. |
| **FAIL** | An actual defect was reproduced by a test execution, with reproduction steps and output recorded. |
| **NOT TESTED** | Insufficient evidence: not executed, branch/build unavailable, or harness/API not yet known. |
| **STATIC REVIEW** | Code/scene inspected and traced by reading, but not executed. A STATIC REVIEW pass is **not** a PASS. |

Nothing in §3 (current baseline) is a PASS for M2: the M2 features do not exist
yet on any inspected ref, and no Godot engine run was possible in the QA
sandbox (no Godot binary; see §8.3). All §3 rows are STATIC REVIEW / NOT TESTED.

---

## 2. What was inspected for this plan (evidence log)

Ran (read-only git + parsers, 2026-12-29):

- `git fetch origin main …` → `main` @ `db5adaa` ("Merge remote-tracking
  branch 'origin/docs/m2-architecture'").
- `git ls-remote --heads origin` → heads are `main`, `m1-movement`,
  `docs/m2-architecture`, `arena/b443e0fb-airport-empire`,
  `arena/e6694a68-airport-empire`. **`m2-gates` is absent** (`git fetch origin
  m2-gates` → `fatal: couldn't find remote ref m2-gates`;
  `git ls-remote origin m2-gates` returns nothing). Freebuff's branch
  inspection is therefore **pending** — this plan is built from the
  architecture document plus the `main` baseline, as instructed.
- Read in full: `docs/M2_ARCHITECTURE.md`, `scripts/simulation/reservation_manager.gd`
  (387 lines), `tests/test_reservation_manager.gd` (569 lines, 14 cases),
  M1 `scripts/aircraft.gd` / `scripts/flight_controller.gd` / both scenes
  (via the M1 QA in `docs/M1_QA.md` and re-diffing).
- `git diff c53a6e4 origin/main` → M1 scenes/scripts/`project.godot`
  **unchanged**; only additions are the reservation manager + its tests and
  the architecture doc. `git diff origin/arena/e6694a68-airport-empire
  origin/main` → manager/tests identical; only `docs/M2_ARCHITECTURE.md` added.
- `gdparse` (gdtoolkit 4.8.0, PyPI) on `reservation_manager.gd`,
  `test_reservation_manager.gd`, `aircraft.gd`, `flight_controller.gd`:
  **all exit 0** (parse-only check; this is not an engine test).
  `gdlint` reports 6 style-only `class-definitions-order` findings in
  `reservation_manager.gd` (signals/constants ordering) — not engine errors.

Not run: any Godot engine/editor execution (no binary in sandbox). The
existing reservation tests were **not** executed for this plan.

---

## 3. Current baseline vs. M2 requirements (STATIC REVIEW — pre-implementation)

This is the state of `main` today, **before** Freebuff's M2 work lands. It is
a starting point for QA, not a judgement on unpushed work-in-progress.

| Req | M2 requirement | Baseline on `main` (STATIC REVIEW) | Verdict today |
|---|---|---|---|
| R1 | Two gates exist | `ReservationManager` defaults to 2 gate indices (0,1); scene has **one** stand only (`Stand` at `(18,0.7,12)` + one marker). No Gate 2 node. | NOT TESTED (scene part missing) |
| R2 | Gate 1 at `(18, 0.7, 12)` | `Stand` node transform is exactly `(18,0.7,12)`. | STATIC REVIEW only |
| R3 | Gate 2 at `(-18, 0.7, 12)` | No such node/path on `main`. Architecture §3.5 defines it. | NOT TESTED (missing) |
| R4 | Both gates accessible | Only Gate-1 taxi paths exist (`TaxiIn`/`TaxiOut` to `(18,0.7,12)`). No Gate-2 paths. | NOT TESTED (missing) |
| R5 | Exactly one shared runway | Scene: one `Runway` mesh (12×0.2×70 at origin). Manager: `RUNWAY_COUNT=1`, single holder enforced in code. | STATIC REVIEW only |
| R6 | Four test flights supported | Manager tests already drive 4 IDs (`FL001`–`FL004`) through reserves/releases. No flight layer/spawn yet. | NOT TESTED |
| R7 | Runway FCFS queue | **No queue exists anywhere yet.** Manager rejects contenders with `RUNWAY_OCCUPIED`; architecture §3.7 says "retry when `runway_released` fires" — retry-on-signal alone does **not** guarantee FCFS. **Override (2026-12-29): FCFS is decided** — waiting runway requests are served strictly first-come (see §5.3). An explicit ordered queue is Freebuff/flight-manager work to be tested. | NOT TESTED (missing) |
| R8 | Never 2 aircraft on runway at once | Manager enforces one runway *holder*; whether holders == geometric occupancy depends on hold/release timing in the flight layer (architecture §3.6 rules 1–2: hold through `Landing`+`RunwayExit`, and through `TaxiOut`+`Takeoff`). No flight layer yet. | STATIC REVIEW only |
| R9 | Gate reservations prevent double-booking | Manager code + 14-case test suite cover this at unit level (explicit/auto, one-gate-per-aircraft, owner-only release, no-mutation-on-failure, randomized invariants, seed `20261228`, 2000 steps). Suite **not executed** by QA. | STATIC REVIEW (suite exists, NOT RUN) |
| R10 | Aircraft complete movement cycles (per gate) | M1 single-aircraft cycle verified in M1 QA (simulation + static; engine run by M1 owner). No per-gate M2 paths/flights yet. | NOT TESTED for M2 |
| R11 | M1 functionality intact | On `main` today M1 files are byte-identical to `c53a6e4`. Regression must be re-proven on the M2 branch after Freebuff's changes. | STATIC REVIEW today; must re-test on `m2-gates` |

Also noted (STATIC REVIEW): `ReservationManager._init` asserts `gate_count >= 1`
in debug builds but clamps with `maxi` — behaviour for `new(0)`/negative counts
is build-dependent and needs an agreed expectation (case RM-07, question Q8).
`clear_all()` emits **no signals by design** — the flight layer must never use
it mid-flight if it listens for release signals.

---

## 4. Intended M2 behaviour being tested (from `docs/M2_ARCHITECTURE.md`)

Summary of the approved design the plan tests against (architecture §3):

- **Gate index mapping:** index `0` = Gate 1 at `(18,0.7,12)` (existing M1
  stand); index `1` = Gate 2 at `(-18,0.7,12)`. `ReservationManager` knows
  indices only — positions live in the flight/presentation layer.
- **States:** `REQUESTED → GATE_ASSIGNED → LANDING → TAXIING → AT_GATE →
  TURNAROUND → READY_TO_DEPART → DEPARTED`, with per-flight `StringName` IDs.
  **Override:** `DEPARTED` is assigned **only after `Takeoff` ends** (the
  architecture's "set `DEPARTED` when `TaxiOut` starts" is superseded). The
  intermediate departing state name during `TaxiOut`/`Takeoff` is Freebuff's
  choice; the testable rule is `state != DEPARTED` until the takeoff-end
  event (RWY-11).
- **Arrival:** reserve gate first (auto = lowest free). Then queue for and
  reserve the runway; only then start shared `Landing`. Hold runway through
  `Landing` and new `RunwayExit` segment (runway → clear point off-strip,
  proposal `x=8` / `x=-8` — Q2); release runway exactly when `RunwayExit`
  ends; then `TaxiIn` to the gate; `AT_GATE` → `TURNAROUND` timer (placeholder
  5.0 s) → `READY_TO_DEPART`. Runway is **free** during `AT_GATE`/`TURNAROUND`.
- **Departure:** queue for runway **before** leaving the stand (stays in
  `READY_TO_DEPART` at the gate while waiting). Hold runway from start of
  `TaxiOut` (which backtracks on the runway to `(0,0.7,-30)`) through
  `Takeoff` to `(0,10,50)`. Release the **gate** exactly once at end of
  `TaxiOut` (aircraft now on runway, takeoff starting) — the gate is then
  reservable while the predecessor is still taking off — note the
  predecessor is **not yet `DEPARTED`** at that moment (override above).
  Release runway exactly once at end of `Takeoff`, and set `DEPARTED` only
  then.
- **Shared vs per-gate paths:** `Landing`/`Takeoff` shared (one runway);
  arrival/departure taxi paths per gate. Fixed reference speed 10.0 units/s.
- **No M2 scope:** money, UI, saving, gate unlocking, passengers (M3/M4).

Where the architecture is silent or undecided, this plan marks the case
**OPEN-Q** and lists the question for Freebuff/owner in §9 instead of
inventing expected behaviour.

---

## 5. Test cases

Conventions: **P0** = must pass to merge M2; **P1** = should pass, may be
waived only by owner decision recorded in the QA report. "Auto" = headless
Godot 4.8 scripted test (new QA/Freebuff harness files, §7); "Manual" =
human watching the editor/Android build. Expected coordinates are exact
unless a tolerance is stated (positions come from baked `Curve3D` endpoints).

### 5.1 Gate & scene validation (GATE)

| ID | Pri | Type | Case | Expected |
|---|---|---|---|---|
| GATE-01 | P0 | Auto (scene probe) | Count gates on `m2-gates` scene(s): manager `gate_count()==2` with default construction AND exactly 2 gate/stand nodes in the M2 scene. | Both counts = 2; no third stand. |
| GATE-02 | P0 | Auto | Gate 1 stand position. | `(18, 0.7, 12)` within 1e-3 per axis (M1 `Stand` unchanged). |
| GATE-03 | P0 | Auto | Gate 2 stand position. | `(-18, 0.7, 12)` within 1e-3 per axis. |
| GATE-04 | P0 | Auto | Index→position mapping: reserve gate index 0 for a flight, drive it to its stand. | Flight parks at `(18,0.7,12)`; index 1 parks at `(-18,0.7,12)`. (If Freebuff maps differently, this test is the contract that catches it — confirm Q3 mapping first.) |
| GATE-05 | P0 | Auto+Manual | Both gates accessible simultaneously: 2 flights parked, one per gate at the same time. | Each at its exact stand, gates held by different flights, no overlap. Manual: both stands visibly occupied, markers correct. |
| GATE-06 | P0 | Auto | Exactly one shared runway: scene `Runway` node count = 1; manager `runway_count()==1`; both gates share the same `Landing`/`Takeoff` paths. | 1 and 1; per-gate taxi paths only for taxi segments. |
| GATE-07 | P0 | Auto | Per-gate path endpoints: Gate-2 arrival clear point x < -6 (off strip, proposal -8) then stand `(-18,0.7,12)`; departure stand → `(0,0.7,12)` → `(0,0.7,-30)`. Gate-1 mirrored. All ground-path endpoints `y=0.7`. | Endpoints match architecture §3.5 exactly as frozen from the branch's actual curve data at inspection (record actuals in QA report before judging). |
| GATE-08 | P1 | Manual | Visual: Gate 2 stand/marker/taxiway present and symmetric-ish with Gate 1; nothing z-fights or floats (body bottom flush at y=0.2). | Looks correct in editor view; note any clipping like M1's 0.055 m marking overlap (pre-existing, not M2 regression). |

### 5.2 ReservationManager unit tests (RM) — existing suite + additions

Existing suite (`tests/test_reservation_manager.gd`, 14 cases) must be
re-run unmodified on the M2 branch first. STATIC REVIEW mapping: initial
state, reserve gate, no double-booking, one-gate-per-aircraft, auto
assignment, release ownership, runway single holder, gate/runway
independence, invalid arguments, rejection signal, `release_all`,
`clear_all`, failures-don't-mutate, randomized invariants (2000 steps,
seed 20261228, FL001–FL004).

| ID | Pri | Type | Case | Expected |
|---|---|---|---|---|
| RM-01 | P0 | Auto | Run existing suite headless on Godot 4.8 (§7 command). | Exit code 0; final line `PASS: … checks across 14 cases.` Any FAIL = FAIL verdict for R9 with output attached. |
| RM-02 | P0 | Auto | Double-booking attempts (explicit + auto) after RM-01. | `GATE_OCCUPIED` / `NO_FREE_GATE`; first owner keeps gate; no state change; one `reservation_rejected` each. |
| RM-03 | P0 | Auto | Invalid inputs: empty `StringName`, gate index 2 / -2 / -7 (except `AUTO_GATE=-1` where legal), wrong-owner releases, double releases. | Correct non-OK `Result` codes per manager enum; snapshot unchanged. |
| RM-04 | P1 | Auto | `result_to_string()` for every code 0–11 and an out-of-range code. | Names match enum; unknown → `UNKNOWN_RESULT(n)`; never crashes. |
| RM-05 | P1 | Auto | `release_all` idempotence in flow context: call at gate-release point, then again. | First frees gate only (runway still held during Takeoff — see RWY-05); second returns 0, no signals, runway unaffected if called again. |
| RM-06 | P1 | Auto | `clear_all()` mid-flight misuse guard: verify flight layer never calls it except new-game/reset paths defined by design. | Static check + no-signal behaviour asserted; if flight layer relies on signals after `clear_all`, FAIL. |
| RM-07 | P1 | Auto | Edge construction: `ReservationManager.new(0)` and `new(-3)`. | **OPEN-Q (Q8):** agree expected (debug assert abort vs clamped 1 gate) before running; then assert exactly that and record build type (debug/release) in report. |
| RM-08 | P1 | Auto | Signal accounting: sequence reserve→reject→release→reserve-both-gates; count each signal. | Exactly one success signal per successful mutation; one rejection per rejected call; payloads (kind/index/id/reason) correct. |

### 5.3 Runway queue fairness — FCFS (QUEUE)  *(core new M2 behaviour)*

Decided rule (override 2): strict first-come-first-served by runway-enqueue
order across arrivals and departures alike; no priority class.

Design intent to test: runway requests join **one** first-come-first-served
queue. A flight may only start the runway-using movement (`Landing` for
arrivals, `TaxiOut` for departures) when it is at the head of the queue **and**
holds the runway. Retry-on-`runway_released` without an explicit ordered
queue does not satisfy this — QUEUE-03 exists to catch exactly that.

| ID | Pri | Type | Case | Expected |
|---|---|---|---|---|
| QUEUE-01 | P0 | Auto | Two gate-assigned arrivals request runway in order A, then B, while runway held by C. Release C. | A reserves next and lands first; B waits (state/position frozen) until A clears (`RunwayExit` end). Log order = A,B. |
| QUEUE-02 | P0 | Auto | Mixed contention: departure D enqueues at t1; arrival A enqueues at t2>t1; runway frees. | D gets runway next (strict FCFS, no implicit departure/arrival priority — decided, override 2). Any priority inversion = FAIL. |
| QUEUE-03 | P0 | Auto | No barging: queued waiter W exists; a brand-new flight N requests runway in the same frame the previous holder releases (force by calling N's reserve immediately on `runway_released`, before W's retry). | W (earlier enqueue) still goes first; N queues behind W. Any implementation where "whoever calls first after release wins" FAILS this. |
| QUEUE-04 | P0 | Auto | Four-flight FCFS audit: enqueue sequence is recorded (flight, kind arrival/departure, seq no.); runway grant order logged over the whole 4-flight run. | Grant order == enqueue order for every grant; zero overtakes; zero flights granted without enqueue. |
| QUEUE-05 | P0 | Auto | Starvation bound: 4 flights continuously contend (arrivals + departures as they free gates). | Every flight completes; no flight waits through more than (number of contenders ahead) runway grants. Total run terminates within watchdog (§7). |
| QUEUE-06 | P1 | Auto | Duplicate enqueue: same flight requests runway twice while waiting (and again while holding). | Second request is a no-op/rejected (`ALREADY_HOLDS_RUNWAY` when holding); flight occupies exactly one queue slot; no double grant later. |
| QUEUE-07 | P1 | Auto | Waiter immobility: while queued, sample position+state every frame. | Arrival waiter: does not start `Landing`. Departure waiter: stays parked at its stand in `READY_TO_DEPART`. No drift, no partial path starts. |
| QUEUE-08 | P1 | Auto | Gate-waiting flights vs runway queue: FL003/FL004 have no gate (2 gates held). | They do **not** hold or enqueue for the runway (gate-first per architecture §3.7) and do not block QUEUE-04 order. Gate-wait order when a gate frees at `TaxiOut` end: assert FCFS as well unless Freebuff/owner specifies otherwise at branch inspection (remaining sub-question Q1b, §9) — gate-waiters must never consume a runway slot ahead of an earlier runway waiter. |
| QUEUE-09 | P1 | Auto | Simultaneous eligibility: two turnarounds end on the same frame → both `READY_TO_DEPART`. | Deterministic tie-break (enqueue sequence assigned in flight-creation/turnaround-end order); repeated runs give identical grant order (see EDGE-06). |
| QUEUE-10 | P1 | Auto | Failed reserve retry: force `RUNWAY_OCCUPIED` for head-of-queue flight by test-only pre-hold. | Flight remains queued/waiting, state unchanged, grants successfully on later retry after release. No lost request. |

### 5.4 Runway & gate hold/release timing (RWY)

| ID | Pri | Type | Case | Expected |
|---|---|---|---|---|
| RWY-01 | P0 | Auto | Single-holder invariant: sample every frame during 4-flight run: `runway_owner()` unique; count of aircraft geometrically on strip (`x∈[-6,6]` body-adjusted, `z∈[-35,35]`, y≈0.7) ≤ 1 *while in a runway-using phase* (Landing/TaxiOut/Takeoff/RunwayExit). | Never violated. (Geometric check must use the same clear-point rule as RWY-02; log any frame violating either.) |
| RWY-02 | P0 | Auto | Arrival hold: runway held from before `Landing` starts, through touchdown/rollout/`RunwayExit`; free **exactly** at `RunwayExit` end (aircraft at clear point, proposal `(±8,0.7,12)`). | `is_runway_free()` false before, true immediately after end-of-`RunwayExit` event; not released at touchdown `(0,0.7,-30)` and not at `(0,0.7,12)` runway-exit start. |
| RWY-03 | P0 | Auto | Departure hold: reserved **before** `TaxiOut` starts; held through backtrack (`TaxiOut` crosses strip `x=6→0`, `z=12→-30`) and `Takeoff`; free at `Takeoff` end. | No frame during `TaxiOut`/`Takeoff` with runway free or owned by another; also flight not yet `DEPARTED` in any of those frames (RWY-11). |
| RWY-04 | P0 | Auto | Runway free during turnaround: flight parked in `AT_GATE`/`TURNAROUND` holding only its gate. | `is_runway_free()==true`; another flight can land/depart meanwhile (prove with QUEUE-01 timing overlap). |
| RWY-05 | P0 | Auto | Gate release point: gate held through `TURNAROUND` and `TaxiOut`; released at `TaxiOut` end / `Takeoff` start. New flight reserves that gate **while predecessor still holds runway on Takeoff**. | `gate_owner()==NO_AIRCRAFT` from that instant; new flight becomes gate-assigned but queues for runway (QUEUE-08); predecessor still `holds_runway`. |
| RWY-06 | P0 | Auto | Exactly-once releases: after normal completion, call `release_gate`/`release_runway` again for the finished flight. | `GATE_NOT_RESERVED` / `RUNWAY_NOT_RESERVED`; state snapshot unchanged; no duplicate success signals. |
| RWY-07 | P0 | Auto | Non-owner release attempts in flow (other flight tries to free gate/runway). | `NOT_GATE_OWNER` / `NOT_RUNWAY_OWNER`; owners keep resources; flight flow unaffected. |
| RWY-08 | P1 | Auto | AABB separation: every frame, pairwise aircraft bounding boxes (body 3×1×4 + nose) must not intersect, in 2-flight and 4-flight runs. | Zero intersections; report minimum centre distance observed. |
| RWY-09 | P1 | Auto | Failure leaves state clean: injected `NO_FREE_GATE` (5th request with 2 parked) and `RUNWAY_OCCUPIED`. | Requester stays in wait state, holds nothing extra, position unchanged; later retry succeeds (FLOW-06). |
| RWY-10 | P0 | Auto | Exactly-once release audit over the full 4-flight run: harness counts, per flight, `gate_reserved`/`gate_released`/`runway_reserved`/`runway_released` signals and return codes; after each release, attempt the same release a second time. | Per flight: gate reserve×1 + release×1, runway reserve×1 + release×1. Per gate index: reserves/releases strictly alternate (R,G,R,G…) and end free. Every repeat release returns `GATE_NOT_RESERVED`/`RUNWAY_NOT_RESERVED`, emits no success signal, changes no state. (Extends RWY-06 from final state to every flight and gate.) |
| RWY-11 | P0 | Auto | `DEPARTED` timing (override 1): sample the departing flight's state every frame from `READY_TO_DEPART` through `TaxiOut` and `Takeoff`, for both gates. | `state != DEPARTED` on **every** frame of `TaxiOut` and `Takeoff` (record the branch's intermediate departing state name); transition to `DEPARTED` exactly on the `Takeoff`-end event (same frame); completion counting in FLOW-03/FLOW-05 increments only then — even though its gate is already free during `Takeoff` (RWY-05). `DEPARTED` set at `TaxiOut` start/end or `Takeoff` start = FAIL. |

### 5.5 Aircraft movement per gate (MOVE)

Reference speed 10.0 units/s (architecture §3.3) unless branch config says
otherwise — record actual configured speed/turnaround from the branch into
the QA report before judging durations.

| ID | Pri | Type | Case | Expected |
|---|---|---|---|---|
| MOVE-01 | P0 | Auto | Gate-1 full cycle endpoints: `Landing (0,8,-45)→(0,0.7,-30)→(0,0.7,12)`; `RunwayExit→(±8…,12)`; `TaxiIn→(18,0.7,12)`; dwell; `TaxiOut→(0,0.7,12)→(0,0.7,-30)`; `Takeoff→(0,0.7,20)→(0,10,50)`. | Each stage finishes at the exact endpoint (1e-3); stages in order; positions continuous between stages (no jumps > 1 frame-step except documented resets). |
| MOVE-02 | P0 | Auto | Gate-2 full cycle, mirrored: stand `(-18,0.7,12)`, clear point proposal `(-8,0.7,12)`, shared landing/takeoff endpoints identical to MOVE-01. | As MOVE-01 with Gate-2 values. |
| MOVE-03 | P0 | Auto | Turnaround dwell at each gate. | Aircraft stationary at stand for configured turnaround (placeholder 5.0 s ± 1 frame at 60 fps); gate held, runway free throughout (RWY-04). |
| MOVE-04 | P0 | Auto | Stage durations at reference speed. | Each stage duration ≈ baked_length/10 ± 1 frame (+ timer stage = turnaround). Report actuals. |
| MOVE-05 | P1 | Auto | Nose direction on all new paths (reuse M1 method: nose mesh at local −Z, `look_at` along travel). | Dot(nose, travel) ≥ 0.99 grounded stages; ≥0.89 only within ±0.5 m of a 90° corner (M1 TaxiOut behaviour); red nose visible leading. Manual spot-check. |
| MOVE-06 | P0 | Auto | Two flights complete full cycles **concurrently** (FL→Gate1, FL→Gate2 spawned together). | Both reach stands, dwell, depart; RWY-01/RWY-08 invariants hold; no stuck flight. |
| MOVE-07 | P0 | Auto | Departed aircraft cleanup. | Exactly when state becomes `DEPARTED` (Takeoff end, RWY-11) the aircraft becomes hidden/removed and stays so; during `TaxiOut`/`Takeoff` (not yet `DEPARTED`) it remains visible. Afterwards it blocks no gate/runway geometrically or logically. Hide-flag vs node-remove is Freebuff's choice (**Q7** method only) — the observable hidden-at-`DEPARTED` result is asserted (FLOW-10). |
| MOVE-08 | P1 | Manual | Visual flight: watch Gate-2 arrival + departure, runway waits, gate hand-over at `TaxiOut` end. | No visible overlap on runway, no aircraft driving through the other at `z=12` taxiway, waits read clearly. Record clip/notes. |

### 5.6 Four-flight support (FLOW)

Interpretation tested here: **four flight objects/requests exist concurrently**
(2 gated + 2 waiting), all eventually complete — not four airborne at once
(only 2 gates + 1 runway exist). Confirm with owner if a different meaning
was intended (Q4).

| ID | Pri | Type | Case | Expected |
|---|---|---|---|---|
| FLOW-01 | P0 | Auto | Spawn 4 flights at once (`FL001`–`FL004` or branch IDs — record API). | 4 distinct flight objects/aircraft, unique IDs, none stuck in spawn; exactly 2 gate holders, ≤1 runway holder at all times. |
| FLOW-02 | P0 | Auto | Invariant soak over whole run (per-frame): gates held ≤2 distinct flights; one gate per flight; runway holders ≤1; no flight in two states. | Zero violations (reuse manager invariants + flight-state checks). |
| FLOW-03 | P0 | Auto | All four complete: every flight reaches `DEPARTED` end state within watchdog (suggest 600 s simulated at 1× speed, or scaled-clock equivalent — record method). | All 4 done; both gates free; runway free; no parked ghost aircraft. |
| FLOW-04 | P0 | Auto | Gate hand-over pipeline: FL003 takes Gate 1 the moment FL001's `TaxiOut` ends, while FL001 still taking off. | FL003 gate-assigned + runway-queued, does not land until FL001's `Takeoff` ends and its FCFS turn arrives (RWY-05+QUEUE-04). |
| FLOW-05 | P1 | Auto | Completion order audit vs enqueue/grant log. | Runway grants FCFS (QUEUE-04); flight completion order follows grant order. Numeric ID order is **not** required. |
| FLOW-06 | P1 | Auto | Blocked-at-gate retry: request 3rd flight while both parked (turnaround). | Stays `REQUESTED`, holds no runway, moves nowhere; progresses after first gate release. |
| FLOW-07 | P1 | Auto | Duplicate flight ID spawn (`FL001` twice). | **OPEN-Q (Q6):** expected rejection/no second aircraft with same ID. Assert chosen behaviour; silent double-booking = FAIL. |
| FLOW-08 | P1 | Auto | Determinism: run FLOW-01 twice headless. | Identical grant/completion order and invariant counts (no RNG in flow, or seeded). |
| FLOW-09 | P0 | Auto | Hidden inactive flights: spawn 4 flights at once; before any `Landing` starts, probe every aircraft's visibility (root/mesh visible-in-tree) and position. | Flights not yet active (`REQUESTED`, `GATE_ASSIGNED` waiting for runway, waiting for a gate) are **hidden**; no visible aircraft are stacked at the spawn/landing-start point `(0,8,-45)` — zero aircraft visible there before first activation, at most one at that point ever. Implementation (visible flag, not-yet-added, pooled) is free; the observable result is asserted. Two visible aircraft within 1e-3 of the spawn point, or any visible pre-activation aircraft = FAIL. |
| FLOW-10 | P0 | Auto+Manual | Visibility transitions over each flight's life in the 4-flight run: sample (state, visible) every frame for all flights. | Hidden while pre-`Landing`; becomes visible exactly when its `Landing` starts (runway granted + first movement); stays visible through taxi, parking, turnaround, and departure waits (`READY_TO_DEPART` at a stand is visible, parked); hidden again exactly when `DEPARTED` is set (Takeoff end). At every frame: visible aircraft count == flights between Landing-start and `DEPARTED` (inclusive of departing-in-`TaxiOut`/`Takeoff`). Manual: no stack of planes at spawn in editor view. |
| FLOW-11 | P0 | Auto | No deadlock with both gates full: FL001+FL002 parked in the two gates (turnarounds ending), FL003+FL004 waiting for gates. FL001 enqueues runway and departs; FL002 enqueues behind it; Gate 1 frees at FL001's `TaxiOut` end so FL003 becomes gate-assigned and enqueues behind FL002; FL004 follows at the next gate release. Watchdog as FLOW-03. | All 4 flights complete (`DEPARTED` only after own `Takeoff` ends); runway grants == enqueue order (QUEUE-04 — assert grant order equals recorded enqueue order, not hard-coded IDs if turnaround timing differs); every wait state (`REQUESTED`, `GATE_ASSIGNED`, `READY_TO_DEPART`, runway queue) exits; final gates+runway free. Circular wait (e.g. gate released only at `DEPARTED` while queue head needs that gate, or a runway holder waiting for a gate) = FAIL deadlock — attach per-flight state/hold snapshot at watchdog expiry. |

### 5.7 M1 regression (REG)

| ID | Pri | Type | Case | Expected |
|---|---|---|---|---|
| REG-01 | P0 | Auto+Manual | M1 demo still works on M2 branch: run main scene (M1 mode). | 5 cycles, ~5 s parking/cycle, `M1 complete` printed **exactly once** (occurrence count of the line `M1 complete` in captured output == 1; zero or ≥2 = FAIL), then aircraft stops with no further prints/cycles during the observation window. Headless: capture output until print, then stop process (M1 scene does not self-quit — use timeout wrapper, §7). |
| REG-02 | P0 | Auto (git diff) | Diff `c53a6e4..m2-gates` for M1 files: `scripts/aircraft.gd`, `scripts/flight_controller.gd`, `scenes/Aircraft.tscn`, M1 nodes/paths/camera/runway/markings/environment in the scene, `project.godot`. | No deletions/renames/coordinate changes to M1 items above; additions only, under new names. Any change needs explicit owner approval noted in QA report. (Baseline today: identical — §2.) |
| REG-03 | P0 | Auto | If `aircraft.gd` gained a `flight_id` (architecture §6.1 allows optional default), M1 `follow_path` behaviour unchanged. | M1 movement results identical to M1 QA (endpoints/timing); default id empty. |
| REG-04 | P0 | Auto | M1 and M2 controllers never drive the same `Aircraft` node simultaneously (mode switch or separate scenes per architecture §6.3–6.4). | Exactly one active driver per aircraft at all times; no double `follow_path`, no fighting timers. |
| REG-05 | P1 | Auto | Manager stays presentation-free on M2 branch (no scene-tree/node references added to `reservation_manager.gd`). | RM-01 suite still runs without instantiating any scene; diff shows no such coupling. |
| REG-06 | P1 | Manual | Open project in Godot 4.8 editor: no load errors, main scene UID resolves, M1 scene view unchanged except approved additions. | Clean editor Output panel; screenshot/diff reviewed. |

### 5.8 Failure & edge cases (EDGE)

| ID | Pri | Type | Case | Expected |
|---|---|---|---|---|
| EDGE-01 | P1 | Auto | Empty-string flight spawn/request at flight layer. | Rejected with no aircraft/state created; no crash; manager sees no invalid hold (manager itself screens `&""` — RM-03). |
| EDGE-02 | P1 | Auto | Reserve/release with unknown gate index at flight layer (mapping bug injection in test harness only — never edit production for tests). | Rejected, flight stays in wait state, retry with valid gate works. |
| EDGE-03 | P1 | Auto | Runway request while already holding; release by non-owner mid-flow. | `ALREADY_HOLDS_RUNWAY` / `NOT_RUNWAY_OWNER`; queue and holds unchanged (QUEUE-06, RWY-07). |
| EDGE-04 | P1 | Auto | Low-FPS / delta spike (e.g. forced dt=0.5 s steps) during 2-flight run. | Endpoints still exact and invariants hold (M1 clamp behaviour); dwell quantises ≤1 frame; no skipped gate/runway release events. |
| EDGE-05 | P1 | Auto | Quit/reload mid-flight, relaunch. | Fresh run starts clean (M2 has no save — M3 scope); no stale holds carried over (process state only). |
| EDGE-06 | P1 | Auto | Repeatability: FLOW-01 ×3 runs. | Same grant order each run (see FLOW-08/QUEUE-09). |
| EDGE-07 | P2 | Manual | Android/PC smoke: install/run M2 scene on device or PC build. | Runs without errors in log; both gates visible/reachable on screen; no touch UI expected in M2 (none = pass, not fail). |
| EDGE-08 | P2 | Auto | Timer pause behaviour: turnaround timer under paused tree/process modes per design settings. | Behaviour matches branch's chosen process modes; document actual. **OPEN-Q** only if design is silent — record, don't invent. |

---

## 6. Coverage map (requirement → cases)

| Req | Cases |
|---|---|
| R1 Two gates | GATE-01, GATE-05, FLOW-01 |
| R2 Gate 1 `(18,0.7,12)` | GATE-02, GATE-04, MOVE-01 |
| R3 Gate 2 `(-18,0.7,12)` | GATE-03, GATE-04, MOVE-02 |
| R4 Both accessible | GATE-05, GATE-07, MOVE-02, MOVE-06, MOVE-08 |
| R5 One shared runway | GATE-06, RWY-01 |
| R6 Four flights | FLOW-01…FLOW-05, QUEUE-05, FLOW-09, FLOW-10, FLOW-11 |
| R7 FCFS runway queue | QUEUE-01…QUEUE-10, FLOW-04, FLOW-05, FLOW-11 |
| R8 No simultaneous runway occupancy | RWY-01, RWY-02, RWY-03, RWY-08, QUEUE-01 |
| R9 No gate double-booking | RM-01…RM-08, RWY-05, RWY-06, RWY-07, RWY-09, RWY-10, FLOW-02 |
| R10 Movement cycles complete | MOVE-01…MOVE-08, FLOW-03, FLOW-06, RWY-11, FLOW-10, FLOW-11 |
| R11 M1 intact | REG-01…REG-06 |

---

## 7. How to run tests in Godot 4.8 (instructions for executors)

### 7.1 Existing reservation suite (available today, on `main` and on `m2-gates`)

From the project root, with a Godot 4.8 binary in scope (`godot` below =
your 4.8 editor binary path/name for your OS):

```bash
godot --headless --path . --script tests/test_reservation_manager.gd
echo "exit code: $?"   # 0 = all pass, 1 = at least one check failed
```

Expected healthy output ends with `PASS: <n> checks across 14 cases.`
Record: binary version (`--version`), full stdout/stderr, exit code, branch
+ commit SHA. First run after a fresh checkout may need the project opened
once in the 4.8 editor (or `godot --headless --import`) so resources import.

### 7.2 New M2 automated tests (to be added by Freebuff QA harnesses — not part of this plan task)

Recommended shape, mirroring the existing suite (no new dependencies/plugins
unless owner approves; do not edit production files to make tests pass):

- `tests/test_m2_gates_scene.gd` — `extends SceneTree` probe: load the M2
  scene, assert GATE-01…04, 06, 07 by reading node transforms/curve points.
- `tests/test_m2_flight_flow.gd` — `extends SceneTree` harness: instantiate
  the M2 scene, call the branch's flight-spawn API (freeze its name/signature
  from the branch at inspection), step frames, sample invariants every
  `process_frame`, watchdog timeout, print `PASS/FAIL` summary, `quit(code)`.
- Run pattern (same flags as §7.1), e.g.:
  `godot --headless --path . --script tests/test_m2_flight_flow.gd`
  Capture exit code; a hung harness must be killed by timeout and reported
  as FAIL (stuck flight), never silently passed.
- Harness rules for QA: drive only public APIs/signals; inject faults
  (pre-holds, duplicate requests, big deltas) from the test side only;
  log runway grant order with sequence numbers for QUEUE-04.

### 7.3 M1 regression run

- Manual/headless scene run of the main (M1) scene on the M2 branch
  (REG-01): run the scene, watch for exactly one `M1 complete` after
  5 cycles (~2¼ min at 1×), then stop the process — the M1 scene does not
  quit by itself after completion (aircraft freezes). In headless/CI use an
  external timeout and grep the captured output for the single print and
  for errors. Do not add a quit to production code just for tests without
  owner approval.
- Plus the `git diff` check (REG-02) — runnable anywhere, no engine needed.

### 7.4 Manual checks (editor / device)

- Open in Godot 4.8 editor, run M2 scene (F5/F6 as appropriate for the
  branch's scene layout — record actual layout in the QA report).
- Watch: Gate-2 taxi symmetry, runway waits (queued aircraft visibly wait),
  gate hand-over at `TaxiOut` end, nose-leading travel, no overlaps,
  no visible aircraft stacked at spawn (inactive flights hidden; appear at
  `Landing` start, disappear at `DEPARTED`).
- Android smoke (EDGE-07) when a build exists: logcat clean, scene runs.

---

## 8. Automated vs. manual — summary & entry/exit criteria

### 8.1 Automated (headless Godot 4.8, exit-code gated)

RM-01…RM-08, GATE-01…07, QUEUE-01…10, RWY-01…11, MOVE-01…07,
FLOW-01…11, REG-02…05, EDGE-01…06, EDGE-08.

### 8.2 Manual (human eyes on editor/device)

GATE-08, MOVE-05 (spot-check), MOVE-08, REG-01 (visual confirmation),
REG-06, EDGE-07. Manual observations support but never replace the
automated invariant checks (RWY-01/RWY-08/QUEUE-04).

### 8.3 Entry criteria (before QA execution on `m2-gates` can start)

1. `m2-gates` pushed and fetchable; commit SHA recorded.
2. Branch opens in Godot 4.8 with no load errors; scene layout + spawn API
   + path/node names recorded (freeze harness expectations from actuals).
3. OPEN-Q items in §9 answered or explicitly deferred by owner/Freebuff.
4. RM-01 passes on the branch (manager suite green) before flow tests run.

### 8.4 Exit criteria (M2 QA sign-off)

- All P0 automated cases PASS with recorded output/exit codes on one
  identified commit; no FAIL reproduced; NOT TESTED items = none among P0.
- REG-01/REG-02 PASS (M1 intact). Manual MOVE-08/REG-06 signed off.
- Any waived case has a written owner decision in the QA report.

### 8.5 Environment limitation for this plan (honest status)

The sandbox used to *prepare* this plan has no Godot binary and cannot
download one (GitHub release assets are outside its egress allow-list), so
**no test in this plan was executed during preparation** — including RM-01,
whose suite already exists. Preparation evidence was: full reads, git diffs,
and `gdparse` parse checks (§2). First execution must happen where Godot
4.8 is installed.

---

## 9. Open questions for Freebuff / owner (Freebuff attention items)

1. **Q1 FCFS — RESOLVED for runway (override 2, 2026-12-29):** waiting
   runway requests are served strictly first-come-first-served across
   arrivals and departures; no priority class (QUEUE-02/03/04 are firm).
   Remaining sub-question **Q1b**: is gate-waiting also FCFS when a gate
   frees (QUEUE-08)? — plan asserts FCFS unless owner specifies otherwise.
   Either way an explicit ordered runway queue is needed; retry-on-signal
   alone will fail QUEUE-03.
2. **Q2 Clear point:** Confirm `RunwayExit` clear points `(8,0.7,12)` /
   `(-8,0.7,12)` (architecture proposal) — tests RWY-02/MOVE-01/02 freeze
   to the branch's actual values once inspected.
3. **Q3 State names & gate mapping:** `ARCHITECTURE.md` names vs M1 names
   (architecture §8.1), and confirm index 0→Gate 1 `(18,…)` / 1→Gate 2
   `(-18,…)` (GATE-04).
4. **Q4 Scene layout & spawn API:** New scene (`AirportM2.tscn`?) or mode
   inside `Airport.tscn`; what are the node/path names per gate and the
   flight-spawn call QA harnesses should drive? Also confirm "four flights"
   means 4 concurrent flight objects (FLOW interpretation, §5.6).
5. **Q5 Turnaround values:** Per-gate `turnaround_seconds` in M2 (5.0 s
   placeholder?) and where configured (code constant vs data) — MOVE-03.
6. **Q6 Duplicate spawn:** Behaviour when spawning an existing flight ID
   (FLOW-07) — reject, replace, or undefined?
7. **Q7 Departed cleanup (method only):** hide-flag vs remove-node after
   `DEPARTED` — either is acceptable; MOVE-07/FLOW-10 assert the observable
   hidden-at-`DEPARTED` result regardless of method.
8. **Q8 Manager constructor edge:** Agreed behaviour for `gate_count < 1`
   (RM-07).
9. **Q9 Priority on simultaneous grants:** Tie-break rule when two flights
   become eligible same frame (QUEUE-09) — enqueue-sequence is the tested
   default.

**Known risks to watch during implementation review (STATIC REVIEW):**
implementing FCFS as retry-on-signal without an explicit FIFO queue
(QUEUE-03), setting `DEPARTED` at `TaxiOut` instead of after `Takeoff`
(RWY-11), showing not-yet-active flights stacked at spawn (FLOW-09/10),
deadlock when both gates are full (FLOW-11), freeing the runway at touchdown instead
of `RunwayExit` end (RWY-02), freeing the gate with `release_all` during
`TaxiOut` which would also drop the runway (RWY-03/RWY-05 combo — use
`release_gate` only), and M1/M2 double-driving one aircraft (REG-04).

---

## 10. Defect report template (for QA execution phase)

```
ID / title; branch + commit SHA; Godot 4.8 binary version + OS/device;
case ID(s); type (Auto/Manual); steps to reproduce; expected; actual;
log excerpt + exit code (auto) or timestamps/clip description (manual);
flight/runway grant-order log if queue-related; severity (S1 blocker:
crash/deadlock/double-booking/runway clash; S2 major: wrong timing/order/
stuck flight; S3 minor: visual/cosmetic); suggested owner (Freebuff).
```

*End of plan. Implementation inspection of `m2-gates` is pending its
availability; update §2/§3 with a STATIC REVIEW pass and then execute §5
in order RM → GATE → QUEUE/RWY → MOVE → FLOW → REG → EDGE.*
