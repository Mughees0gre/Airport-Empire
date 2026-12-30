extends RefCounted
class_name FlightSchedule

## A day of flights, parsed from `data/world/flight_schedule.gd`.
##
## Read-only: it answers which aircraft arrives when, what type it is, which gate
## it holds and when it leaves. It does not move an aircraft, does not change a
## [GateState] and does not decide gate assignments - the flight simulation owns
## the live day; this is the schedule data the interface and the future
## simulation read.
##
## Times are **minutes after midnight**. A flight occupies its gate for the whole
## `arrival` .. `departure` span, so two flights on one gate may not overlap;
## [method gate_conflicts] reports any that do and [method is_gate_free] answers
## for one window. Each flight also carries a passenger count, which
## [method passengers_on_ground] and [method peak_load] turn into the demand the
## terminal has to hold (see [TerminalCapacity]).

## Aircraft sizes the data may name.
const AIRCRAFT_TYPES: Array[String] = ["small", "medium", "wide"]

const DataScript = preload("res://data/world/flight_schedule.gd")

var _flights: Array = []
var _by_id: Dictionary = {}


## The schedule shipped with the sample airport.
static func build_sample() -> Variant:
	var schedule: Variant = FlightSchedule.new()
	var problems: Array = []
	schedule.parse(DataScript.flights(), problems)
	return schedule


## Parses flight rows. Anything unusable is appended to [param problems] and
## skipped. Returns `true` when nothing was reported.
func parse(specs: Array, problems: Array) -> bool:
	_flights.clear()
	_by_id.clear()
	for index in specs.size():
		var spec: Variant = specs[index]
		if not (spec is Dictionary):
			problems.append("flight %d: not a dictionary" % index)
			continue
		var flight_id: String = String(spec.get("flight_id", "")).strip_edges()
		if flight_id.is_empty():
			problems.append("flight %d: missing flight_id" % index)
			continue
		if _by_id.has(flight_id):
			problems.append("flight %s: duplicate id" % flight_id)
			continue
		var arrival: Variant = spec.get("arrival")
		var departure: Variant = spec.get("departure")
		var gate: Variant = spec.get("gate")
		if not (arrival is int) or int(arrival) < 0:
			problems.append("flight %s: arrival must be minutes after midnight" % flight_id)
			continue
		if not (departure is int):
			problems.append("flight %s: departure must be minutes after midnight" % flight_id)
			continue
		if int(departure) <= int(arrival):
			problems.append("flight %s: departure must be after arrival" % flight_id)
			continue
		if not (gate is int) or int(gate) < 0:
			problems.append("flight %s: gate must be an index" % flight_id)
			continue
		var passengers: Variant = spec.get("passengers", 0)
		if not (passengers is int) or int(passengers) < 0:
			problems.append("flight %s: passengers must be zero or more" % flight_id)
			continue
		var aircraft: String = String(spec.get("aircraft", "")).strip_edges().to_lower()
		if not AIRCRAFT_TYPES.has(aircraft):
			problems.append("flight %s: unknown aircraft '%s'" % [flight_id, aircraft])
			continue
		var flight: Dictionary = {
			"flight_id": flight_id,
			"airline": String(spec.get("airline", "")),
			"aircraft": aircraft,
			"arrival": int(arrival),
			"departure": int(departure),
			"gate": int(gate),
			"passengers": int(passengers),
		}
		_flights.append(flight)
		_by_id[flight_id] = flight
	return problems.is_empty()


## Number of flights in the schedule.
func flight_count() -> int:
	return _flights.size()


## Every flight id, in data order.
func ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for flight in _flights:
		result.append(StringName(flight["flight_id"]))
	return result


## True when the schedule knows [param flight_id].
func has_flight(flight_id: Variant) -> bool:
	return _by_id.has(String(flight_id))


## The flight for [param flight_id], or an empty dictionary.
func flight(flight_id: Variant) -> Dictionary:
	var found: Variant = _by_id.get(String(flight_id))
	if found == null:
		return {}
	return found


## The flight at [param index] in data order, or an empty dictionary.
func flight_at(index: int) -> Dictionary:
	if index < 0 or index >= _flights.size():
		return {}
	return _flights[index]


## A copy of every flight, in data order.
func flights() -> Array:
	return _flights.duplicate(true)


## Gate a flight is assigned to, or `-1` for an unknown flight.
func gate_of(flight_id: Variant) -> int:
	var found: Dictionary = flight(flight_id)
	if found.is_empty():
		return -1
	return int(found["gate"])


## Minutes a flight is on the ground, `0` for an unknown flight.
func duration_minutes(flight_id: Variant) -> int:
	var found: Dictionary = flight(flight_id)
	if found.is_empty():
		return 0
	return int(found["departure"]) - int(found["arrival"])


## Passengers the flight brings in, `0` for an unknown flight.
func passengers_of(flight_id: Variant) -> int:
	var found: Dictionary = flight(flight_id)
	if found.is_empty():
		return 0
	return int(found["passengers"])


## Passengers across the whole day.
func total_passengers() -> int:
	var total: int = 0
	for flight in _flights:
		total += int(flight["passengers"])
	return total


## How many people are in the terminal at [param minute]: every flight that is on
## the ground then, `arrival <= minute < departure`.
func passengers_on_ground(minute: int) -> int:
	var total: int = 0
	for flight in _flights:
		if int(flight["arrival"]) <= minute and minute < int(flight["departure"]):
			total += int(flight["passengers"])
	return total


## The busiest minute of the day, as `{minute: int, passengers: int}`.
##
## Demand only rises when a flight arrives, so checking each arrival minute finds
## the peak. An empty schedule reports `{minute: -1, passengers: 0}`.
func peak_load() -> Dictionary:
	var best_minute: int = -1
	var best: int = 0
	for flight in _flights:
		var minute: int = int(flight["arrival"])
		var load: int = passengers_on_ground(minute)
		if load > best:
			best = load
			best_minute = minute
	return {"minute": best_minute, "passengers": best}


## Flights assigned to [param gate_index], in data order.
func flights_at_gate(gate_index: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for flight in _flights:
		if int(flight["gate"]) == gate_index:
			result.append(flight)
	return result


## Flights assigned to any gate in [param gate_indices], in data order. Used to
## ask "which flights sit on gates that are not unlocked yet".
func flights_at_gates(gate_indices: Array) -> Array[Dictionary]:
	var wanted: Dictionary = {}
	for gate in gate_indices:
		wanted[int(gate)] = true
	var result: Array[Dictionary] = []
	for flight in _flights:
		if wanted.has(int(flight["gate"])):
			result.append(flight)
	return result


## Flights arriving in `[from_minute, to_minute)`, in data order.
func flights_between(from_minute: int, to_minute: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for flight in _flights:
		var arrival: int = int(flight["arrival"])
		if arrival >= from_minute and arrival < to_minute:
			result.append(flight)
	return result


## True when no flight occupies [param gate_index] during
## `[from_minute, to_minute)`. Touching windows (one departs as the next arrives)
## do not clash.
func is_gate_free(gate_index: int, from_minute: int, to_minute: int) -> bool:
	for flight in _flights:
		if int(flight["gate"]) != gate_index:
			continue
		var arrival: int = int(flight["arrival"])
		var departure: int = int(flight["departure"])
		if arrival < to_minute and from_minute < departure:
			return false
	return true


## Two flights sharing a gate without a gap, as readable lines. Empty when the
## data is coherent.
func gate_conflicts() -> Array[String]:
	var conflicts: Array[String] = []
	var by_gate: Dictionary = {}
	for flight in _flights:
		var gate: int = int(flight["gate"])
		if not by_gate.has(gate):
			by_gate[gate] = []
		by_gate[gate].append(flight)
	for gate in by_gate:
		var rows: Array = _sorted_by_arrival(by_gate[gate])
		for index in range(1, rows.size()):
			var previous: Dictionary = rows[index - 1]
			var current: Dictionary = rows[index]
			if int(current["arrival"]) < int(previous["departure"]):
				conflicts.append(
					(
						"gate %d: %s and %s overlap"
						% [gate, String(previous["flight_id"]), String(current["flight_id"])]
					)
				)
	return conflicts


## Checks the schedule itself. With [param gate_count] >= 0 every gate index must
## exist. Returns an empty list when the data is coherent.
func validate(gate_count: int = -1) -> Array[String]:
	var problems: Array[String] = []
	for flight in _flights:
		if gate_count >= 0 and int(flight["gate"]) >= gate_count:
			problems.append(
				"flight %s uses gate %d, which does not exist (gate count %d)"
				% [String(flight["flight_id"]), int(flight["gate"]), gate_count]
			)
		if int(flight["departure"]) <= int(flight["arrival"]):
			problems.append("flight %s departs before it arrives" % String(flight["flight_id"]))
		if not AIRCRAFT_TYPES.has(String(flight["aircraft"])):
			problems.append("flight %s has an unknown aircraft" % String(flight["flight_id"]))
	for conflict in gate_conflicts():
		problems.append(conflict)
	return problems


## The schedule as plain rows, the shape [method parse] accepts. Used by the save
## file so a schedule can be stored and read back.
func to_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for flight in _flights:
		rows.append(flight.duplicate(true))
	return rows


## `"07:00"` for 420. Minutes outside one day wrap, so -1 reads `"23:59"`.
static func time_label(minutes: int) -> String:
	var day: int = 1440
	var wrapped: int = ((minutes % day) + day) % day
	return "%s:%s" % [str(int(wrapped / 60.0)).pad_zeros(2), str(wrapped % 60).pad_zeros(2)]


## Arrival-order copy of [param rows], without a sort Callable so the order is
## stable and readable.
static func _sorted_by_arrival(rows: Array) -> Array:
	var result: Array = []
	for row in rows:
		var at: int = result.size()
		for index in result.size():
			if int(row["arrival"]) < int(result[index]["arrival"]):
				at = index
				break
		result.insert(at, row)
	return result
