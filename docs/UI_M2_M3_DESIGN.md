# Airport Empire — UI Design Specification (M2 + M3)

> **Status:** Design-only specification + mockups. **No Godot UI, scene, script,
> or gameplay is implemented by this task.** Builders implement these panels in
> separate HUD scenes; simulation rules stay in the simulation layer
> (`ARCHITECTURE.md` §4).
>
> **Companion files:** `docs/ART_DIRECTION.md` (palette/type/style tokens),
> `assets/design/ui_m2_mockup.svg`, `assets/design/ui_m3_mockup.svg`.
> **Base inspected:** `origin/main` `db5adaa`, incl. `docs/M2_ARCHITECTURE.md`
> (M2 states, runway/gate hold rules, real `ReservationManager` API) and
> `scripts/simulation/reservation_manager.gd`.

---

## 0. Scope reconciliation — read this first

`M2_ARCHITECTURE.md` is explicit: **M2 simulation ships headless-first — multiple
aircraft, 2 gates, 1 shared runway, FCFS runway queue, 4 test flights, no money,
no gate unlocking, no save, and “no UI button in M2” (§3.7)**. M3 then adds
money, gate unlocking, HUD touch buttons, and save/load (§7 roadmap).

The mockups/spec below therefore mean:

- **M2 UI = the operations presentation layer designed alongside M2** (requests,
  assignment, statuses, queue). It *displays* simulation state and sends player
  commands; it owns no rules. If M2 ships before any HUD code, this spec is the
  approved target for the presentation pass — it does not pull M3 economy into M2.
- **M3 UI = the economy layer on the same HUD** (balance, income/expense,
  history, Gate 2 unlock, confirmation). Gate locking lives in the **progression
  layer**, checked *before* the manager is asked for a gate — the
  `ReservationManager` itself has no locked concept (`M2_ARCHITECTURE.md` §1.2/§7).
- In M2 (simulation view) **both gates exist and are usable**; there is no locked
  gate. In the M3 player-progression view, Gate 2 at `(-18, 0.7, 12)` starts
  locked and is unlocked once with money. **There is never a Gate 3.**

### Locked facts used throughout

| Fact | Value |
| --- | --- |
| Gate 1 | **EAST (+X)** — `(18, 0.7, 12)`, manager gate index `0` |
| Gate 2 | **WEST (−X)** — `(-18, 0.7, 12)`, manager gate index `1` |
| Runway | One **shared** runway `X ∈ [-6,6], Z ∈ [-35,35]`; shared `Landing` (approach from −Z, ends `(0,0.7,12)`) and `Takeoff` (toward +Z); **+Z nearest camera** |
| Flight states (UI chips) | `REQUESTED → GATE_ASSIGNED → LANDING → TAXIING → AT_GATE → TURNAROUND → READY_TO_DEPART → DEPARTED` (`M2_ARCHITECTURE.md` §3.4 — still needs owner approval vs. M1 names, §8 Q1) |
| Runway hold | Arrival: start of `Landing` → end of `RunwayExit`. Departure: start of `TaxiOut` → end of `Takeoff`. Free during `AT_GATE`/`TURNAROUND` |
| Gate release | Once, when departing aircraft finishes `TaxiOut` and is on the runway (before `Takeoff`) |
| Names in mockups | Fictional only: `SK318/V200 Lark`, `NV042/K90 Kestrel`, `OR771/M410 Merlin`, `TL204/V200 Lark` |

### 0.1 Reference translation — patterns borrowed, patterns deliberately not adopted

External tycoon references (studied 2026-12-29) were used for common visual
language only. No other game's branding, logos, airline/aircraft names, or
exact interface layouts are copied.

| Reference pattern | Airport Empire application | Explicitly not adopted |
| --- | --- | --- |
| Top resource bar, big numerals (idle-tycoon HUD) | Persistent top bar: runway pill centre; money pill right in M3 (§2, §4.1) | Premium-currency/gacha currencies, idle per-second counters, shop/ads buttons |
| Chunky rounded-square icon buttons, bottom corners | 56 px corner buttons (Flights/Finance left, Airport/Gates right) + chunky primary buttons (§2, §5) | Video/rewarded-ad buttons, “power-up” boosters, support/chat widgets |
| Daily income/expense ribbons (inn-management strip) | Finance session income/expense cards + toasts in M3 (`+$` green / `−$` red) (§4.2–4.3) | Staff wages, room occupancy simulation (out of scope, `ARCHITECTURE.md` §2) |
| Management “data” panel: tabs, coloured bars, list rows + one green action (inn panel) | Finance/history panel with category strips and uniform transaction rows; gate list rows with one primary action each (§3.5, §4.3) | Room/personnel management tabs — no equivalent systems in M2/M3 scope |
| Saturated isometric airport map (green field, cyan-roof terminal, tower) | Target environment palette in `ART_DIRECTION.md` §3.5; mockup fields updated to match (proposal for scene owner) | Extra terminals/gates/runways shown in references — Airport Empire stays at **2 gates, 1 runway** |
| Flight schedule grid + flight-details panel (schedule screen) | Details pattern only: selected-flight panel with aircraft glyph, type, state blocks, prominent gate (§3.2–3.5) | The dense weekly timetable as a mobile HUD (too dense for phones; possible future wide-screen/M4 view), real airline codes, real aircraft types (e.g. A321), real airport codes |

---

## 1. Canvas, safe areas, responsive behaviour

| Property | Specification |
| --- | --- |
| Reference layout | **1280 × 720 logical px, 16:9, landscape only** (matches both SVG mockups, `viewBox="0 0 1280 720"`) |
| Godot stretch | Existing `canvas_items` + `aspect=expand` (`project.godot`): UI anchors to screen edges; taller phones (18:9/20:9) reveal **more 3D field**, panels do not stretch or relocate |
| Safe area | Minimum inset **16 px** from every edge; respect device cutouts/notch via window safe-area insets at implementation. Panels in §2 already sit inside 16 px |
| World visibility | With all panels open, the runway centreline, both pads, and the landing approach (−Z, far end) remain visible. This drove panel widths in §2 — do not widen panels without re-checking |
| Text floor | 13 px captions, 15 px body, 19 px+ titles at reference size (see `ART_DIRECTION.md` §6) |
| Touch targets | **Primary actions 56 px min height** (64 px preferred); gate-choice cards full-width ≥56 px; icon buttons ≥48 px; 12 px minimum gaps between tappables. No hover-only flows |
| PC parity | Same layout with mouse; optional keys (design intent): `Enter` = confirm primary, `Esc` = cancel/close modal, `Tab` cycles cards. Keyboard is an enhancement — touch remains the baseline design |

**Panel positions (1280×720 reference — implement exactly these anchors):**

| Panel | X | Y | W | H | Notes |
| --- | --- | --- | --- | --- | --- |
| Top bar | 16 | 12 | 1248 | 64 | Full-width operations/economy bar |
| Left panel (requests / finance+history) | 16 | 88 | 348 | 552 | As drawn in both mockups; scrolls internally if content exceeds height |
| Right panel (assignment / unlock) | 916 | 88 | 348 | 552 (M2 assignment) / 380 + toasts (M3, see below) | Mirrors left panel framing; gate cards inside state EAST/WEST |
| Bottom strip (runway queue / actions) | 380 | 648 | 520 | 56 | Centred between panels, below the gate row; never overlaps pads |
| Toast stack (M3 only) | 916 | 484 | 348 | auto (2 × 64 + 12 gap in mockup) | Docks **below** the unlock panel in the right column so toasts never cover Gate 2's pad/world chip (§4.2) |
| Purchase modal (M3 only) | 428 | 132 | 424 | 324 | Centre, over a dimmed field; clear of both pads (pads start Y=492) |
| Corner buttons (both mockups) | 16 and 1208 | 648 | 56×56 each | 56 | Below side panels; left badge = new requests (M2) (§2 item 4) |

Panel internals use 16 px padding, 12 px gaps, 14 px radius (`ART_DIRECTION.md` §8).

---

## 2. Shared HUD chrome (both mockups)

1. **Top bar** (`--ui-panel`, 64 px): left = game title + milestone tag
   (`AIRPORT EMPIRE · M2 OPERATIONS` / `· M3 ECONOMY`); centre = **runway pill**
   (see §3.6); right = pause + settings icon buttons (system actions only —
   no gameplay hides behind them).
2. **World labels:** slate chips anchored over Gate 1 pad (east/right), Gate 2
   pad (west/left), and the runway. Each chip: gate number + side + status word
   + flight code if any. Tapping a world chip selects the same gate/flight as
   tapping its panel card (single selection state).
3. **Bottom strip:** context summary — runway queue in M2 (§3.7); gate/save
   status in M3 (§4.7).
4. **Corner buttons (chunky, thumb-reachable):** 56×56 px rounded squares in
   the bottom corners, below the side panels — left = Flights (M2, badge =
   new-request count) / Finance (M3), right = Airport/Gates overview
   (re-centres selection on the gate cards; display/focus only, no simulation
   effect). Styled per `ART_DIRECTION.md` §8; they duplicate panel entry
   points, never hide unique gameplay behind them.
5. **Selection model:** one *selected flight* and one *selected gate* at a time.
   Selecting a flight enables its gate cards; selecting a **free** gate enables
   Confirm. Invalid selections are impossible by construction (disabled cards
   state why) — and if the simulation still rejects (race), the UI shows the
   reason and leaves state unchanged (`ARCHITECTURE.md` §7).

---

## 3. M2 UI specification (operations — no money anywhere)

Mockup: `assets/design/ui_m2_mockup.svg`. **Frozen moment** (internally consistent):

- `OR771` (M410 Merlin) is **DEPARTED in progress** — finished `TaxiOut`, on the
  runway taking off toward +Z, **holding the shared runway**. Its gate has
  already been released.
- `SK318` (V200 Lark) sits at **Gate 1 EAST**, turnaround finished →
  **READY_TO_DEPART**, waiting for the runway. Runway queue **#1 (FCFS)**.
- `NV042` (K90 Kestrel) is a new **REQUESTED** flight, selected in the left panel.
- `TL204` (V200 Lark) is a second **REQUESTED** flight waiting unselected.
- **Gate 2 WEST is FREE** (just released by OR771) → assignable to `NV042`.
  On Confirm, `NV042` becomes `GATE_ASSIGNED` with Gate 2, then joins the runway
  queue at **#2** behind `SK318` and waits for `runway_released`.

### 3.1 Flight request notifications (left panel)

- Header: `FLIGHT REQUESTS` + count chip (`2 NEW`). New requests animate in
  (fade/slide ≤200 ms) and pulse the **Requests** count — no modal interrupts play.
- A request affects the simulation only when the player assigns a gate
  (Accept) or declines it (Reject, §3.4). Until then the flight is `REQUESTED`
  and holds nothing.

### 3.2 Aircraft identification (every surface, same format)

`[glyph] CODE — Type Name` e.g. `NV042 — K90 Kestrel`, plus livery dot in the
airline accent colour (`ART_DIRECTION.md` §3.3). The same string appears on:
request card, assignment panel, world label (once airborne/parked), runway pill
(once holding the runway), and queue strip. Simulation ID is the `StringName`
`&"NV042"`; the space/format is display-only. Following the flight-details
panel pattern (§0.1), the assignment panel’s selected-flight summary also
shows the aircraft glyph, fictional type name, and a fictional route
(e.g. `NOR → SKP`, invented airport codes — never real ones) beside the state
chip; the assigned gate, once chosen, is the most prominent text in the panel.

### 3.3 Aircraft status (chip wording = simulation state, §0)

| Chip | Meaning shown to player | Runway held? | Gate held? |
| --- | --- | --- | --- |
| `REQUESTED` (amber) | Waiting for your gate decision | No | No |
| `GATE_ASSIGNED` (blue) | Gate reserved; waiting for runway (FCFS) | Not yet | Yes |
| `LANDING` (blue) | On approach/rollout from −Z toward +Z | **Yes** | Yes |
| `TAXIING` (blue) | `RunwayExit`+`TaxiIn` to gate; subtitle shows `ON RUNWAY — EXITING` until clear, then `RUNWAY CLEAR` | Until `RunwayExit` ends | Yes |
| `AT_GATE` | Parked at stand (brief) | No | Yes |
| `TURNAROUND` (amber) | Servicing timer running, progress bar + `mm:ss` | No | Yes |
| `READY_TO_DEPART` (amber) | Turnaround done; waiting for runway (FCFS) | Not yet | Yes |
| `DEPARTED` (grey/green) | `TaxiOut`+`Takeoff` in progress | **Yes** | Until `TaxiOut` ends, then released |

M1’s movement state names (`PARKING`, `TAXI_OUT`, …) are **not** shown to the
player; if the owner keeps M1 names internally (§0, open Q1), the presentation
layer maps them to the chips above in one place.

### 3.4 Flight acceptance / rejection

- **Accept = Assign:** tap `ASSIGN GATE ▸` on a request card → right panel enters
  assignment mode for that flight (§3.5) → tap a **FREE** gate card → `CONFIRM
  ASSIGN` (56–64 px, `--primary`) calls the simulation (`reserve_gate` with the
  chosen index; index `0` = Gate 1 EAST, `1` = Gate 2 WEST, `AUTO_GATE` only if
  a future “auto” button is approved — not in this mockup).
- **Reject:** `REJECT` (text/danger button) on the card or in assignment mode
  declines the request; the card dismisses with a brief “Declined” state.
  Rejection is *state-safe*: if the simulation has already moved the flight on,
  the button is disabled with reason `NO LONGER REQUESTED` rather than erroring.
- **Rejected-by-simulation feedback:** any non-`OK` result maps via
  `ReservationManager.result_to_string()` (§3.8) to a plain-language line under
  the gate cards, e.g. `NO_FREE_GATE → “No gate is free right now.”`,
  `GATE_OCCUPIED → “Gate 1 is occupied by SK318.”`, `RUNWAY_OCCUPIED` is **not**
  an assignment error (flight simply queues, §3.7).

### 3.5 Gate assignment panel (right panel) — Gate 1/Gate 2 availability

Header: `ASSIGN GATE — NV042`. Body: selected-flight summary, then two full-width
gate cards (≥64 px tall), **always in this order and wording**:

| Card | Position text | Enabled when | Shows when disabled |
| --- | --- | --- | --- |
| **Gate 1 · EAST** | `Stand (18, 12) · +X` | Free (+ unlocked in M3) | `OCCUPIED — SK318 · TURNAROUND` / `RESERVED — NV042 · LANDING` |
| **Gate 2 · WEST** | `Stand (-18, 12) · −X` | Free (+ unlocked in M3) | `OCCUPIED/RESERVED — <code>`; in M3 pre-unlock: `LOCKED — $800` (§4.4) |

- Selected free gate: `--stand` yellow border + `--ui-panel-2` fill + checkmark.
- `CONFIRM ASSIGN` disabled until a free gate is tapped; caption under it names
  the consequence: `NV042 → Gate 2 · WEST, then waits for the runway (queue #2)`.
- Also tappable in-world: tapping the glowing Gate 2 pad/world chip selects the
  same card. Tapping an occupied pad shakes nothing and errors nothing — it
  highlights that pad’s card text (`OCCUPIED — …`) as the explanation.

### 3.6 Runway availability (top-bar pill + world label)

One pill, three truthful states only:

- **FREE** (green): `RUNWAY · FREE — NEXT: SK318 (#1)` when a queue exists, else
  `RUNWAY · FREE`.
- **HELD — LANDING** (blue): `RUNWAY · HELD — NV042 · LANDING`.
- **HELD — DEPARTING** (blue): `RUNWAY · HELD — OR771 · DEPARTED` ← mockup state.
  Subtitle word distinguishes arrival vs. departure because the hold windows
  differ (§0). The pill never claims “free” while any flight is between
  `Landing` start→`RunwayExit` end or `TaxiOut` start→`Takeoff` end.

### 3.7 Runway queue information (FCFS — bottom strip)

- Format: `RUNWAY QUEUE · FCFS — #1 SK318 READY_TO_DEPART · #2 NV042 GATE_ASSIGNED`
  (`#2` appears **after** Confirm Assign, per the frozen moment). Empty state:
  `RUNWAY QUEUE · EMPTY`.
- **FCFS rule (design contract):** flights join the runway queue in the order
  they become ready (`GATE_ASSIGNED` arrivals and `READY_TO_DEPART` departures
  share **one** queue for the one runway). The flight manager retries
  `reserve_runway` on `runway_released`; the UI only displays queue order — it
  never reorders it. This matches `M2_ARCHITECTURE.md` §3.6–3.7 (manager itself
  has no queue; ordering is the flight manager’s).
- A queued flight’s card shows `QUEUED #n` and its gate stays reserved while it
  waits; a `READY_TO_DEPART` flight **does not move** until it holds the runway
  (card subtitle: `WAITING FOR RUNWAY — STAYS AT GATE`).

### 3.8 Simulation binding (design intent for the implementer)

```text
UI buttons ──commands──▶ Flight manager ──▶ ReservationManager (RefCounted, 2 gates, 1 runway)
                              ▲  signals: gate_reserved / gate_released /
                              │           runway_reserved / runway_released /
                              │           reservation_rejected(kind, index, aircraft_id, reason)
UI panels ◀──read-only state── Flight manager (flight_id -> state, gate index, queue order)
```

- Gate indices: `0` = Gate 1 EAST `(18,0.7,12)`, `1` = Gate 2 WEST `(-18,0.7,12)`.
- `Result` → UI line mapping: `OK` proceed; `NO_FREE_GATE` “No gate is free right
  now.”; `GATE_OCCUPIED` “That gate is taken.”; `AIRCRAFT_HAS_GATE` “Already has
  a gate.”; `RUNWAY_OCCUPIED` → queue message (not an error); others logged +
  generic “Couldn’t do that — nothing changed.” **A rejected call changes no
  state** (manager guarantee) and the UI must say so.

### 3.9 M2 empty / busy edge states

- **No requests:** left panel shows one calm empty card: `No flight requests —
  new flights appear here.` Top pill/queue still live.
- **Both gates busy:** assignment cards both disabled with reasons; Confirm
  hidden/disabled; requests remain rejectable. No auto-assign surprise.
- **Runway busy for a long hold:** queued cards keep counting state; pill stays
  `HELD …`. No countdown is faked for runway-free time (there is no such timer
  in the simulation).

---

## 4. M3 UI specification (economy — same HUD, money layer added)

Mockup: `assets/design/ui_m3_mockup.svg`. **Frozen moment:**

- Player is mid-session at the **one unlocked gate (Gate 1 EAST)**.
  `NV042` is in `TURNAROUND` there (runway correctly **FREE** during turnaround).
- Opening balance for the session **$710**; three completed Gate 1 flights and
  four turnaround fees are in the ledger (§4.3); current balance **$1,150**.
- The **Gate 2 unlock confirmation** for the existing WEST stand
  `(-18, 0.7, 12)` is open (cost placeholder **$800** → balance after **$350**).
  Gate 2’s pad shows `LOCKED` until confirmed — then it becomes a normal FREE
  gate. No other gate is offered or implied.

> All `$` values in M3 are **illustrative placeholders** to be replaced by
> data-resource balancing (`ARCHITECTURE.md` §8). “Award/deduct exactly once”
> is a hard rule (§4.6), the amounts are not.

### 4.1 Player money balance (top bar)

- Right-side pill, `--gold` coin glyph + tabular numerals: `$1,150`.
- On change: one floating delta (`▲ +$180` success / `▼ $25` danger) beside the
  pill for ~900 ms, then the pill settles. The pill is **display-only** in M3;
  the progression/economy layer owns the balance (presentation never calculates
  money — `ARCHITECTURE.md` §4).
- Balance also repeated inside Finance (§4.3) and the unlock dialog (§4.4);
  all three read the same value.

### 4.2 Income / expense notifications (toasts)

- Dock: small stack at the **bottom of the right column** (under the unlock
  panel area) so toasts never cover Gate 2’s pad or its world chip.
- Income toast (green left rule): `+$180 · SK318 completed — Gate 1`.
  Expense toast (red/amber left rule): `−$25 · NV042 turnaround fee`.
- Auto-dismiss after ~3.5 s; tapping a toast jumps to its history row (§4.3).
  Toasts announce *completed* ledger events only — never predicted rewards.

### 4.3 Financial overview + transaction history (left panel)

Top block — **FINANCE**:

| Row | Mockup value | Source rule |
| --- | --- | --- |
| Balance | `$1,150` | Spendable balance (progression layer) |
| Session income | `+$540` | Sum of flight rewards (credited once per completed flight) |
| Session expenses | `−$100` | Sum of turnaround fees (placeholder) |
| Flights completed | `3` | Counter (also saved, §4.5) |
| Gate 2 progress | bar `$1,150 / $800 — affordable ✓` | Balance vs. unlock cost; bar fills gold, turns green at ≥ cost |

Ledger arithmetic in the mockup (must stay consistent in implementation tests):
`$710` opening `+ $200 (OR771) − $25 + $160 (TL204) − $25 + $180 (SK318) − $25
− $25 (NV042, in progress) = $1,150`. Income `200+160+180 = $540`; expenses
`4 × $25 = $100`.

Bottom block — **TRANSACTION HISTORY** (newest first, scrollable, row ≥48 px):
`time/session marker · description (flight code + event) · signed amount`.
Row kinds: `Flight reward +$…`, `Turnaround fee −$25`, `Gate 2 unlock −$800`.
History is append-only in-session; persisted save stores balance/unlocked
gates/counters (`ARCHITECTURE.md` §9), history depth in save is an M3
implementation decision (§6).

### 4.4 Gate unlocking interface (right panel)

- Card: `GATE 2 · WEST — Stand (-18, 12)`, state `LOCKED`, cost `$800`
  (placeholder), and the payoff line: `Unlocks the second stand — both gates
  then usable, one shared runway.` (No capacity numbers invented beyond that.)
- Primary button: `UNLOCK GATE 2 ▸` (56 px). **Disabled with reason** when
  `balance < cost`: caption `Need $X more — complete flights to earn.`; the
  button never allows a negative balance (`ARCHITECTURE.md` §8).
- Lock ownership: progression layer’s `is_unlocked` for Gate 2. The
  `ReservationManager` is only asked for gate index `1` after unlock; before
  unlock, Gate 2 cards/labels show `LOCKED` and assignment to index `1` is
  blocked in the UI **and** re-checked in the progression layer.

### 4.5 Purchase confirmation (centre modal over dimmed airport)

Opened by `UNLOCK GATE 2 ▸`. Contents (mockup wording):

```text
Unlock Gate 2?
Gate 2 · WEST — Stand (-18, 12) becomes usable. One shared runway (unchanged).
Cost:            −$800
Balance:         $1,150  →  $350
[ Cancel ]            [ Unlock −$800 ▸ ]
```

- **Cancel** (also `Esc`/tap-outside): closes, nothing deducted, Gate 2 stays locked.
- **Unlock** (also `Enter`): deduct **exactly once**, set Gate 2 unlocked,
  append `Gate 2 unlock −$800` to history, toast `Gate 2 unlocked ✓`, pad/chip
  flips `LOCKED → FREE`, modal closes to a brief success check state.
  Double-tap safety: button disables on first press while the purchase applies.
- **Insufficient-funds variant:** cost row turns danger, Unlock disabled,
  caption `Not enough money — need $800, balance $350.` (values from state).
- **Rejected-by-simulation variant:** if the purchase call is refused, modal
  stays open with `Purchase rejected — nothing was charged.` No partial states.

### 4.6 Economy rules the UI must not violate

| Rule | UI consequence |
| --- | --- |
| Reward awarded **once**, at flight completion (`DEPARTED` finished) | Toast/history row appears once, only then; replays/retries never re-toast |
| Purchase deducted **exactly once**, never negative | Confirm disables on press; insufficient state blocks the button |
| Locked/occupied gate cannot be assigned | Gate 2 card disabled pre-unlock; occupied cards disabled with holder named |
| Invalid action leaves simulation valid | Every rejection shows a reason line; model state unchanged |
| Values are placeholders in data | Mockups label `$800`/`+$120–200`/`−$25` as illustrative in captions (§6) |

### 4.7 Save/transient indicators (M3)

- Bottom strip right: `✓ SAVED · LOAD READY` chip (as drawn in
  `ui_m3_mockup.svg`) after each money/unlock change
  (save = money, unlocked gates, counters, version — `ARCHITECTURE.md` §9).
  The `LOAD READY` half means the persisted state is the state the next load
  will restore; no separate load button is designed. Transient flight
  positions are **not** promised as saved in this design.
- Load failure is out of mockup scope; design intent: start-new-game safely
  with a one-line notice, never a crash or negative balance.

---

## 5. Component & state matrix (shared)

| Component | States | Interactive? |
| --- | --- | --- |
| Flight request card | `REQUESTED` (selected/unselected), `QUEUED #n`, active (landing/taxi/turnaround/departing), declined (brief), done (dismissed) | Card tap selects; Assign/Reject per §3.4 |
| Gate card | `FREE`, `FREE+SELECTED`, `OCCUPIED — code`, `RESERVED — code · state`, `LOCKED` (M3), `LOCKED+INSUFFICIENT` (M3) | Only `FREE*` tappable |
| Runway pill | `FREE`, `FREE — NEXT: code`, `HELD — code · LANDING`, `HELD — code · DEPARTED` | Display only |
| Queue strip | `EMPTY`, `#1…#n` in FCFS order with state words | Display only |
| Money pill (M3) | Settled, `+delta`, `−delta` transient | Display only |
| Toast (M3) | Income, expense, unlock-success, saved | Tap → history row (income/expense) |
| Modal (M3) | Affordable, insufficient, applying (disabled), rejected, success | Cancel/Confirm per §4.5 |
| Buttons | Primary, secondary, danger-text, disabled-with-reason | Min heights §1 |

Colour is always backed by a word/glyph (`ART_DIRECTION.md` §3.4, §7).

---

## 6. Mockup guide & internal-consistency checks

### `assets/design/ui_m2_mockup.svg` — “M2 Operations”

Landscape 1280×720 scene: top-down airport (runway centre, landing approach
from far/−Z at top, takeoff roll toward near/+Z at bottom), **Gate 1 EAST pad
on the right with SK318 parked**, **Gate 2 WEST pad on the left glowing FREE**,
OR771 aircraft on the runway centreline pointing down-screen (+Z). Panels:
requests (left, NV042 selected + TL204 waiting), assignment (right, Gate 2
FREE selected, Gate 1 OCCUPIED disabled), runway pill `HELD — OR771`, queue
strip `#1 SK318`. Chunky corner buttons sit below the panels (left = Flights, badge `2`).
No money text anywhere. Check against §3 before editing.

### `assets/design/ui_m3_mockup.svg` — “M3 Economy”

Same airport framing/palette. **Gate 1 EAST occupied by NV042 in TURNAROUND**,
**Gate 2 WEST pad locked** (grey + lock chip), runway **FREE**. Left panel:
finance block + transaction history with the §4.3 arithmetic ($710 → $1,150).
Right: Gate 2 unlock card + income/expense toasts. Centre: purchase
confirmation modal ($1,150 → $350). Top bar carries the `$1,150` balance pill;
bottom strip carries the `✓ SAVED · LOAD READY` status chip (§4.7).
Mockup fields in both SVGs show the **target** green/cyan environment
(`ART_DIRECTION.md` §3.5, scene-owner proposal); the shipped M1 scene ground
is still grey `#A0A0A0` until that material change is applied.

### Mandatory checks (run before any mockup revision is accepted)

- [x] Gate 1 at **X = +18 (east/right)** and Gate 2 at **X = −18 (west/left)** in
  both SVGs, docs, and every label; `(18,12)` / `(-18,12)` written on gate cards.
- [x] Both gates reachable from `(0,0.7,12)`; taxiways on both sides at `Z = 12`.
- [x] Exactly **one shared runway**; `Landing` shared from −Z; `Takeoff` toward +Z; +Z nearest camera.
- [x] No Gate 3, no second runway/landing path, no real airline/aircraft names, no money in M2 mockup.
- [x] M3 ledger adds up ($710 + $540 − $100 = $1,150; $1,150 − $800 = $350); Gate 2 unlock is the only purchase.
- [x] M3 mockup shows money, gate unlock, and save/load status (`✓ SAVED · LOAD READY`, §4.7); both gates share the single `Landing` path ending at `(0,0.7,12)`.
- [x] Runway claims match hold rules in the frozen moment of each mockup (§3, §4).
- [x] No production file (`project.godot`, `.tscn`, `.gd`) modified by this design task.

---

## 7. Implementation notes (for the builder — not done here)

1. **Separate HUD scenes** (e.g. `res://scenes/ui/…` per `ARCHITECTURE.md` §5)
   owned by the presentation layer; **only Freebuff edits `Airport.tscn`** for
   M2 integration. HUD scripts read state + emit commands (signals/method calls
   with `StringName`/`int` payloads, §3.8) — no economy/queue math in UI scripts.
2. Centralise §3.2/§3.3 tokens from `ART_DIRECTION.md` as theme constants
   (`StyleBoxFlat` panels/buttons); status-chip word mapping lives in **one**
   presentation table (§3.3).
3. Test on Android hardware for target size/readability over `--sky`, and verify
   camera framing with both pads + all panels open (`ART_DIRECTION.md` §9).
4. Headless-test the command mapping: each `Result` code → the §3.8 UI line;
   purchase once-only/insufficient paths (§4.5–4.6). Do not claim Godot-tested
   until actually run in Godot 4.8 (`ARCHITECTURE.md` §11).

---

## 8. decisions still needed (from `M2_ARCHITECTURE.md` §8 + balancing)

1. **State-name set:** `ARCHITECTURE.md` names (§3.3 chips above) vs. M1 names —
   one set, owner-approved, before UI binding is coded.
2. **`RunwayExit` split** approval (clear point `X = ±8` proposal) — the
   `TAXIING` subtitle (`ON RUNWAY — EXITING` → `RUNWAY CLEAR`) depends on it.
3. **Real balancing values** in data resources: rewards, turnaround fee, Gate 2
   cost. Mockup figures are placeholders.
4. **Font asset:** ship system/default bold (no new asset) or add a licensed
   open sans with recorded source/licence (§12 of `ARCHITECTURE.md`).
5. **Save scope for history:** balance/gates/counters are required; how much
   transaction history persists is an M3 implementation decision.

*Design-only deliverable. No scenes, scripts, or project settings were changed.*
