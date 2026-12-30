extends Resource
class_name AirportState

## Everything the interface layer needs to describe the airport in one object.
##
## [b]This is a mirror, not an authority.[/b] The airport state holds the last
## known values; the systems that own each number push updates in:
##
## - money comes from the economy service through [method set_financials];
## - flights, gates and runways come from the flight simulation through
##   [method set_flight_activity], [method set_gate_status] and
##   [method set_runway_status];
## - land and the expansion level come from [LandRegistry] through
##   [method set_land] (wired by [AirportWorld]).
##
## Nothing here computes money. `balance`, `total_income` and `total_expenses`
## are only ever assigned, so this class can never disagree with the economy
## service about how much the airport has.
##
## Placeholder values for the interface come from [SampleAirport], so Arena 1
## can build the HUD before any backend exists.

const GateStateScript = preload("res://scripts/world/gate_state.gd")
const RunwayStateScript = preload("res://scripts/world/runway_state.gd")

## Emitted after any field changed. One signal the HUD can connect to.
##
## Named `state_changed`, not `changed`: [Resource] already defines a `changed`
## signal and hiding it is a compile error in Godot 4.8.
signal state_changed
## Emitted when the economy service pushed new money figures.
signal financials_changed(balance: int, total_income: int, total_expenses: int)
## Emitted when the flight side reported new activity.
signal flights_changed(active_flights: int, passenger_count: int)
## Emitted when land ownership changed. [param owned] and [param locked] hold
## [StringName] parcel ids.
signal land_changed(owned: Array, locked: Array, expansion_level: int)
## Emitted when the expansion level changed on its own.
signal expansion_level_changed(expansion_level: int)
## Emitted when the list of built catalogue items changed. [param built_items]
## holds [StringName] catalogue ids.
signal construction_changed(built_items: Array)
## Emitted when a gate changed status. [param status] is a [enum GateState.Status].
signal gate_changed(gate_index: int, status: int)
## Emitted when a runway changed status. [param status] is a
## [enum RunwayState.Status].
signal runway_changed(runway_index: int, status: int)

## Stable airport id.
@export var airport_id: StringName = &"apt_main"
## Player-facing airport name, shown in the top bar.
@export var airport_name: String = "International Airport"
## Last balance reported by the economy service.
@export var balance: int = 0
## Lifetime income reported by the economy service.
@export var total_income: int = 0
## Lifetime expenses reported by the economy service.
@export var total_expenses: int = 0
## Flights currently being handled, as counted by the flight simulation.
@export var active_flights: int = 0
## Passengers currently at the airport.
@export var passenger_count: int = 0
## Current airport expansion level, starting at 1.
@export var expansion_level: int = 1
## [GateState] objects, one per gate, in gate-number order.
@export var gates: Array = []
## [RunwayState] objects, one per runway, in index order.
@export var runways: Array = []

var _owned_land: Array[StringName] = []
var _locked_land: Array[StringName] = []
var _built_items: Array[StringName] = []


# --- Money (written by the economy service only) -----------------------------


## Stores the money figures the economy service reports.
##
## Returns `false` and changes nothing for negative values, so a broken economy
## push cannot put the HUD into an impossible state.
func set_financials(p_balance: int, p_total_income: int, p_total_expenses: int) -> bool:
	if p_balance < 0 or p_total_income < 0 or p_total_expenses < 0:
		return false
	var unchanged: bool = (
		p_balance == balance
		and p_total_income == total_income
		and p_total_expenses == total_expenses
	)
	if unchanged:
		return true
	balance = p_balance
	total_income = p_total_income
	total_expenses = p_total_expenses
	financials_changed.emit(balance, total_income, total_expenses)
	state_changed.emit()
	return true


## Income minus expenses over the airport's lifetime, as last reported.
func net_income() -> int:
	return total_income - total_expenses


## True when the airport could pay [param amount] according to the last reported
## balance. Advisory only: the economy service decides.
func can_afford(amount: int) -> bool:
	return amount >= 0 and amount <= balance


# --- Flights -----------------------------------------------------------------


## Stores the activity counters reported by the flight simulation.
##
## Pass `-1` for [param p_passenger_count] to leave the passenger count alone.
func set_flight_activity(p_active_flights: int, p_passenger_count: int = -1) -> bool:
	if p_active_flights < 0:
		return false
	if p_passenger_count < -1:
		return false
	var passengers: int = passenger_count if p_passenger_count < 0 else p_passenger_count
	if p_active_flights == active_flights and passengers == passenger_count:
		return true
	active_flights = p_active_flights
	passenger_count = passengers
	flights_changed.emit(active_flights, passenger_count)
	state_changed.emit()
	return true


# --- Gates and runways -------------------------------------------------------


## Replaces the gate list. Every element must be a [GateState].
func set_gates(list: Array) -> bool:
	for element in list:
		if not _is_gate(element):
			return false
	gates = list.duplicate()
	for index in gates.size():
		gates[index].gate_index = index
	state_changed.emit()
	return true


## Replaces the runway list. Every element must be a [RunwayState].
func set_runways(list: Array) -> bool:
	for element in list:
		if not _is_runway(element):
			return false
	runways = list.duplicate()
	for index in runways.size():
		runways[index].runway_index = index
	state_changed.emit()
	return true


## Updates one gate. Returns `false` for an unknown gate or an unknown status.
func set_gate_status(
	gate_index: int, status: int, flight_id: StringName = &"", aircraft_type: StringName = &""
) -> bool:
	if gate_index < 0 or gate_index >= gates.size():
		return false
	if status < GateStateScript.Status.FREE or status > GateStateScript.Status.LOCKED:
		return false
	var gate = gates[gate_index]
	gate.status = status
	gate.flight_id = flight_id
	gate.aircraft_type = aircraft_type
	gate_changed.emit(gate_index, status)
	state_changed.emit()
	return true


## Updates one runway. Returns `false` for an unknown runway or status.
func set_runway_status(
	runway_index: int, status: int, active_flight_id: StringName = &""
) -> bool:
	if runway_index < 0 or runway_index >= runways.size():
		return false
	if status < RunwayStateScript.Status.OPEN or status > RunwayStateScript.Status.MAINTENANCE:
		return false
	var runway = runways[runway_index]
	runway.status = status
	runway.active_flight_id = active_flight_id
	runway_changed.emit(runway_index, status)
	state_changed.emit()
	return true


## The [GateState] at [param gate_index], or `null` when unknown.
func gate(gate_index: int) -> Variant:
	if gate_index < 0 or gate_index >= gates.size():
		return null
	return gates[gate_index]


## The [RunwayState] at [param runway_index], or `null` when unknown.
func runway(runway_index: int) -> Variant:
	if runway_index < 0 or runway_index >= runways.size():
		return null
	return runways[runway_index]


func gate_count() -> int:
	return gates.size()


func runway_count() -> int:
	return runways.size()


## Gates that are free right now.
func free_gate_count() -> int:
	var count: int = 0
	for gate_state in gates:
		if bool(gate_state.is_free()):
			count += 1
	return count


## Gates with an aircraft at them.
func occupied_gate_count() -> int:
	var count: int = 0
	for gate_state in gates:
		if bool(gate_state.is_occupied()):
			count += 1
	return count


## Gates that are not locked: the stands the airport can actually use.
func working_gate_count() -> int:
	var count: int = 0
	for gate_state in gates:
		if not bool(gate_state.is_locked()):
			count += 1
	return count


## Gates that are still locked.
func locked_gate_count() -> int:
	var count: int = 0
	for gate_state in gates:
		if bool(gate_state.is_locked()):
			count += 1
	return count


## Runways that can take traffic (idle or in use).
func operational_runway_count() -> int:
	var count: int = 0
	for runway_state in runways:
		if bool(runway_state.is_operational()):
			count += 1
	return count


## Counts for the gate plaque on the HUD.
func gate_summary() -> Dictionary:
	return {
		"total": gates.size(),
		"working": working_gate_count(),
		"free": free_gate_count(),
		"occupied": occupied_gate_count(),
		"locked": locked_gate_count(),
	}


## Counts for the runway panel on the HUD.
func runway_summary() -> Dictionary:
	return {
		"total": runways.size(),
		"operational": operational_runway_count(),
	}


# --- Land --------------------------------------------------------------------


## Stores the land summary pushed by [LandRegistry].
##
## [param p_expansion_level] `-1` keeps the current level.
func set_land(owned: Array, locked: Array, p_expansion_level: int = -1) -> bool:
	if p_expansion_level < -1 or (p_expansion_level != -1 and p_expansion_level < 1):
		return false
	_owned_land.clear()
	for parcel_id in owned:
		_owned_land.append(StringName(parcel_id))
	_locked_land.clear()
	for parcel_id in locked:
		_locked_land.append(StringName(parcel_id))
	var level_changed: bool = false
	if p_expansion_level != -1 and p_expansion_level != expansion_level:
		expansion_level = p_expansion_level
		level_changed = true
	land_changed.emit(_owned_land.duplicate(), _locked_land.duplicate(), expansion_level)
	if level_changed:
		expansion_level_changed.emit(expansion_level)
	state_changed.emit()
	return true


## Parcel ids the airport owns, in registry order.
func owned_land() -> Array[StringName]:
	return _owned_land.duplicate()


## Parcel ids that are not owned yet, in registry order.
func locked_land() -> Array[StringName]:
	return _locked_land.duplicate()


func owned_land_count() -> int:
	return _owned_land.size()


func locked_land_count() -> int:
	return _locked_land.size()


## Counts for the land panel on the HUD.
func land_summary() -> Dictionary:
	return {
		"owned": owned_land_count(),
		"locked": locked_land_count(),
		"total": owned_land_count() + locked_land_count(),
		"expansion_level": expansion_level,
	}


# --- Built items -------------------------------------------------------------


## Stores the catalogue ids of everything that has been built.
##
## The build side (a future build mode) is authoritative; this is the mirror the
## HUD and the terminal capacity read. Returns `false` and changes nothing when
## an element is not a [String] or [StringName].
func set_built_items(list: Array) -> bool:
	var items: Array[StringName] = []
	for element in list:
		if not (element is String or element is StringName):
			return false
		var item_id: String = String(element)
		if item_id.strip_edges().is_empty():
			return false
		items.append(StringName(item_id))
	if items == _built_items:
		return true
	_built_items = items
	construction_changed.emit(built_items())
	state_changed.emit()
	return true


## Catalogue ids of everything built, in the order they were recorded.
func built_items() -> Array[StringName]:
	return _built_items.duplicate()


## How many items have been built.
func built_item_count() -> int:
	return _built_items.size()


## True when [param item_id] has been built.
func has_built_item(item_id: Variant) -> bool:
	return _built_items.has(StringName(item_id))


## Stores a new expansion level. Returns `false` for a level below 1.
func set_expansion_level(p_level: int) -> bool:
	if p_level < 1:
		return false
	if p_level == expansion_level:
		return true
	expansion_level = p_level
	expansion_level_changed.emit(expansion_level)
	state_changed.emit()
	return true


# --- Snapshot ----------------------------------------------------------------


## True when the values are internally consistent (nothing negative, a name is
## set, at least one expansion level).
func is_valid() -> bool:
	if airport_name.strip_edges().is_empty():
		return false
	if balance < 0 or total_income < 0 or total_expenses < 0:
		return false
	if active_flights < 0 or passenger_count < 0 or expansion_level < 1:
		return false
	return true


## Everything the HUD shows, as plain data. Handy for debugging and for a future
## save file; the live objects stay the source of truth at runtime.
func to_dictionary() -> Dictionary:
	var gate_rows: Array = []
	for gate_state in gates:
		gate_rows.append(gate_state.to_dictionary())
	var runway_rows: Array = []
	for runway_state in runways:
		runway_rows.append(runway_state.to_dictionary())
	return {
		"airport_id": String(airport_id),
		"airport_name": airport_name,
		"balance": balance,
		"total_income": total_income,
		"total_expenses": total_expenses,
		"net_income": net_income(),
		"active_flights": active_flights,
		"passenger_count": passenger_count,
		"expansion_level": expansion_level,
		"owned_land": _owned_land.duplicate(),
		"locked_land": _locked_land.duplicate(),
		"built_items": _built_items.duplicate(),
		"gate_summary": gate_summary(),
		"runway_summary": runway_summary(),
		"land_summary": land_summary(),
		"gates": gate_rows,
		"runways": runway_rows,
	}


func _is_gate(value: Variant) -> bool:
	if value == null or not (value is Object):
		return false
	return value.get_script() == GateStateScript


func _is_runway(value: Variant) -> bool:
	if value == null or not (value is Object):
		return false
	return value.get_script() == RunwayStateScript
