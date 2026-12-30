# HUD integration contract

What the interface layer (Arena 1) may call to draw the airport, and nothing
more. The full data description is in [WORLD_DATA_API.md](WORLD_DATA_API.md);
this page is the short list you actually wire up. Every figure is a
**placeholder** until the economy service and the flight simulation own them.

Rule of thumb: **read through `AirportState`, `HudFormatter` and
`LandRegistry`; never write a field, never compute money.**

---

## 1. What to connect

| Signal | Fires when | Payload |
|---|---|---|
| `state.state_changed` | any mirrored value changed | — |
| `state.financials_changed` | money was pushed in | `balance, total_income, total_expenses` |
| `state.flights_changed` | the simulation reported new activity | `active_flights, passenger_count` |
| `state.land_changed` | ownership reached the mirror | `owned: Array, locked: Array, expansion_level` |
| `state.expansion_level_changed` | the level changed | `expansion_level` |
| `state.construction_changed` | a built item was recorded | `built_items: Array` |
| `state.gate_changed` | one gate changed | `gate_index, status` |
| `state.runway_changed` | one runway changed | `runway_index, status` |
| `registry.parcel_purchased` | a purchase was approved | `parcel_id, price` |
| `registry.purchase_rejected` | a purchase was refused | `parcel_id, code, message` |
| `registry.ownership_changed` | any ownership flip | `parcel_id, ownership` |

`state_changed` alone is enough for a first HUD: the specific signals exist so a
panel can update one widget without rebuilding the whole bar. Both are emitted
**after** the value changed, on the main thread, never more than once per change.

Do not use `Resource.changed` (the built-in one); `state_changed` is the
supported signal.

## 2. What to read

**Top bar — money, flights, gates, land.**

| Need | Call |
|---|---|
| Everything at once | `state.to_dictionary()` |
| Money | `HudFormatter.money_values(state)` → `balance`, `balance_label`, `total_income*`, `total_expenses*`, `net`, `net_is_negative` |
| Flights / passengers | `HudFormatter.flight_values(state)` → `active_label`, `passenger_label`, … |
| Gates | `HudFormatter.gate_values(state)` → `label` ("2 of 6 gates working"), `detail_label`, `total/working/free/occupied/locked` |
| Land and level | `HudFormatter.parcel_values(registry)` → `owned_label`, `level_label`, `available_value_label`, counts |
| Raw numbers | `state.balance`, `state.active_flights`, `state.gate_summary()`, `state.land_summary()` |

Use the formatter for anything a player reads. It groups thousands the same way
everywhere (`"24,500"`); do not format numbers by hand.

**Parcel panel and map.**

| Need | Call |
|---|---|
| Draw the panel for a selected parcel | `registry.parcel_view(parcel_id, state.balance)` — `{}` for an unknown id; covers name, price, requirements, `can_request_purchase`, `can_afford`, `outline` |
| Buy button | `registry.request_purchase(parcel_id)`; act on the returned `LandRegistry.PurchaseResult` |
| Which parcel is under the cursor | `registry.parcel_at(x, z)`, `null` for open ground (already ground-plane metres) |
| Ground decal / selection ring | `parcel.outline_corners()` or `view["outline"]` — four corners in order |

**Expansion, building, flights, capacity.**

| Need | Call |
|---|---|
| What owning land unlocks | `rules := ExpansionRules.build_sample()`; `rules.unlocked_areas(state.owned_land())`, `rules.areas_of_kind(owned, "gate")`, `rules.unlocked_gates(owned)` / `locked_gates(owned, state.gate_count())` |
| Build menu | `catalogue := BuildCatalogue.build_sample()`; `catalogue.items_of_kind("gate")`, `price_of(id)`, `requirements_of(id)`, `seats_of(id)` |
| Can this be built yet? | `catalogue.can_build(id, state.owned_land(), state.expansion_level, rules)`; show `missing_requirements(...)` next to a disabled button |
| Gate list for the day | `schedule := FlightSchedule.build_sample()`; `schedule.flights_at_gates(rules.unlocked_gates(owned))`, `flights_between(from, to)`, `gate_of(id)`, `FlightSchedule.time_label(arrival)` |
| Terminal seats vs. load | `capacity := TerminalCapacity.build_sample()`; `capacity.capacity_for(state.built_items(), catalogue)`, `capacity.is_over_capacity(schedule, state.built_items(), catalogue)`, `spare_seats(...)` |

All of these read data only. Nothing in this list spends money, builds anything
or moves an aircraft: a build mode and the flight simulation are later, separate
owners.

**Persistence.**

| Need | Call |
|---|---|
| Save | `AirportStateStore.save_state(state)` → `Status.SAVED` / `WRITE_FAILED` |
| Load | `AirportStateStore.load_state(state)` → `LOADED`, `MISSING`, `CORRUPT`, `VERSION_MISMATCH`, `INVALID_STATE` |
| Show the reason | `AirportStateStore.status_to_string(code)` |
| Save / load the schedule | `AirportStateStore.save_schedule(schedule)` / `load_schedule(schedule)` (default `user://flight_schedule.save`) |

Loading a missing or broken file changes nothing; show the message and keep the
current screen. Saved: money, flights, gates, runways, land ids, built items, the
expansion level, and the schedule rows in their own file. Not saved: the economy,
the parcels and the purchase log. Save file version is `2`; a version 1 file
comes back as `VERSION_MISMATCH`, not as a crash.

## 3. What not to do

- Do not write `state.balance`, `state.active_flights` or any other field; the
  setters exist for the services that own them, not for the UI.
- Do not call `request_purchase()` every frame or from `_process()`; only from the
  Buy button.
- Do not keep a private copy of the balance — read `state.balance`.
- Do not assume gates or runways exist (`gates` may be empty).
- Do not treat `can_build()` as "can afford": it checks level, land and areas
  only. Ask `state.can_afford(catalogue.price_of(id))` for the money hint and let
  the economy service approve the actual spending.
- Do not assume the schedule only uses unlocked gates; filter it with
  `flights_at_gates(rules.unlocked_gates(owned))`.
- Do not build a second money model, a second flight count or a second parcel
  table; if a number is missing, ask the data owner instead of inventing it.

## 4. Example

Everything below uses the global classes (`SampleAirport`, `HudFormatter`,
`AirportStateStore`, `LandRegistry`), so no `preload` is needed.

```gdscript
extends Control

var world = SampleAirport.build_world(true)
var state = world.state
var selected: StringName = &"ne_cargo"

func _ready() -> void:
	state.state_changed.connect(_refresh)
	world.registry.parcel_purchased.connect(func(_id, _price): _refresh())
	world.registry.purchase_rejected.connect(func(_id, _code, message): status_label.text = message)
	# A file from a previous session, if there is a usable one.
	var code: int = AirportStateStore.load_state(state)
	if code != AirportStateStore.Status.LOADED:
		status_label.text = AirportStateStore.status_to_string(code)
	_refresh()

func _refresh() -> void:
	var money: Dictionary = HudFormatter.money_values(state)
	cash_label.text = money["balance_label"]
	net_label.text = money["net"]
	net_label.modulate = Color.RED if money["net_is_negative"] else Color.GREEN
	gates_label.text = HudFormatter.gate_values(state)["label"]
	flights_label.text = HudFormatter.flight_values(state)["active_label"]
	land_label.text = HudFormatter.parcel_values(world.registry)["owned_label"]

	var view: Dictionary = world.registry.parcel_view(selected, state.balance)
	parcel_title.text = String(view.get("display_name", ""))
	parcel_price.text = HudFormatter.format_money(int(view.get("purchase_price", 0)))
	buy_button.disabled = not bool(view.get("can_request_purchase", false))

func _on_buy_pressed() -> void:
	# The purchase itself is approved by the economy service; read the code, not
	# the balance, to decide what the player sees.
	var code: int = world.registry.request_purchase(selected)
	if code != LandRegistry.PurchaseResult.OK:
		status_label.text = LandRegistry.result_to_string(code)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		AirportStateStore.save_state(state)
		get_tree().quit()
```

That is the whole contract: connect `state_changed`, read through the formatter
and the registry, act on `request_purchase()`, persist with the store. Everything
else in this module is documentation, not API for the UI.
