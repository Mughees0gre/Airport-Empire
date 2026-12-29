extends RefCounted
class_name SampleAirport

## Builds the placeholder airport the interface layer can display before any
## backend exists: an [AirportState] full of sample values, a [LandRegistry]
## full of sample parcels, and an [AirportWorld] that keeps the two in step.
##
## [b]Every money figure is a placeholder.[/b] Balance, income, expenses and
## all parcel prices are invented sample values for the interface layer to lay
## out against; the economy service owns the real numbers when it exists.
##
## The numbers come from `data/world/airport_layout.gd`; this class only turns
## that data into objects. Unknown status or enum names are reported by
## [method parse_problems] instead of being silently guessed, so bad data is a
## test failure rather than a strange screen.
##
## [codeblock]
## var world = SampleAirport.build_world()
## print(world.state.airport_name)        # International Airport
## print(world.registry.parcel_count())   # 7
## [/codeblock]

const LayoutScript = preload("res://data/world/airport_layout.gd")
const AirportStateScript = preload("res://scripts/world/airport_state.gd")
const AirportWorldScript = preload("res://scripts/world/airport_world.gd")
const GateStateScript = preload("res://scripts/world/gate_state.gd")
const LandParcelScript = preload("res://scripts/world/land_parcel.gd")
const LandRegistryScript = preload("res://scripts/world/land_registry.gd")
const RunwayStateScript = preload("res://scripts/world/runway_state.gd")


## The full sample world. With [param with_placeholder_economy] the land
## purchases work out of the box, using the documented placeholder validator.
static func build_world(with_placeholder_economy: bool = true) -> Variant:
	var world = AirportWorldScript.new(build_state(), build_registry())
	if with_placeholder_economy:
		world.attach_placeholder_economy()
	return world


## Only the airport mirror, with gates and runways but without land (land is
## filled in by [AirportWorld] when a registry is attached).
static func build_state() -> Variant:
	return _make_state([])


## Only the land registry, filled with the sample parcels.
static func build_registry() -> Variant:
	var registry = LandRegistryScript.new()
	registry.add_parcels(_make_parcels(LayoutScript.parcels(), []))
	return registry


## Every parcel described by the data file, as [LandParcel] objects.
static func build_parcels() -> Array:
	return _make_parcels(LayoutScript.parcels(), [])


## Turns raw parcel dictionaries into [LandParcel] objects.
##
## Anything that cannot be parsed (missing id, duplicate id, unknown ownership or
## development name, negative price) is reported into [param problems] instead of
## being guessed. Exposed so tests and tools can load a layout other than the
## shipped one; [method build_parcels] uses it on the shipped data.
static func parse_parcels(specs: Array, problems: Array) -> Array:
	return _make_parcels(specs, problems)


## Every gate described by the data file, as [GateState] objects.
static func build_gates() -> Array:
	return _make_gates([])


## Every runway described by the data file, as [RunwayState] objects.
static func build_runways() -> Array:
	return _make_runways([])


## Names in the data file that could not be parsed, as human-readable problems.
## An empty list means the sample data is loadable as written.
static func parse_problems() -> Array[String]:
	var problems: Array[String] = []
	_make_state(problems)
	_make_parcels(LayoutScript.parcels(), problems)
	return problems


# --- Internals ---------------------------------------------------------------


static func _make_state(problems: Array) -> Variant:
	var info: Dictionary = LayoutScript.airport()
	var state = AirportStateScript.new()

	var id_text: String = String(info.get("id", ""))
	if id_text.strip_edges().is_empty():
		problems.append("airport: missing id")
	state.airport_id = StringName(id_text)

	var name_text: String = String(info.get("name", ""))
	if name_text.strip_edges().is_empty():
		problems.append("airport: missing name")
	state.airport_name = name_text

	var balance: int = int(info.get("balance", -1))
	var income: int = int(info.get("total_income", -1))
	var expenses: int = int(info.get("total_expenses", -1))
	if not state.set_financials(balance, income, expenses):
		problems.append("airport: financial values must be zero or more")

	var active_flights: int = int(info.get("active_flights", 0))
	var passengers: int = int(info.get("passenger_count", 0))
	if not state.set_flight_activity(active_flights, passengers):
		problems.append("airport: flight counters must be zero or more")

	if not state.set_expansion_level(int(info.get("expansion_level", 1))):
		problems.append("airport: expansion level must be at least 1")

	state.set_gates(_make_gates(problems))
	state.set_runways(_make_runways(problems))
	return state


static func _make_gates(problems: Array) -> Array:
	var gates: Array = []
	var specs: Array[Dictionary] = LayoutScript.gates()
	for index in specs.size():
		var spec: Dictionary = specs[index]
		var status_text: String = String(spec.get("status", ""))
		var status: int = GateStateScript.status_from_string(status_text)
		if status < 0:
			problems.append("gate %d: unknown status '%s'" % [index, status_text])
			status = GateStateScript.Status.LOCKED
		var gate = GateStateScript.new()
		gate.gate_index = index
		gate.status = status
		gate.flight_id = StringName(String(spec.get("flight_id", "")))
		gate.aircraft_type = StringName(String(spec.get("aircraft_type", "")))
		gates.append(gate)
	return gates


static func _make_runways(problems: Array) -> Array:
	var runways: Array = []
	var specs: Array[Dictionary] = LayoutScript.runways()
	for index in specs.size():
		var spec: Dictionary = specs[index]
		var status_text: String = String(spec.get("status", ""))
		var status: int = RunwayStateScript.status_from_string(status_text)
		if status < 0:
			problems.append("runway %d: unknown status '%s'" % [index, status_text])
			status = RunwayStateScript.Status.CLOSED
		var runway = RunwayStateScript.new()
		runway.runway_index = index
		runway.display_name = String(spec.get("display_name", ""))
		runway.status = status
		runway.active_flight_id = StringName(String(spec.get("active_flight_id", "")))
		runways.append(runway)
	return runways


static func _make_parcels(specs: Array, problems: Array) -> Array:
	var parcels: Array = []
	var seen: Dictionary = {}
	for index in specs.size():
		var spec: Dictionary = specs[index]
		var id_text: String = String(spec.get("id", ""))
		if id_text.strip_edges().is_empty():
			problems.append("parcel %d: missing id" % index)
			continue
		if seen.has(id_text):
			problems.append("parcel %s: duplicate id" % id_text)
			continue
		seen[id_text] = true

		var parcel = LandParcelScript.new()
		parcel.id = StringName(id_text)

		parcel.display_name = String(spec.get("display_name", ""))
		if parcel.display_name.strip_edges().is_empty():
			problems.append("%s: missing display name" % id_text)
		parcel.description = String(spec.get("description", ""))
		parcel.position = spec.get("position", Vector3.ZERO)
		parcel.size = spec.get("size", Vector2.ONE)

		parcel.purchase_price = int(spec.get("price", -1))
		if parcel.purchase_price < 0:
			problems.append("%s: price must be zero or more" % id_text)

		var ownership_text: String = String(spec.get("ownership", ""))
		var ownership: int = LandParcelScript.ownership_from_string(ownership_text)
		if ownership < 0:
			problems.append("%s: unknown ownership '%s'" % [id_text, ownership_text])
			ownership = LandParcelScript.Ownership.LOCKED
		parcel.ownership = ownership

		var development_text: String = String(spec.get("development", ""))
		var development: int = LandParcelScript.development_from_string(development_text)
		if development < 0:
			problems.append("%s: unknown development '%s'" % [id_text, development_text])
			development = LandParcelScript.DevelopmentType.APRON
		parcel.development_type = development

		parcel.is_core = bool(spec.get("core", false))
		parcel.min_expansion_level = int(spec.get("min_expansion_level", 1))
		for neighbour in spec.get("neighbours", []):
			parcel.neighbours.append(StringName(String(neighbour)))
		for required in spec.get("requires", []):
			parcel.requires_parcels.append(StringName(String(required)))

		parcels.append(parcel)
	return parcels
