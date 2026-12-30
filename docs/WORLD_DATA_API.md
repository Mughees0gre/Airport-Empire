# World Data & Expansion — API, Contract and Integration Guide

**Author:** Arena AI 3 (world data and expansion systems)
**Status:** standalone prototype, **not wired into any scene**
**Branch:** `arena/e6694a68-airport-empire` (session branch; see §12)
**Engine:** Godot 4.8, GDScript, no renderer dependencies

---

## 1. What this is

The data layer the expanding airport stands on: one airport state object for the
HUD, one land parcel model, and one purchase contract that a future economy
service can answer.

```
scripts/world/
  airport_state.gd      AirportState (Resource)  everything the HUD shows
  gate_state.gd         GateState (Resource)     one gate plate
  runway_state.gd       RunwayState (Resource)   one runway plate
  land_parcel.gd        LandParcel (Resource)    one piece of land
  land_registry.gd      LandRegistry (RefCounted) parcels + purchase contract
  airport_world.gd      AirportWorld (RefCounted)  state + registry, kept in step
  placeholder_economy.gd PlaceholderEconomy      demo/test stand-in, never shipped
  sample_airport.gd     SampleAirport            builds the sample world
  hud_formatter.gd      HudFormatter             read-only display strings
  airport_state_store.gd AirportStateStore        save/load the mirror to user://
  expansion_rules.gd    ExpansionRules           owned land -> areas and gates
  build_catalogue.gd    BuildCatalogue           the price list and requirements
  flight_schedule.gd    FlightSchedule           a day of flights, gates and pax
  terminal_capacity.gd  TerminalCapacity         seats vs. peak demand
  world_demo.gd         runnable walkthrough
data/world/
  airport_layout.gd     the sample values, as plain data
  build_items.gd        the build catalogue rows
  flight_schedule.gd    the day's flights
tests/
  test_world_data.gd    33-case headless suite
docs/
  WORLD_DATA_API.md     this file
```

**Nothing existing was modified.** `project.godot`, `Airport.tscn`,
`AirportM2.tscn`, `scripts/m2/`, `scripts/simulation/`, `ARCHITECTURE.md` and
the other agents' scripts are untouched. There is no new flight simulation and
no second coin balance — see §7.

Colours, architecture and environment come from the official reference only: a
white-and-glass terminal with a control tower, apron gates, a grey/blue apron
and green land parcels marked with unlock prices. The sample data mirrors the
unlock prices from that reference (5,000 / 7,500 / 10,000 / 12,000 credits).

### Sample layout (all placeholders)

World axes for every agent: **1 unit = 1 metre, terminal near the origin,
airside is +Z, landside is -Z, runway along X at z ≈ +92.**

| Parcel | Centre (x, z) | Footprint | Price | State |
|---|---|---|---|---|
| `core_terminal` | (0, 0) | 700 × 300 | 0 | owned |
| `nw_apron` | (-620, 60) | 240 × 180 | 5,000 | owned |
| `ne_cargo` | (620, 60) | 240 × 180 | 7,500 | available |
| `west_fuel` | (-620, -200) | 240 × 180 | 3,200 | available |
| `north_strip` | (0, 340) | 700 × 160 | 15,000 | available |
| `sw_commercial` | (-200, -330) | 300 × 200 | 12,000 | locked |
| `se_parking` | (200, -330) | 300 × 200 | 10,000 | locked |

The core parcel contains the whole first target section: `terminal` at
(0, -25) 240 × 80, `apron` at (0, 43) 320 × 46 and `runway_09_27` at (0, 92)
620 × 44. The runway is on the airside inside the core parcel — it does **not**
fall in the gap between the core and the landside parcels, which start at
z = -230. No two footprints overlap; the suite asserts containment, the runway
position and pairwise separation.

The first airport is the hero slice: **six gates, two of them working.** Gates 0
and 1 are `OCCUPIED` by flights `FL001` and `FL002`; gates 2-5 are `LOCKED`
until the player expands. "Working" here means "not locked" — a working gate can
still be free, occupied, reserved or in maintenance, so
`working_gate_count()` and `occupied_gate_count()` are different questions.
`AirportState.gate_summary()` reports the split and the suite asserts 2 of 6.

---

## 2. Quick start

```gdscript
var world = SampleAirport.build_world()          # state + registry + parcels

print(world.state.airport_name)                  # International Airport
print(world.state.balance)                       # 24500
print(world.registry.parcel_count())             # 7
print(world.state.gate_summary())
# {total: 6, working: 2, free: 0, occupied: 2, locked: 4}

# labels, already formatted - no hand-rolled number formatting in the UI
print(HudFormatter.money_values(world.state))
# {balance: "24,500", balance_label: "24,500 credits", net: "+24,500", ...}
print(HudFormatter.gate_values(world.state))
# {label: "2 of 6 gates working", detail_label: "0 free, 2 occupied, 4 locked", ...}

# what a selection panel shows
var view := world.parcel_view(&"ne_cargo", world.state.balance)
# {display_name: "Northeast Cargo Yard", purchase_price: 7500, can_afford: true, ...}

# what the "Buy" button calls
var code := world.request_purchase(&"ne_cargo")   # LandRegistry.PurchaseResult.OK
print(world.state.balance)                        # 17000
print(world.state.expansion_level)                # 3

# persistence of the mirror and the schedule (see §6.8)
AirportStateStore.save_state(world.state)         # -> Status.SAVED
AirportStateStore.load_state(world.state)         # -> Status.MISSING on a new install
```

Runnable demo and tests:


```bash
godot --headless --path . --script scripts/world/world_demo.gd
godot --headless --path . --script tests/test_world_data.gd
```

---

## 3. `AirportState` — the HUD mirror

A `Resource` holding the last known values. **It is a mirror, not an authority:**
each number is written by the system that owns it, and the state never does
arithmetic on money.

| Field | Type | Written by | Sample (all placeholders) |
|---|---|---|---|
| `airport_id` | `StringName` | world setup | `apt_main` |
| `airport_name` | `String` | world setup | `International Airport` |
| `balance` | `int` | economy service | 24500 |
| `total_income` | `int` | economy service | 86300 |
| `total_expenses` | `int` | economy service | 61800 |
| `active_flights` | `int` | flight simulation | 3 |
| `passenger_count` | `int` | flight simulation | 1480 |
| `expansion_level` | `int` | land registry | 2 |
| `gates` | `Array` of `GateState` | flight simulation | 6 gates |
| `runways` | `Array` of `RunwayState` | flight simulation | 2 runways |
| `_owned_land`, `_locked_land` | `Array[StringName]` | land registry | 2 owned / 5 locked |

Writers:

```gdscript
state.set_financials(balance, total_income, total_expenses)  # economy only
state.set_flight_activity(active_flights, passenger_count)   # flights only
state.set_gate_status(index, GateState.Status.OCCUPIED, &"FL001", &"small")
state.set_runway_status(index, RunwayState.Status.BUSY, &"FL003")
state.set_land(owned_ids, locked_ids, expansion_level)       # registry / AirportWorld
state.set_expansion_level(level)
```

Every setter validates and returns `bool`; a refused call changes nothing and
emits nothing. Negative money, negative counters, an expansion level below 1, an
unknown gate index, an unknown status code and a non-`GateState` element are all
refused.

Signals: `state_changed`, `financials_changed(balance, total_income, total_expenses)`,
`flights_changed(active_flights, passenger_count)`,
`land_changed(owned, locked, expansion_level)`,
`expansion_level_changed(level)`, `gate_changed(index, status)`,
`runway_changed(index, status)`.

Queries: `net_income()`, `can_afford(amount)` (advisory only), `gate(index)`,
`runway(index)`, `gate_count()`, `free_gate_count()`, `occupied_gate_count()`,
`working_gate_count()`, `locked_gate_count()`, `operational_runway_count()`,
`gate_summary()`, `runway_summary()`,
`owned_land()`, `locked_land()`, `owned_land_count()`, `locked_land_count()`,
`land_summary()`, `is_valid()`, `to_dictionary()`.

`to_dictionary()` is the whole HUD in one plain dictionary — useful for a debug
overlay and for a future save file.

### Gate and runway states

`GateState.Status`: `FREE`, `OCCUPIED`, `RESERVED`, `MAINTENANCE`, `LOCKED`.
`RunwayState.Status`: `OPEN`, `BUSY`, `CLOSED`, `MAINTENANCE`.

Both have `status_label()`, `is_free()` / `is_occupied()` / `is_locked()`,
`is_operational()`, `to_dictionary()` and a static `status_from_string()` used by
the data loader (unknown names are reported, never guessed).

---

## 4. `LandParcel` — one piece of land

| Field | Type | Meaning |
|---|---|---|
| `id` | `StringName` | stable id |
| `display_name` | `String` | label |
| `description` | `String` | one-line flavour for the panel |
| `position` | `Vector3` | parcel centre on the ground plane (`y = 0`) |
| `size` | `Vector2` | `x` = width, `y` = depth in metres |
| `purchase_price` | `int` | whole credits, `0` for core land |
| `ownership` | `Ownership` enum | `LOCKED`, `AVAILABLE`, `OWNED` |
| `development_type` | `DevelopmentType` enum | `TERMINAL`, `APRON`, `PARKING`, `CARGO`, `FUEL_DEPOT`, `COMMERCIAL`, `HOTEL`, `RUNWAY_EXTENSION` |
| `is_core` | `bool` | the original airport land |
| `neighbours` | `Array[StringName]` | directly adjacent parcels |
| `min_expansion_level` | `int` | level needed to buy |
| `requires_parcels` | `Array[StringName]` | parcels that must already be owned |

Helpers: `is_owned()`, `is_locked()`, `is_available()`, `is_expansion_parcel()`,
`footprint_area()`, `outline_corners()`, `contains_point(x, z)`,
`requirements()`, `ownership_label()`, `development_label()`, `to_dictionary()`.

Position and size are **placeholders for the visual world**. Arena 2 owns the
meshes and may re-place them; the data contract only promises a centre and a
footprint.

`outline_corners()` returns that footprint as four ground `Vector3` corners in
order — `(min x, min z)`, `(max x, min z)`, `(max x, max z)`, `(min x, max z)`,
all at the parcel's `y` — so a decal, selection ring or minimap outline can be
drawn without re-deriving the maths. `contains_point(x, z)` answers whether a
world ground position lies inside it, with the borders counted as inside.
`to_dictionary()` exposes the same corners under `"outline"`.

---

## 5. `LandRegistry` — parcels and the purchase contract

Collection: `add_parcel`, `add_parcels`, `parcel_ids()`, `has_parcel`,
`get_parcel`, `parcel_count()`. Duplicate ids, empty ids and non-`LandParcel`
objects are refused.

Lookup by position: `parcel_at(x, z)` returns the parcel whose footprint contains
that ground point, or `null` for open ground. Borders are inclusive, so two
parcels sharing an edge would both match and the **first registered** wins — the
sample layout deliberately keeps a gap between neighbours, so no point is
ambiguous. That is the call a map click needs: project the pointer onto the
ground plane, then ask `parcel_at()`.

Ownership queries: `ownership_of`, `is_owned`, `is_available`, `is_locked`,
`owned_ids()`, `available_ids()`, `locked_ids()`, `owned_count()`,
`locked_count()`, `expansion_level()`.

`expansion_level()` is `1 + owned expansion parcels` — owning land is what raises
the airport's level, so the number can never drift from the map.

Requirements: `requirements_met(id)`, `requirements_summary(id)` (a player-facing
sentence, empty when nothing is missing), `blocked_code(id)` (`OK` when a purchase
would reach the economy service), `can_request_purchase(id)`.

Admin: `set_ownership(id, ownership)` puts land on offer or marks it owned when
loading data and returns a `LandRegistry.PurchaseResult` (`OK` is `0`, so compare
it — never use it as a bool); `validate_data()` returns a list of data problems;
`is_consistent()`; `summary()`.

### 5.1 Selection contract (what Arena 1 binds to)

`parcel_view(parcel_id, available_funds := -1)` returns an empty dictionary for
an unknown id, otherwise:

| Key | Type | Use |
|---|---|---|
| `id`, `display_name`, `description` | `String` | header |
| `position`, `size` | `Vector3`, `Vector2` | map marker / camera focus |
| `outline` | `Array[Vector3]` | four ground corners for a decal or selection ring |
| `purchase_price` | `int` | price tag |
| `ownership`, `ownership_label` | `int`, `String` | badge text and colour |
| `is_owned`, `is_locked` | `bool` | selected vs blocked art |
| `development_type`, `development_label` | `int`, `String` | icon |
| `neighbours` | `Array[StringName]` | highlight adjacent parcels |
| `min_expansion_level`, `requires_parcels` | `int`, `Array` | requirement list |
| `requirements_met` | `bool` | tick / cross |
| `requirements_summary` | `String` | "Requires expansion level 3" |
| `blocked_code`, `blocked_label` | `int`, `String` | why the button is disabled |
| `can_request_purchase` | `bool` | enable the Buy button |
| `balance_known`, `available_funds`, `can_afford` | `bool`, `int`, `bool` | affordability hint |
| `expansion_level` | `int` | current level, for the "needs level N" note |

Pass the balance you are displaying as `available_funds`; pass `-1` when the HUD
does not know it and check `balance_known` before showing "you cannot afford
this".

### 5.2 Purchase request

```gdscript
var code: int = registry.request_purchase(&"ne_cargo")
match code:
    LandRegistry.PurchaseResult.OK:              # ownership changed
    LandRegistry.PurchaseResult.INSUFFICIENT_FUNDS: ...
    LandRegistry.PurchaseResult.REQUIREMENTS_UNMET: ...
LandRegistry.result_to_string(code)               # for logs
```

The request is answered in this order, and ownership only changes on `OK`:

| Code | Meaning |
|---|---|
| `INVALID_REQUEST` | empty id, or the economy service returned no verdict |
| `UNKNOWN_PARCEL` | no parcel with that id |
| `ALREADY_OWNED` | duplicate purchase attempt |
| `NOT_AVAILABLE` | the parcel is locked and not on offer |
| `REQUIREMENTS_UNMET` | expansion level or a required neighbour parcel is missing |
| `NO_ECONOMY_SERVICE` | no validator connected — the boundary being enforced |
| `INSUFFICIENT_FUNDS` | the economy service refused for lack of money |
| `REJECTED` | the economy service refused for its own reason (its message is passed through) |
| `OK` | bought |

Signals: `parcel_added(id)`, `ownership_changed(id, ownership)`,
`parcel_purchased(id, price)`, `purchase_rejected(id, code, message)`,
`expansion_level_changed(level)`.

### 5.3 Data validation

`validate_data()` reports: empty ids or names, negative prices, empty
footprints, requirement levels below 1, unknown neighbours, one-way neighbour
links, self-references, unknown `requires` targets, a core parcel count other
than one, a disconnected parcel graph, and overlapping footprints. The sample
data passes with no problems, and the test suite asserts that.

---

## 6. HUD contract — the exact fields and signals

Everything in this section is **read-only** for the interface layer. Names are
the exact GDScript member names; enum values are the exact integers, so the HUD
may compare them without importing the enum.

### 6.1 Totals (top bar)

Read from `world.state` (`AirportState`):

| Member | Type | Notes |
|---|---|---|
| `airport_name` | `String` | e.g. `"International Airport"` |
| `airport_id` | `StringName` | `apt_main` |
| `balance` | `int` | whole credits, **placeholder** sample value |
| `total_income` | `int` | lifetime, **placeholder** |
| `total_expenses` | `int` | lifetime, **placeholder** |
| `net_income()` | `int` | `total_income - total_expenses` |
| `active_flights` | `int` | counted by the simulation, mirrored here |
| `passenger_count` | `int` | **placeholder** for now |
| `expansion_level` | `int` | `1 + owned expansion parcels` |

| Signal | Arguments | Emitted when |
|---|---|---|
| `state_changed` | — | any field changed; connect this alone if one refresh is enough |
| `financials_changed` | `balance: int, total_income: int, total_expenses: int` | the economy service pushed new money |
| `flights_changed` | `active_flights: int, passenger_count: int` | the simulation pushed new activity |
| `expansion_level_changed` | `expansion_level: int` | owning land changed the level |

`state_changed` is **not** called `changed`: `Resource` already has a `changed`
signal and hiding it is a compile error.

### 6.2 Gates

| Member | Type | Notes |
|---|---|---|
| `state.gates` | `Array` of `GateState` | one per gate, in gate-number order; may be empty |
| `state.gate(index)` | `GateState` or `null` | out-of-range returns `null` |
| `state.gate_count()` | `int` | `gates.size()` |
| `state.free_gate_count()` | `int` | gates with status `FREE` |
| `state.occupied_gate_count()` | `int` | gates with status `OCCUPIED` |
| `state.working_gate_count()` | `int` | gates that are not `LOCKED` (`total - locked`) |
| `state.locked_gate_count()` | `int` | gates with status `LOCKED` |
| `state.gate_summary()` | `Dictionary` | `{"total": int, "working": int, "free": int, "occupied": int, "locked": int}` |
| `state.gate_changed` | signal | `gate_changed(gate_index: int, status: int)` |

Per gate (`GateState`):

| Member | Type | Notes |
|---|---|---|
| `gate_index` | `int` | 0-based, matches the array index |
| `status` | `int` | `GateState.Status`, see below |
| `status_label()` | `String` | `"Free"`, `"Occupied"`, `"Reserved"`, `"Maintenance"`, `"Locked"` |
| `flight_id` | `StringName` | `&""` when no aircraft |
| `aircraft_type` | `StringName` | `&""` when no aircraft |
| `is_free()` / `is_occupied()` / `is_locked()` / `is_usable()` | `bool` | `is_usable()` is false for `MAINTENANCE` and `LOCKED` |
| `to_dictionary()` | `Dictionary` | `{gate_index, status, status_label, flight_id, aircraft_type}` — the ids are **Strings** here |

`GateState.Status` values: `FREE = 0`, `OCCUPIED = 1`, `RESERVED = 2`,
`MAINTENANCE = 3`, `LOCKED = 4`.

The sample airport ships six gates: 0 and 1 `OCCUPIED`, 2-5 `LOCKED`, so
`gate_summary()` is `{total: 6, working: 2, free: 0, occupied: 2, locked: 4}`.
A locked gate is not usable and never counts as working; opening one is just
`state.set_gate_status(index, GateState.Status.FREE)` (the simulation does that,
the HUD never does).

### 6.3 Runways

| Member | Type | Notes |
|---|---|---|
| `state.runways` | `Array` of `RunwayState` | one per runway |
| `state.runway(index)` | `RunwayState` or `null` | out-of-range returns `null` |
| `state.runway_count()` | `int` | — |
| `state.operational_runway_count()` | `int` | `OPEN` or `BUSY` |
| `state.runway_summary()` | `Dictionary` | `{"total": int, "operational": int}` |
| `state.runway_changed` | signal | `runway_changed(runway_index: int, status: int)` |

Per runway: `runway_index: int`, `display_name: String`, `status: int`,
`active_flight_id: StringName`, `status_label()`, `is_busy()`,
`is_operational()`, `to_dictionary()`.
`RunwayState.Status`: `OPEN = 0`, `BUSY = 1`, `CLOSED = 2`, `MAINTENANCE = 3`.

### 6.4 Parcels

Lists — read from `world.registry` (`LandRegistry`):

| Member | Type | Notes |
|---|---|---|
| `parcel_ids()` | `Array[StringName]` | registration order |
| `owned_ids()` / `locked_ids()` | `Array[StringName]` | `locked_ids()` is every parcel **not owned** |
| `available_ids()` | `Array[StringName]` | on offer right now |
| `owned_count()` / `locked_count()` / `parcel_count()` | `int` | — |
| `expansion_level()` | `int` | `1 + owned expansion parcels` |
| `summary()` | `Dictionary` | `{"parcels", "owned", "locked", "available", "expansion_level", "available_price_total"}` |

The same land figures are mirrored on `world.state`: `owned_land()`,
`locked_land()` (`Array[StringName]`), `owned_land_count()`,
`locked_land_count()` and `land_summary()` →
`{"owned": int, "locked": int, "total": int, "expansion_level": int}`.

**`locked` here means "not owned yet"** (available land included), matching
[method LandRegistry.locked_ids]. `HudFormatter.parcel_values()["locked"]` means
strictly `LandParcel.Ownership.LOCKED`, so that `owned + available + locked`
equals `total`. Use the formatter for the three-way split and these mirrors for
"what is still unavailable".

One parcel: `registry.parcel_view(parcel_id, available_funds := -1)` returns the
dictionary in §5.1 (empty for an unknown id); `registry.get_parcel(id)` returns
the `LandParcel` object for direct reads (`position`, `size`, `display_name`,
`ownership`, …).

| Signal | Arguments | Emitted when |
|---|---|---|
| `parcel_purchased` | `parcel_id: StringName, price: int` | a purchase was approved and ownership flipped |
| `purchase_rejected` | `parcel_id: StringName, code: int, message: String` | any refused request; `code` is a `PurchaseResult` |
| `ownership_changed` | `parcel_id: StringName, ownership: int` | any ownership change (`LandParcel.Ownership`, below) |
| `expansion_level_changed` | `expansion_level: int` | the level changed |
| `parcel_added` | `parcel_id: StringName` | a parcel was registered |
| `state.land_changed` | `owned: Array, locked: Array, expansion_level: int` | the registry's summary reached the state |

`LandParcel.Ownership` values: `LOCKED = 0`, `AVAILABLE = 1`, `OWNED = 2`.
`LandRegistry.PurchaseResult` values: `OK = 0`, `UNKNOWN_PARCEL = 1`,
`ALREADY_OWNED = 2`, `NOT_AVAILABLE = 3`, `REQUIREMENTS_UNMET = 4`,
`INSUFFICIENT_FUNDS = 5`, `INVALID_REQUEST = 6`, `NO_ECONOMY_SERVICE = 7`,
`REJECTED = 8`.

### 6.5 Rules for the interface layer

- Never write a field directly; use the setters in §3 and the registry calls.
- Never keep a private copy of the balance — read `state.balance`.
- Do not call `request_purchase()` every frame; only from an explicit tap.
- Do not assume a gate or runway exists: both lists may be empty.
- `parcel_view()` needs the balance for `can_afford`; pass the number the HUD is
  showing, or `-1` and check `balance_known`.
- Every price and every money figure in the sample data is a **placeholder**.

### 6.6 Formatted values (`HudFormatter`)

`scripts/world/hud_formatter.gd` — `class_name HudFormatter` — turns the numbers
above into label strings. Everything is `static` and **read-only**: it reads
through the public getters, returns fresh dictionaries and never stores, caches
or writes anything, so it cannot become a second source of truth. It draws
nothing: no scenes, no `Control` nodes, no theme — Arena 1 still owns the UI.

Primitives, all `int` in and `String` out:

| Call | Result |
|---|---|
| `HudFormatter.format_number(24500)` | `"24,500"` — comma grouping; negative-safe (`-1200` → `"-1,200"`) |
| `HudFormatter.format_money(24500)` | same string as `format_number()`; the name states the intent at the call site |
| `HudFormatter.format_signed_number(1200)` | `"+1,200"`; `-800` → `"-800"`; `0` → `"0"` (no sign on zero) |
| `HudFormatter.format_count(1, "gate")` | `"1 gate"`; `format_count(3, "gate")` → `"3 gates"`; `format_count(1480, "passenger")` → `"1,480 passengers"`; pass an explicit plural for irregular words: `format_count(2, "parcel", "parcels")` |

Rows, each a `Dictionary` of ready-to-display strings:

| Call | Keys |
|---|---|
| `money_values(state)` | `balance`, `balance_label` (`"24,500 credits"`), `total_income`, `total_income_label` (`"86,300 earned"`), `total_expenses`, `total_expenses_label` (`"61,800 spent"`), `net` (`"+24,500"`, or `"-100"` when spending exceeds income), `net_is_negative` (`bool`, for colour) |
| `gate_values(state)` | `total`, `working`, `free`, `occupied`, `locked`, `label` (`"2 of 6 gates working"`), `detail_label` (`"0 free, 2 occupied, 4 locked"`) |
| `flight_values(state)` | `active`, `active_label` (`"3 flights active"`), `passengers` (`"1,480"`), `passenger_label` (`"1,480 passengers"`) |
| `parcel_values(registry)` | `total`, `owned`, `available`, `locked`, `level`, `level_label` (`"Expansion level 2"`), `owned_label` (`"2 of 7 parcels owned"`), `available_value` (total price of the land on offer, `"25,700"`), `available_value_label` (`"25,700 credits of land on offer"`) |

In that row `owned + available + locked == total`: the three counts are
disjoint, and `locked` is strictly `Ownership.LOCKED` (2 in the sample). It is
**not** `LandRegistry.locked_count()`, which counts every parcel not owned yet
(5) — that is the mirror's "unavailable" bucket, useful for a different label.

Counts are strings on purpose: a `Label` wants text, and returning the number as
a string keeps "6" and "1,480" in the same format as the money. Values are
grouped by thousands only and are deliberately ASCII — no currency symbol, no
locale, no decimals. Prefix `"$"` or `"€"` at the call site if a design wants it;
the numbers stay one format everywhere. Every figure fed in is a placeholder
(§9), so these strings are for layout, not for balancing.

`world_demo.gd` prints all four rows, so the exact strings are visible without a
scene.

### 6.7 Expansion, building, flights and capacity

Four small read-only modules sit on top of the land and gate data. All of them
are data: nothing here builds, charges, moves an aircraft or touches the scene,
and nothing is connected to M2.

**[ExpansionRules]** (`scripts/world/expansion_rules.gd`, data in
`airport_layout.gd` → `expansion()`): owning a parcel is what unlocks building
areas and gate numbers.

| Member | Result |
|---|---|
| `unlocked_gates(owned)` / `locked_gates(owned, gate_count)` | sorted gate indices |
| `is_gate_unlocked(gate_index, owned)` | `bool` |
| `gates_for(parcel_id)` / `gate_parcel(gate_index)` | which parcel unlocks what |
| `unlocked_areas(owned)` / `areas_of_kind(owned, kind)` | `{id, kind, label, position, size}` rows |
| `validate(registry, gate_count)` | duplicate gate claims, unknown kinds, areas outside their parcel |

The sample owns the core terminal and the northwest apron at the start, so
gates 0-1 are unlocked and 2-5 are not: the rules match the gate list exactly.

**[BuildCatalogue]** (`scripts/world/build_catalogue.gd`, data in
`data/world/build_items.gd`): six placeholder-priced items in three kinds —
`gate`, `taxiway`, `terminal_section`.

| Member | Result |
|---|---|
| `price_of(id)` / `seats_of(id)` | placeholder price; seats for a terminal section |
| `requirements_of(id)` | `{min_expansion_level, requires_parcels, area_kind}` |
| `items_of_kind(kind)` / `entry(id)` / `ids()` | the rows |
| `can_build(id, owned, expansion_level, rules := null)` | level, owned parcels and — with rules — an unlocked area of the right kind |
| `missing_requirements(...)` | the player-facing reasons, e.g. `"Requires expansion level 3"` |
| `validate(registry)` | duplicate ids, unknown kinds, negative prices, unknown parcels |

Affordability is deliberately **not** checked: money belongs to the economy
service, not the catalogue.

**[FlightSchedule]** (`scripts/world/flight_schedule.gd`, data in
`data/world/flight_schedule.gd`): a day of flights, times as minutes after
midnight.

| Member | Result |
|---|---|
| `flight(id)` / `flight_at(index)` / `flights()` | rows: id, airline, aircraft, arrival, departure, gate, passengers |
| `gate_of(id)` / `duration_minutes(id)` / `passengers_of(id)` | single values |
| `flights_at_gate(gate)` / `flights_at_gates(gates)` / `flights_between(from, to)` | filtered rows |
| `is_gate_free(gate, from, to)` / `gate_conflicts()` | gate occupancy |
| `passengers_on_ground(minute)` / `peak_load()` / `total_passengers()` | demand |
| `validate(gate_count)` | unknown gate, departure before arrival, overlapping gate use |
| `FlightSchedule.time_label(420)` | `"07:00"`, wrapping outside one day |

**[TerminalCapacity]** (`scripts/world/terminal_capacity.gd`): seats vs. demand.

| Member | Result |
|---|---|
| `capacity_for(built_items, catalogue := null)` | base seats (500 in the sample) plus the seats of every built terminal section |
| `section_seats(built_items, catalogue)` | seats the built sections add |
| `demand_at(schedule, minute)` / `peak_demand(schedule)` | passengers in the terminal |
| `is_over_capacity(...)` / `spare_seats(...)` / `occupancy_ratio(...)` | the build question |
| `validate(catalogue)` | negative base, terminal section without seats |

In the sample the 500-seat terminal is 20 seats short at the 09:30 peak (520
passengers, 104%); one terminal section (450 seats) takes it to 55% with 430
spare.

### 6.8 Save and load (`AirportStateStore`)

`scripts/world/airport_state_store.gd` — `class_name AirportStateStore`, all
`static` — writes the mirror to `user://airport_state.save` and reads it back.
It saves the **mirror only**: money, flight counters, gates, runways, land ids,
built catalogue items (`AirportState.built_items`) and the expansion level, plus
a second file with the flight schedule rows. It does not save the economy, the
parcels, the purchase log or any simulation state. `SAVE_VERSION` is `2`;
version 1 files (without built items) are refused with `VERSION_MISMATCH`.

| Member | Result |
|---|---|
| `save_state(state, path := DEFAULT_PATH)` | `Status.SAVED` or `Status.WRITE_FAILED`; written to a temporary file and renamed, so a failed write cannot destroy a good save |
| `save_schedule(schedule, path := SCHEDULE_PATH)` | writes the flight schedule (`user://flight_schedule.save` by default) |
| `load_schedule(schedule, path := SCHEDULE_PATH)` | same statuses as `load_state`; the schedule is only replaced when every row parses |
| `load_state(state, path := DEFAULT_PATH)` | `Status.LOADED`, `MISSING`, `CORRUPT`, `VERSION_MISMATCH`, `INVALID_STATE` |
| `status_to_string(code)` | player-facing sentence, e.g. `"Save file is damaged"` |
| `has_save(path)`, `erase(path)`, `default_path()` | file housekeeping |
| `to_payload(state)`, `load_from_text(state, text)` | the same conversion and validation without the disk, for tools and tests |

A failed load **never half-applies**: the payload is parsed and validated in a
scratch [AirportState] first and copied into the target only when every setter
accepts it, so a truncated or hand-edited file leaves the running state exactly
as it was. `MISSING` is not an error — a new install has no file. Bump
`SAVE_VERSION` when the payload shape changes; older and newer files are refused
with `VERSION_MISMATCH` rather than guessed at.

```gdscript
var code: int = AirportStateStore.load_state(world.state)
if code != AirportStateStore.Status.LOADED:
	print(AirportStateStore.status_to_string(code))   # "No save file"
```

## 7. Economy boundary

**There is no second coin balance anywhere in this module.**

- `AirportState.balance`, `total_income` and `total_expenses` are mirrors. The
  state never adds, subtracts or clamps money; it only stores what
  `set_financials()` receives and rejects negative input.
- `LandRegistry` never touches money. It reads `parcel.purchase_price` to report
  a price and asks the injected validator for a verdict.
- `PlaceholderEconomy` has no balance field either: it reads the mirrored
  balance, decides, and writes the new totals back through
  `state.set_financials()` — the same call the real service will make. It exists
  so the demo and the tests can run before a backend exists, and must not ship.

### 7.1 How the future economy service plugs in

```gdscript
# The economy service owns the ledger. It exposes exactly one hook:
func validate_purchase(parcel_id: StringName, price: int) -> Dictionary:
    if not ledger.can_pay(price):
        return {"approved": false,
                "code": LandRegistry.PurchaseResult.INSUFFICIENT_FUNDS,
                "message": "Not enough credits."}
    ledger.record_purchase(parcel_id, price)          # its own bookkeeping
    state.set_financials(ledger.balance(), ledger.total_income(), ledger.total_expenses())
    return {"approved": true, "code": LandRegistry.PurchaseResult.OK, "message": "Paid."}

registry.set_economy_validator(Callable(economy, "validate_purchase"))
```

Rules the service must follow:

1. It is the **only** writer of `AirportState` money fields.
2. It answers synchronously with the dictionary above; any other return value is
   treated as `INVALID_REQUEST`.
3. It may classify a purchase however it likes (capital expense, asset, …); the
   world layer does not care.
4. It must not change ownership directly — the registry does that after an
   approved verdict. `set_ownership()` is for data loading and the progression
   owner, not for the economy.

The M3 economy prototype in `scripts/economy/` (a separate milestone) can be
adapted with a validator of this shape; **this module does not import it and
nothing here was changed to suit it.**

---

## 8. Integration guide

### Arena 1 — interface / visual

```gdscript
var world := SampleAirport.build_world()
world.state.state_changed.connect(_refresh_hud)          # one signal is enough
world.registry.parcel_purchased.connect(_on_bought)
world.registry.purchase_rejected.connect(_on_purchase_refused)

var view := world.parcel_view(selected_id, world.state.balance)
price_label.text = str(int(view["purchase_price"]))
buy_button.disabled = not bool(view["can_request_purchase"])
state_label.text = String(view["ownership_label"])
```

Read `world.state.to_dictionary()` for the top bar. Do not write to the state
directly except through the setters listed in §3.

For the text itself call `HudFormatter.money_values(world.state)`,
`gate_values(...)`, `flight_values(...)` and `parcel_values(world.registry)`
(§6.6) instead of formatting numbers by hand — one number format, one place to
change it. For a click on the map, project the pointer onto the ground plane and
ask `world.registry.parcel_at(x, z)`; `null` means open ground.

### Arena 2 — 3D parcel presentation

Read `parcel.position`, `parcel.size`, `parcel.development_type` and
`parcel.ownership` from `registry.get_parcel(id)` or from
`registry.parcel_view(id)`. React to `ownership_changed` to swap a locked region
for an owned one. Presentation never mutates the registry.

For a ground decal or selection ring, `parcel.outline_corners()` gives the four
corners in order (also available as `view["outline"]`); do not re-derive them
from `position` and `size`, because the corner order is the contract. Hit
testing a cursor against the parcels is `registry.parcel_at(x, z)`.

### Freebuff — flight simulation

Push, do not pull: `state.set_flight_activity(count, passengers)`,
`state.set_gate_status(...)`, `state.set_runway_status(...)`. The simulation
stays authoritative for flights, gates and runways; the M2 gate count and the
sample gate list here are independent placeholders that the integration owner
must reconcile.

---

## 9. Data file format

> **Every price and every money total in the sample data is a placeholder.**
> Nothing here is a balance decision: the economy service is a later stage
> and will own the real numbers. Do not build UI text around these values.

`data/world/airport_layout.gd` is plain data with static functions:
`airport()`, `gates()`, `runways()`, `parcels()`. A parcel entry:

```gdscript
{
    "id": "ne_cargo",
    "display_name": "Northeast Cargo Yard",
    "description": "Freight apron and warehousing close to the taxiway.",
    "position": Vector3(620.0, 0.0, 60.0),
    "size": Vector2(240.0, 180.0),
    "price": 7500,
    "ownership": "available",   # owned | available | locked
    "development": "cargo",     # see LandParcel.DevelopmentType
    "core": false,
    "neighbours": ["core_terminal"],
    "min_expansion_level": 2,
    "requires": [],
}
```

Add a parcel by adding an entry, listing the id in its neighbours' lists as well
(links must be symmetric) and keeping footprints apart — `validate_data()` and
`parse_problems()` fail loudly otherwise. No code change is required.

---

## 10. Testing

`tests/test_world_data.gd` — 33 cases: sample data parses, airport placeholder
values, snapshot keys, refused bad values, gate and runway updates, parcel
identification, parcel fields, parcel outline (corner order, area, contained
landmark, an outside point), parcel lookup by position (centre, corner, border,
gap and open ground all answer correctly), initial ownership, locked vs
available, selection view fields, parcel layout (landmarks inside the core
parcel, runway near z = +92, no overlaps), gate layout (2 of 6 working, 4
locked, locked gates not usable, summary keys), hud formatter (grouping at 0,
999, 1,000, 24,500 and 1,234,567, negative and signed numbers, singular/plural,
every row checked against exact strings, a deficit state, and that formatting
changes neither the balance, the ownership nor the level), bad input, successful
purchase, duplicate purchase, state save and load (money, flights, a
maintenance gate, a busy runway with its flight, explicit land lists and the
name all round-trip through `user://`, and the loaded summary agrees), state
load failures (missing, garbage, empty, wrong version, negative money, unknown
gate status and a missing field are each refused with the right status and the
state is unchanged), expansion rules (the starting split matches the gate list,
buying the cargo yard opens gates 2-3, owning everything opens all six, every
gate is claimed once and every area sits inside its parcel, broken rules are
reported), build catalogue (counts, placeholder prices and seats, what is
buildable at the start, the area check blocking a stand, everything buildable
after expansion, bad entries refused), flight schedule (row data, clock labels,
window queries, the two working gates holding the two standing flights, five
flights on still-locked gates, overlaps reported), terminal capacity (per-minute
demand, the 520 peak, 500/950/1250 seats, 20 short at the start and 430 spare
after one section, empty and missing schedules, bad counts refused), schedule
save and load (every flight's gate, times, aircraft and passengers round-trip,
missing/garbage/old-version/impossible files refused with the schedule
untouched), insufficient funds, missing economy service, invalid purchase requests (empty
id, unknown id, locked, requirements, non-dictionary verdict, custom refusal),
requirements gating, ownership changes, data consistency (symmetric neighbours,
connectivity, no overlaps) and expansion-level tracking.

The **bad input** case covers, explicitly: an unknown parcel id
(`UNKNOWN_PARCEL`, no owner, empty view), buying the same parcel twice
(`ALREADY_OWNED`, no second charge, one purchase signal), not enough money
(`INSUFFICIENT_FUNDS`, balance and ownership untouched, a rejection signal),
an unmet requirement (`REQUIREMENTS_UNMET` from both `blocked_code()` and
`request_purchase()`), and duplicate IDs (a second parcel with an existing id is
refused, a null or non-parcel object is refused, a parcel with no id is refused,
and the data loader reports `duplicate id` instead of silently dropping one).

```bash
godot --headless --path . --script tests/test_world_data.gd   # exit 0 / 1
```

The suite fails the run — and exits non-zero — when a script it depends on did
not load, is not a `Script`, or cannot be instantiated (what a compile error
looks like from outside), when the sample world does not build, when fewer cases
ran than registered, or when nothing ran at all. A broken script can therefore
never print `RESULT: PASS`.

**A dead case fails the run.** Every case ends with `_done()`; if a script
error stops a case before that marker, the harness records a failure instead of
letting the rest of the case be skipped silently, and a case that registers no
checks also fails. Dictionary keys are read through `_value()` and
`_require_keys()`, so a missing key is a readable failing check rather than an
engine error.

**Execution status:** written and statically checked — `gdparse` is clean and
`gdlint` reports only the repository-wide style notices (`class-definitions-order`
on the `class_name` scripts and, now that the suite is past 1,000 lines,
`max-file-lines`). The expected numbers were cross-checked against independent
models of the registry rules, the parcel geometry and the number formatting, but
the suite is **not executed in Godot** — no engine binary was obtainable in the
development sandbox. No pass is claimed.

---

## 11. Limitations

- **Persistence covers the mirror only.** [AirportStateStore] saves the values
  the HUD shows, in one versioned `user://` file. There is no save of the
  economy, the parcels, the purchase history or the flight simulation, and no
  slot system, autosave timer or migration path beyond refusing another
  `SAVE_VERSION`.
- **Placeholder numbers.** Balance, income, passengers and flight activity are
  invented sample values; the flight simulation and economy service own the real
  ones.
- **Land is not built on.** Owning a parcel changes ownership, the level and the
  HUD; it does not spawn any geometry, building or gameplay effect — that is
  Arena 2's presentation and a later milestone.
- **One-way purchase flow only.** There is no selling, no refunds and no time
  gating.
- **`expansion_level` is derived** from owned expansion parcels; a milestone that
  wants a hand-authored level curve must replace that rule.
- `data/world/airport_layout.gd`, `build_items.gd` and `flight_schedule.gd` are
  samples, not design documents: every price, seat count, passenger count, time
  and footprint is a placeholder for the first balancing pass.
- **Nothing is built or flown.** The catalogue prices items and the schedule
  lists flights; no build action spends money, no builder places geometry and no
  simulation moves an aircraft. Those are later milestones and belong to the
  economy service and to Freebuff.
- **Gate availability is derived, not enforced.** Expansion rules say which
  gates land unlocks; a schedule row may still name a gate that is locked until
  the airport expands. Filter with `flights_at_gates(rules.unlocked_gates(...))`
  instead of assuming the data was pruned.
- **Formatting is basic on purpose.** `HudFormatter` groups thousands with
  commas and does nothing else: no locale rules, no currency symbol, no
  decimals, no compact forms ("24.5k"). A localisation pass replaces it
  wholesale.
- **`parcel_at()` is a linear scan over axis-aligned rectangles.** It is meant
  for clicks, not for per-frame queries over hundreds of parcels, and a
  non-rectangular parcel would need its own `contains_point()` override.

---

## 12. Branch

The session is pinned to **`arena/e6694a68-airport-empire`**; the brief asked for
`arena/world-data`, and that name could not be used from this session. All work
here is new files only and can be cherry-picked to any branch.
