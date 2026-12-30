extends SceneTree

## Headless tests for the world data layer: airport state, land parcels, the
## purchase contract and the sample data.
##
## Run from the project root:
## [codeblock]
## godot --headless --path . --script tests/test_world_data.gd
## [/codeblock]
## Exit code 0 means every check passed; 1 means at least one failed.
##
## [b]Load errors fail the run.[/b] Before any case runs, every script this
## suite depends on is checked: a script that did not load, that is not a
## [Script], or that cannot be instantiated (which is what a compile error looks
## like from the outside) is recorded as a failure, so a broken script can never
## print PASS. The run also fails when the sample world does not build or when
## fewer cases ran than expected.
##
## [b]A case that dies fails the run.[/b] Every case ends with `_done()`; if a
## script error stops a case before that marker, the harness records a failure
## instead of letting the rest of the case be skipped silently. Dictionary keys
## are read through `_value()` / `_require_keys()`, so a missing key is a normal
## failing check rather than an engine error.
##
## The suite uses the public API only and takes its expected values from the
## sample layout, never from magic numbers where the data can answer.

const AirportStateScript = preload("res://scripts/world/airport_state.gd")
const AirportStateStoreScript = preload("res://scripts/world/airport_state_store.gd")
const BuildCatalogueScript = preload("res://scripts/world/build_catalogue.gd")
const ExpansionRulesScript = preload("res://scripts/world/expansion_rules.gd")
const FlightScheduleScript = preload("res://scripts/world/flight_schedule.gd")
const TerminalCapacityScript = preload("res://scripts/world/terminal_capacity.gd")
const GateStateScript = preload("res://scripts/world/gate_state.gd")
const HudFormatterScript = preload("res://scripts/world/hud_formatter.gd")
const LandParcelScript = preload("res://scripts/world/land_parcel.gd")
const LandRegistryScript = preload("res://scripts/world/land_registry.gd")
const LayoutScript = preload("res://data/world/airport_layout.gd")
const RunwayStateScript = preload("res://scripts/world/runway_state.gd")
const SampleAirportScript = preload("res://scripts/world/sample_airport.gd")

## Number of cases [_init] registers. A short run is a failure.
const EXPECTED_CASES: int = 33

var _checks: int = 0
var _failures: int = 0
var _cases: int = 0
var _current_case: String = ""
var _case_completions: int = 0
var _scripts_ok: bool = true

var _purchase_events: Array = []
var _rejection_events: Array = []
var _ownership_events: Array = []
var _expansion_events: Array = []


func _init() -> void:
	print("World data headless tests")
	print("Engine: Godot %s" % Engine.get_version_info()["string"])
	print("")

	_preflight()
	_check_equal(
		_sample_world_built(), true, "the sample world builds before any case runs"
	)

	_run_case("parcel layout", _case_parcel_layout)
	_run_case("bad input", _case_bad_input)
	_run_case("sample data parses", _case_sample_data_parses)
	_run_case("airport placeholder values", _case_airport_placeholder_values)
	_run_case("state snapshot", _case_state_snapshot)
	_run_case("state rejects bad values", _case_state_rejects_bad_values)
	_run_case("gate layout", _case_gate_layout)
	_run_case("gate and runway updates", _case_gate_and_runway_updates)
	_run_case("parcel identification", _case_parcel_identification)
	_run_case("parcel fields", _case_parcel_fields)
	_run_case("parcel outline", _case_parcel_outline)
	_run_case("parcel lookup by position", _case_parcel_lookup)
	_run_case("expansion rules", _case_expansion_rules)
	_run_case("build catalogue", _case_build_catalogue)
	_run_case("flight schedule", _case_flight_schedule)
	_run_case("terminal capacity", _case_terminal_capacity)
	_run_case("initial ownership", _case_initial_ownership)
	_run_case("locked and available", _case_locked_and_available)
	_run_case("selection view", _case_selection_view)
	_run_case("purchase success", _case_purchase_success)
	_run_case("duplicate purchase", _case_duplicate_purchase)
	_run_case("insufficient funds", _case_insufficient_funds)
	_run_case("no economy service", _case_no_economy_service)
	_run_case("invalid purchase requests", _case_invalid_purchase_requests)
	_run_case("requirements gate a purchase", _case_requirements_gate_purchase)
	_run_case("ownership changes", _case_ownership_changes)
	_run_case("data consistency", _case_data_consistency)
	_run_case("expansion level tracks ownership", _case_expansion_level_tracking)
	_run_case("summary counters", _case_summary_counters)
	_run_case("hud formatter", _case_hud_formatter)
	_run_case("state save and load", _case_state_save_round_trip)
	_run_case("state load failures", _case_state_load_failures)
	_run_case("schedule save and load", _case_schedule_save_and_load)

	_report()
	quit(_exit_code())


# --- Cases -------------------------------------------------------------------


func _case_parcel_layout() -> void:
	var registry = SampleAirportScript.build_registry()
	var core = registry.get_parcel(_core_parcel_id(registry))
	_check(core != null, "the core parcel exists")

	var landmarks: Array[Dictionary] = LayoutScript.landmarks()
	_check_equal(landmarks.size(), 3, "terminal, apron and runway are described")

	var runway_z: float = 0.0
	var terminal_z: float = 0.0
	var apron_z: float = 0.0
	for landmark in landmarks:
		var kind: String = String(landmark["kind"])
		var centre: Vector3 = landmark["position"]
		var footprint: Vector2 = landmark["size"]
		_check(_inside(centre, footprint, core), "%s lies inside the core parcel" % kind)
		_check(footprint.x > 0.0 and footprint.y > 0.0, "%s has a footprint" % kind)
		match kind:
			"runway":
				runway_z = centre.z
			"terminal":
				terminal_z = centre.z
			"apron":
				apron_z = centre.z

	_check(absf(runway_z - 92.0) <= 2.0, "the runway is near z = +92 (got %.1f)" % runway_z)
	_check(runway_z > 0.0, "the runway is on the airside (+Z)")
	_check(terminal_z < apron_z, "the apron is airside of the terminal")
	_check(apron_z < runway_z, "the runway is beyond the apron")

	var ids: Array[StringName] = registry.parcel_ids()
	for first in ids.size():
		for second in range(first + 1, ids.size()):
			var a = registry.get_parcel(ids[first])
			var b = registry.get_parcel(ids[second])
			_check(not _overlaps(a, b), "%s and %s do not overlap" % [String(a.id), String(b.id)])

	for parcel_id in ids:
		var parcel = registry.get_parcel(parcel_id)
		if parcel.is_core:
			continue
		_check(not _overlaps(parcel, core), "%s stays outside the core" % String(parcel.id))
	_done()


func _case_bad_input() -> void:
	var world = _make_world()
	var registry = world.registry

	# 1. Unknown parcel.
	_check(registry.get_parcel(&"parcel_moon") == null, "unknown parcel is not found")
	_check_equal(registry.ownership_of(&"parcel_moon"), -1, "unknown parcel has no owner")
	_check(registry.parcel_view(&"parcel_moon").is_empty(), "unknown parcel has no view")
	_check_equal(
		registry.request_purchase(&"parcel_moon"),
		LandRegistryScript.PurchaseResult.UNKNOWN_PARCEL,
		"unknown parcel cannot be bought"
	)

	# 2. Buying the same parcel twice.
	_check_equal(
		registry.request_purchase(&"west_fuel"), LandRegistryScript.PurchaseResult.OK, "fuel bought"
	)
	var balance_after: int = world.state.balance
	_check_equal(
		registry.request_purchase(&"west_fuel"),
		LandRegistryScript.PurchaseResult.ALREADY_OWNED,
		"a second purchase of the same parcel is refused"
	)
	_check_equal(world.state.balance, balance_after, "the duplicate charged nothing")
	_check_equal(_purchase_events.size(), 1, "only one purchase signal")
	_check_equal(
		registry.ownership_of(&"west_fuel"), LandParcelScript.Ownership.OWNED, "it is still owned"
	)

	# 3. Not enough money.
	world.state.set_financials(10, world.state.total_income, world.state.total_expenses)
	var rejections_before: int = _rejection_events.size()
	_check_equal(
		registry.request_purchase(&"ne_cargo"),
		LandRegistryScript.PurchaseResult.INSUFFICIENT_FUNDS,
		"an unaffordable parcel is refused"
	)
	_check_equal(world.state.balance, 10, "the refused purchase charged nothing")
	_check(registry.is_available(&"ne_cargo"), "the parcel is still on offer")
	_check_equal(_rejection_events.size(), rejections_before + 1, "the refusal was reported")

	# 4. Unmet requirement.
	_check(not registry.requirements_met(&"north_strip"), "the strip has unmet requirements")
	_check_equal(
		registry.blocked_code(&"north_strip"),
		LandRegistryScript.PurchaseResult.REQUIREMENTS_UNMET,
		"blocked for unmet requirements"
	)
	_check_equal(
		registry.request_purchase(&"north_strip"),
		LandRegistryScript.PurchaseResult.REQUIREMENTS_UNMET,
		"an unmet requirement refuses the purchase"
	)

	# 5. Duplicate id when adding data.
	var count: int = registry.parcel_count()
	var used = registry.get_parcel(&"ne_cargo")
	_check(not registry.add_parcel(used), "a second parcel with an existing id is refused")
	_check_equal(registry.parcel_count(), count, "the registry did not grow")
	_check(not registry.add_parcel(null), "a null parcel is refused")
	_check(not registry.add_parcel({"id": "made_up"}), "a dictionary is not a parcel")

	var blank = LandParcelScript.new()
	blank.id = &""
	_check(not registry.add_parcel(blank), "a parcel without an id is refused")
	_check_equal(registry.parcel_count(), count, "the registry is still the same size")

	# The data loader reports duplicate ids instead of silently dropping one.
	var specs: Array = LayoutScript.parcels().duplicate(true)
	specs.append(specs[0])
	var problems: Array[String] = []
	var parsed: Array = SampleAirportScript.parse_parcels(specs, problems)
	_check_equal(parsed.size(), LayoutScript.parcels().size(), "the duplicate parcel was dropped")
	_check(_mentions(problems, "duplicate id"), "the duplicate id was reported")
	_done()


func _case_sample_data_parses() -> void:
	var problems: Array[String] = SampleAirportScript.parse_problems()
	_check_equal(problems.size(), 0, "every status and enum name in the data parses")
	for problem in problems:
		_check(false, "parse problem: %s" % problem)

	_check_equal(SampleAirportScript.build_gates().size(), LayoutScript.gates().size(), "gates")
	_check_equal(
		SampleAirportScript.build_runways().size(), LayoutScript.runways().size(), "runways"
	)
	_check_equal(
		SampleAirportScript.build_parcels().size(),
		LayoutScript.parcels().size(),
		"parcels"
	)

	var registry = SampleAirportScript.build_registry()
	_check_equal(registry.parcel_count(), LayoutScript.parcels().size(), "registry size")
	var data_problems: Array[String] = registry.validate_data()
	for problem in data_problems:
		_check(false, "data problem: %s" % problem)
	_check_equal(data_problems.size(), 0, "sample data is consistent")
	_done()


func _case_airport_placeholder_values() -> void:
	var world = _make_world()
	var state = world.state

	_check_equal(state.airport_name, "International Airport", "airport name")
	_check_equal(String(state.airport_id), "apt_main", "airport id")
	_check(state.balance > 0, "balance is a positive placeholder")
	_check(state.total_income > 0, "income is a positive placeholder")
	_check(state.total_expenses > 0, "expenses are a positive placeholder")
	_check_equal(
		state.net_income(),
		state.total_income - state.total_expenses,
		"net income is income minus expenses"
	)
	_check_equal(state.net_income(), state.balance, "sample balance matches its own books")
	_check(state.active_flights > 0, "active flights placeholder")
	_check(state.passenger_count > 0, "passenger placeholder")
	_check(state.expansion_level >= 1, "expansion level starts at 1 or more")
	_check_equal(
		state.expansion_level, world.registry.expansion_level(), "state level follows the registry"
	)

	_check_equal(state.gate_count(), LayoutScript.gates().size(), "gate count")
	_check_equal(state.runway_count(), LayoutScript.runways().size(), "runway count")
	_check(bool(state.gate(0).is_occupied()), "gate 0 is occupied")
	_check(bool(state.gate(1).is_occupied()), "gate 1 is occupied")
	_check(bool(state.gate(2).is_locked()), "gate 2 is locked")
	_check(bool(state.gate(4).is_locked()), "gate 4 is locked")
	_check_equal(String(state.gate(0).flight_id), "FL001", "gate 0 shows its flight")
	_check(state.gate(99) == null, "unknown gate is null")
	_check(state.runway(99) == null, "unknown runway is null")
	_check(bool(state.runway(0).is_operational()), "runway 0 is operational")
	_check(not bool(state.runway(1).is_operational()), "runway 1 is not operational")
	_check(state.is_valid(), "state is valid")
	_check_equal(state.free_gate_count(), 0, "both working gates are occupied")
	_check_equal(state.occupied_gate_count(), 2, "two occupied gates")
	_check_equal(state.working_gate_count(), 2, "two working gates")
	_check_equal(state.locked_gate_count(), 4, "four locked gates")
	_check_equal(state.operational_runway_count(), 1, "one operational runway")
	_done()


func _case_state_snapshot() -> void:
	var world = _make_world()
	var snapshot: Dictionary = world.state.to_dictionary()

	for key in [
		"airport_id",
		"airport_name",
		"balance",
		"total_income",
		"total_expenses",
		"net_income",
		"active_flights",
		"passenger_count",
		"expansion_level",
		"owned_land",
		"locked_land",
		"built_items",
		"gate_summary",
		"runway_summary",
		"land_summary",
		"gates",
		"runways",
	]:
		_check(snapshot.has(key), "snapshot has %s" % key)

	_check_equal(int(snapshot["balance"]), world.state.balance, "snapshot balance")
	_check_equal(int(snapshot["net_income"]), world.state.net_income(), "snapshot net income")
	var gates: Array = snapshot["gates"]
	_check_equal(gates.size(), world.state.gate_count(), "snapshot gates")
	var runways: Array = snapshot["runways"]
	_check_equal(runways.size(), world.state.runway_count(), "snapshot runways")
	_check_equal(snapshot["built_items"].size(), 0, "nothing is built at the start")
	var land: Dictionary = snapshot["land_summary"]
	_check_equal(
		int(land["owned"]) + int(land["locked"]),
		world.registry.parcel_count(),
		"owned plus locked covers every parcel"
	)
	_done()


func _case_state_rejects_bad_values() -> void:
	var state = SampleAirportScript.build_state()
	var balance: int = state.balance
	var income: int = state.total_income
	var expenses: int = state.total_expenses

	_check(not state.set_financials(-1, income, expenses), "negative balance refused")
	_check(not state.set_financials(balance, -1, expenses), "negative income refused")
	_check(not state.set_financials(balance, income, -1), "negative expenses refused")
	_check_equal(state.balance, balance, "balance untouched")
	_check_equal(state.total_income, income, "income untouched")
	_check_equal(state.total_expenses, expenses, "expenses untouched")

	_check(not state.set_flight_activity(-1), "negative flight count refused")
	_check(not state.set_flight_activity(1, -2), "negative passenger count refused")
	_check(not state.set_expansion_level(0), "expansion level 0 refused")
	_check(not state.set_land([], [], 0), "land level 0 refused")
	_check(not state.set_gates([{"status": 0}]), "plain dictionaries are not gates")
	_check(not state.set_runways(["runway"]), "strings are not runways")
	_check(not state.set_gate_status(99, GateStateScript.Status.FREE), "unknown gate refused")
	_check(not state.set_gate_status(0, 99), "unknown gate status refused")
	_check(not state.set_runway_status(0, 99), "unknown runway status refused")
	_check_equal(state.gate_count(), LayoutScript.gates().size(), "gates unchanged")
	_done()


func _case_gate_layout() -> void:
	var world = _make_world()
	var state = world.state

	_check_equal(state.gate_count(), 6, "six gates are described")
	_check_equal(state.working_gate_count(), 2, "the hero slice has two working gates")
	_check_equal(state.locked_gate_count(), 4, "every later gate is locked")

	for index in state.gate_count():
		var gate = state.gate(index)
		if index < 2:
			_check(not bool(gate.is_locked()), "gate %d is working" % index)
			_check(bool(gate.is_usable()), "gate %d can take an aircraft" % index)
		else:
			_check(bool(gate.is_locked()), "gate %d is locked" % index)
			_check(not bool(gate.is_usable()), "gate %d cannot be used yet" % index)

	var summary: Dictionary = state.gate_summary()
	_check_equal(int(summary["total"]), 6, "summary total")
	_check_equal(int(summary["working"]), 2, "summary working")
	_check_equal(int(summary["free"]), 0, "summary free")
	_check_equal(int(summary["occupied"]), 2, "summary occupied")
	_check_equal(int(summary["locked"]), 4, "summary locked")
	_done()


func _case_gate_and_runway_updates() -> void:
	var world = _make_world()
	var state = world.state
	var working_before: int = state.working_gate_count()

	_check(
		state.set_gate_status(2, GateStateScript.Status.FREE),
		"a locked gate can be opened"
	)
	_check(bool(state.gate(2).is_free()), "gate 2 is free")
	_check_equal(state.working_gate_count(), working_before + 1, "working gate count rose")
	_check_equal(state.locked_gate_count(), 3, "one gate fewer is locked")

	_check(
		state.set_gate_status(2, GateStateScript.Status.OCCUPIED, &"FL009", &"small"),
		"gate 2 can be occupied"
	)
	_check(bool(state.gate(2).is_occupied()), "gate 2 is occupied")
	_check_equal(String(state.gate(2).flight_id), "FL009", "gate 2 keeps the flight id")
	_check_equal(state.free_gate_count(), 0, "no gate is free again")

	_check(state.set_runway_status(1, RunwayStateScript.Status.OPEN), "runway 1 can open")
	_check(bool(state.runway(1).is_operational()), "runway 1 is operational again")
	_check_equal(state.operational_runway_count(), 2, "both runways operational")
	_done()


func _case_parcel_identification() -> void:
	var registry = SampleAirportScript.build_registry()
	var ids: Array[StringName] = registry.parcel_ids()

	_check_equal(ids.size(), LayoutScript.parcels().size(), "every parcel is registered")
	var unique: Dictionary = {}
	for parcel_id in ids:
		unique[String(parcel_id)] = true
		_check(registry.has_parcel(parcel_id), "%s is registered" % String(parcel_id))
	_check_equal(unique.size(), ids.size(), "ids are unique")

	var cargo = registry.get_parcel(&"ne_cargo")
	_check(cargo != null, "parcel found by StringName id")
	_check_equal(cargo.display_name, "Northeast Cargo Yard", "parcel name")
	_check(registry.get_parcel("ne_cargo") != null, "parcel found by plain String id")
	_check(registry.get_parcel(&"parcel_moon") == null, "unknown id returns null")
	_check(not registry.has_parcel(&"parcel_moon"), "unknown id is not registered")
	_check_equal(registry.ownership_of(&"parcel_moon"), -1, "unknown ownership is -1")
	_done()


func _case_parcel_fields() -> void:
	var registry = SampleAirportScript.build_registry()
	var core_count: int = 0
	for parcel_id in registry.parcel_ids():
		var parcel = registry.get_parcel(parcel_id)
		_check(not String(parcel.id).is_empty(), "parcel id is set")
		_check(not parcel.display_name.strip_edges().is_empty(), "parcel name is set")
		_check(parcel.size.x > 0.0 and parcel.size.y > 0.0, "parcel has a footprint")
		_check(parcel.purchase_price >= 0, "parcel price is zero or more")
		_check(parcel.footprint_area() > 0.0, "parcel area is positive")
		_check_equal(parcel.position.y, 0.0, "parcel sits on the ground plane")
		_check(
			parcel.development_label() != "Unknown",
			"%s has a known development type" % String(parcel.id)
		)
		_check(
			parcel.ownership_label() != "Unknown",
			"%s has a known ownership" % String(parcel.id)
		)
		_check(not parcel.neighbours.is_empty(), "parcel has neighbours")
		if parcel.is_core:
			core_count += 1
			_check_equal(parcel.purchase_price, 0, "core land is free")
			_check(parcel.is_owned(), "core land is owned from the start")
		else:
			_check(parcel.purchase_price > 0, "expansion land has a price")
	_check_equal(core_count, 1, "exactly one core parcel")
	_done()


func _case_parcel_outline() -> void:
	var registry = SampleAirportScript.build_registry()

	for parcel_id in registry.parcel_ids():
		var parcel = registry.get_parcel(parcel_id)
		var corners: Array[Vector3] = parcel.outline_corners()
		_check_equal(corners.size(), 4, "%s has four corners" % String(parcel_id))

		var half: Vector2 = parcel.size * 0.5
		var min_x: float = parcel.position.x - half.x
		var max_x: float = parcel.position.x + half.x
		var min_z: float = parcel.position.z - half.y
		var max_z: float = parcel.position.z + half.y

		_check_equal(corners[0], Vector3(min_x, parcel.position.y, min_z), "first corner")
		_check_equal(corners[1], Vector3(max_x, parcel.position.y, min_z), "second corner")
		_check_equal(corners[2], Vector3(max_x, parcel.position.y, max_z), "third corner")
		_check_equal(corners[3], Vector3(min_x, parcel.position.y, max_z), "fourth corner")
		for corner in corners:
			_check_equal(corner.y, 0.0, "corner sits on the ground plane")
			_check(parcel.contains_point(corner.x, corner.z), "a corner is inside its parcel")
		var data: Dictionary = parcel.to_dictionary()
		var outline = _value(data, "outline", "%s.to_dictionary()" % String(parcel_id))
		_check(outline is Array, "%s outline is an array" % String(parcel_id))
		if outline is Array:
			_check_equal(int(outline.size()), 4, "outline is in the data")
			_check_equal(outline[0], corners[0], "outline starts at the first corner")

	var core = registry.get_parcel(&"core_terminal")
	for landmark in LayoutScript.landmarks():
		var centre: Vector3 = landmark["position"]
		_check(
			core.contains_point(centre.x, centre.z),
			"%s is inside the core parcel" % String(landmark["kind"])
		)

	# Outside points.
	_check(not core.contains_point(0.0, 151.0), "a point beyond the core is outside it")
	_check(not core.contains_point(-351.0, 0.0), "a point west of the core is outside it")

	# The outline belongs to to_dictionary(); requirements() stays as documented.
	var requirements: Dictionary = core.requirements()
	_check_equal(requirements.size(), 2, "requirements() has its two keys")
	_check(not requirements.has("outline"), "requirements() does not carry the outline")

	var view: Dictionary = registry.parcel_view(&"ne_cargo")
	var view_outline = _value(view, "outline", "parcel_view()")
	_check(view_outline is Array, "the selection view carries an outline")
	if view_outline is Array:
		_check_equal(int(view_outline.size()), 4, "the selection view outline has four corners")
	_done()


func _case_parcel_lookup() -> void:
	var registry = SampleAirportScript.build_registry()

	for parcel_id in registry.parcel_ids():
		var parcel = registry.get_parcel(parcel_id)
		var found = registry.parcel_at(parcel.position.x, parcel.position.z)
		_check(found != null, "%s is found at its centre" % String(parcel_id))
		if found != null:
			_check_equal(String(found.id), String(parcel_id), "the centre selects the right parcel")

		var corners: Array[Vector3] = parcel.outline_corners()
		for corner in corners:
			var by_corner = registry.parcel_at(corner.x, corner.z)
			_check(by_corner != null, "a corner of %s selects a parcel" % String(parcel_id))
			if by_corner != null:
				_check_equal(String(by_corner.id), String(parcel_id), "borders belong to the parcel")

	# The runway sits on the core parcel, not in a gap.
	var runway = registry.parcel_at(0.0, 92.0)
	_check(runway != null, "the runway point is on a parcel")
	if runway != null:
		_check_equal(String(runway.id), "core_terminal", "the runway is inside the core parcel")

	# Gaps between parcels return nothing.
	_check(registry.parcel_at(425.0, 0.0) == null, "the gap east of the core is empty")
	_check(registry.parcel_at(0.0, 205.0) == null, "the gap north of the core is empty")
	_check(registry.parcel_at(0.0, -1000.0) == null, "far away is empty")
	_check(registry.parcel_at(-1000.0, 1000.0) == null, "far away diagonally is empty")
	_done()


func _case_expansion_rules() -> void:
	var world = _make_world()
	var registry = world.registry
	var state = world.state

	var rules = ExpansionRulesScript.build_sample()
	_check_equal(rules.rule_count(), 7, "one expansion rule per parcel")
	_check_equal(
		rules.parcel_ids().size(), registry.parcel_count(), "every parcel has a rule"
	)
	_check_equal(rules.validate(registry, state.gate_count()).size(), 0, "the sample rules are valid")

	# The airport starts with the core terminal and the northwest apron.
	var initial: Array = registry.owned_ids()
	_check(initial.has(&"nw_apron"), "the northwest apron is owned from the start")
	_check_equal(str(rules.unlocked_gates(initial)), str([0, 1]), "only gates 0 and 1 start unlocked")
	_check_equal(
		str(rules.locked_gates(initial, state.gate_count())),
		str([2, 3, 4, 5]),
		"gates 2-5 start locked"
	)
	_check(rules.is_gate_unlocked(1, initial), "gate 1 is unlocked")
	_check(not rules.is_gate_unlocked(2, initial), "gate 2 is not unlocked yet")
	_check_equal(str(rules.gates_for(&"nw_apron")), str([]), "the apron unlocks no gates of its own")
	_check_equal(
		str(rules.gates_for(&"ne_cargo")), str([2, 3]), "the cargo yard unlocks gates 2 and 3"
	)
	_check_equal(
		str(rules.gates_for(&"north_strip")), str([4, 5]), "the northern strip unlocks gates 4 and 5"
	)

	# The rules and the gate list agree at the start of the game.
	for gate_index in state.gate_count():
		var gate = state.gate(gate_index)
		_check_equal(
			gate.is_locked(),
			not rules.is_gate_unlocked(gate_index, initial),
			"gate %d matches the expansion rules" % gate_index
		)

	# Buying the cargo yard opens its stands. set_ownership() returns a
	# PurchaseResult, and OK is 0 - so it must be compared, never used as a bool.
	_check_equal(
		registry.set_ownership(&"ne_cargo", LandParcelScript.Ownership.OWNED),
		LandRegistryScript.PurchaseResult.OK,
		"the cargo yard can be marked owned"
	)
	var after_cargo: Array = registry.owned_ids()
	_check_equal(
		str(rules.unlocked_gates(after_cargo)),
		str([0, 1, 2, 3]),
		"buying the cargo yard unlocks two more gates"
	)
	_check_equal(
		str(rules.locked_gates(after_cargo, state.gate_count())), str([4, 5]), "gates 4 and 5 stay locked"
	)

	# Buying everything opens everything.
	for parcel_id in registry.parcel_ids():
		registry.set_ownership(parcel_id, LandParcelScript.Ownership.OWNED)
	var all_owned: Array = registry.owned_ids()
	_check_equal(
		str(rules.unlocked_gates(all_owned)),
		str([0, 1, 2, 3, 4, 5]),
		"owning every parcel unlocks every gate"
	)
	_check_equal(
		rules.locked_gates(all_owned, state.gate_count()).size(), 0, "no gate stays locked"
	)
	_check_equal(
		rules.unlocked_areas(all_owned).size(),
		rules.unlocked_areas(initial).size() + 8,
		"each bought parcel adds its areas"
	)

	# Every gate is claimed exactly once and every area sits inside its parcel.
	for gate_index in state.gate_count():
		_check(rules.has_gate_rule(gate_index), "gate %d is claimed by a rule" % gate_index)
		_check(
			rules.gate_parcel(gate_index) != &"", "gate %d names its parcel" % gate_index
		)
	_check(not rules.has_gate_rule(state.gate_count()), "no rule claims a gate that does not exist")
	_check_equal(str(rules.gate_parcel(0)), str(&"core_terminal"), "gate 0 belongs to the core")

	for parcel_id in rules.parcel_ids():
		var parcel = registry.get_parcel(parcel_id)
		_check(parcel != null, "rule parcel %s exists" % String(parcel_id))
		var areas: Array[Dictionary] = rules.areas_for(parcel_id)
		_check(areas.size() > 0, "%s unlocks at least one area" % String(parcel_id))
		for area in areas:
			var size: Vector2 = area["size"]
			_check(size.x > 0.0 and size.y > 0.0, "area %s has a footprint" % String(area["id"]))
			for corner in ExpansionRulesScript.area_corners(area):
				_check(
					parcel.contains_point(corner.x, corner.z),
					"area %s sits inside %s" % [String(area["id"]), String(parcel_id)]
				)

	# Kinds are the documented ones.
	_check_equal(
		rules.areas_of_kind(all_owned, "gate").size(), 3, "three gate areas are in the data"
	)
	_check_equal(
		rules.areas_of_kind(all_owned, "terminal").size(), 2, "two terminal areas are in the data"
	)
	_check_equal(
		rules.areas_of_kind(all_owned, "bogus").size(), 0, "an unknown kind matches nothing"
	)

	# Broken data is refused, not guessed at.
	var broken = ExpansionRulesScript.new()
	var problems: Array = []
	broken.parse(
		[
			{
				"id": "bad_area",
				"parcel": "core_terminal",
				"gates": [0],
				"areas": [
					{
						"id": "outside",
						"kind": "gate",
						"label": "Outside the parcel",
						"position": Vector3(5000.0, 0.0, 5000.0),
						"size": Vector2(10.0, 10.0),
					}
				],
			}
		],
		problems
	)
	_check_equal(problems.size(), 0, "the broken rule parses as data")
	_check(broken.validate(registry).size() > 0, "an area outside its parcel is reported")
	_check(broken.validate(registry, 1).size() > 0, "a missing gate is reported")

	problems.clear()
	broken.parse(
		[
			{"id": "a", "parcel": "core_terminal", "gates": [0], "areas": []},
			{"id": "b", "parcel": "ne_cargo", "gates": [0], "areas": []},
		],
		problems
	)
	_check(problems.size() > 0, "a gate unlocked twice is refused")
	problems.clear()
	broken.parse(
		[
			{
				"id": "bad_kind",
				"parcel": "core_terminal",
				"gates": [],
				"areas": [
					{
						"id": "hall",
						"kind": "nonsense",
						"label": "Hall",
						"position": Vector3(0.0, 0.0, 0.0),
						"size": Vector2(10.0, 10.0),
					}
				],
			}
		],
		problems
	)
	_check(problems.size() > 0, "an unknown area kind is refused")
	_done()


func _case_build_catalogue() -> void:
	var world = _make_world()
	var registry = world.registry
	var state = world.state
	var rules = ExpansionRulesScript.build_sample()
	var catalogue = BuildCatalogueScript.build_sample()

	_check_equal(catalogue.item_count(), 6, "six buildable items")
	_check_equal(catalogue.ids().size(), 6, "every item has an id")
	_check_equal(catalogue.items_of_kind("gate").size(), 2, "two gate stands")
	_check_equal(catalogue.items_of_kind("taxiway").size(), 2, "two taxiway items")
	_check_equal(catalogue.items_of_kind("terminal_section").size(), 2, "two terminal sections")
	_check_equal(catalogue.items_of_kind("nonsense").size(), 0, "an unknown kind matches nothing")
	_check_equal(catalogue.validate(registry).size(), 0, "the sample catalogue is valid")

	_check_equal(catalogue.price_of(&"gate_stand_small"), 5000, "small stand price")
	_check_equal(catalogue.price_of(&"gate_stand_wide"), 7500, "wide stand price")
	_check_equal(catalogue.price_of(&"taxiway_link"), 3200, "taxiway link price")
	_check_equal(catalogue.price_of(&"terminal_section_basic"), 12000, "terminal section price")
	_check_equal(catalogue.price_of(&"nope"), -1, "an unknown item has no price")
	_check_equal(catalogue.seats_of(&"terminal_section_basic"), 450, "the basic hall seats 450")
	_check_equal(catalogue.seats_of(&"terminal_section_cargo"), 300, "the cargo hall seats 300")
	_check_equal(catalogue.seats_of(&"gate_stand_small"), 0, "a stand has no seats")

	var requirements: Dictionary = catalogue.requirements_of(&"gate_stand_wide")
	_check_equal(int(requirements["min_expansion_level"]), 3, "the wide stand needs level 3")
	_check_equal(
		str(requirements["requires_parcels"]), str([&"ne_cargo"]), "and the cargo yard"
	)
	_check_equal(String(requirements["area_kind"]), "gate", "and a gate area")
	_check_equal(catalogue.requirements_of(&"nope").size(), 0, "an unknown item has no requirements")

	# Starting land: the core and the northwest apron, level 2.
	var owned: Array = registry.owned_ids()
	var level: int = state.expansion_level
	_check_equal(level, 2, "the sample starts at level 2")
	_check(
		catalogue.can_build(&"gate_stand_small", owned, level, rules),
		"a small stand fits the first apron"
	)
	_check(
		catalogue.can_build(&"taxiway_link", owned, level, rules),
		"the northwest taxiway link is available"
	)
	_check(
		catalogue.can_build(&"terminal_section_basic", owned, level, rules),
		"the first terminal section is available"
	)
	_check(
		not catalogue.can_build(&"gate_stand_wide", owned, level, rules),
		"the wide stand is blocked"
	)
	var wide_missing: Array[String] = catalogue.missing_requirements(
		&"gate_stand_wide", owned, level, rules
	)
	_check_equal(wide_missing.size(), 2, "two reasons block the wide stand")
	_check_equal(String(wide_missing[0]), "Requires expansion level 3", "the level is named first")
	_check_equal(String(wide_missing[1]), "Requires parcel ne_cargo", "the parcel is named second")
	_check(
		not catalogue.can_build(&"taxiway_extension", owned, level, rules),
		"the northern extension is blocked"
	)
	_check(
		not catalogue.can_build(&"unknown_item", owned, level, rules), "an unknown item cannot be built"
	)
	_check_equal(
		catalogue.missing_requirements(&"unknown_item", owned, level).size(),
		1,
		"an unknown item says so"
	)

	# The area check is real, not decoration.
	var empty_rules = ExpansionRulesScript.new()
	_check(
		catalogue.can_build(&"gate_stand_small", owned, level),
		"without rules only level and parcels are checked"
	)
	_check(
		not catalogue.can_build(&"gate_stand_small", owned, level, empty_rules),
		"without an unlocked gate area it is blocked"
	)
	_check_equal(
		str(catalogue.missing_requirements(&"gate_stand_small", owned, level, empty_rules)),
		str(["No unlocked gate area"]),
		"the missing area is reported"
	)

	# Everything is buildable once every parcel is owned and the level is high.
	for parcel_id in registry.parcel_ids():
		registry.set_ownership(parcel_id, LandParcelScript.Ownership.OWNED)
	var all_owned: Array = registry.owned_ids()
	for item_id in catalogue.ids():
		_check(
			catalogue.can_build(item_id, all_owned, 5, rules),
			"%s builds after expansion" % String(item_id)
		)
		var item: Dictionary = catalogue.entry(item_id)
		_check(
			rules.areas_of_kind(all_owned, String(item["area_kind"])).size() > 0,
			"%s has an area kind that the rules unlock" % String(item_id)
		)

	# Broken catalogue data is refused, not guessed at.
	var broken = BuildCatalogueScript.new()
	var problems: Array = []
	broken.parse(
		[
			{
				"id": "cheap",
				"kind": "gate",
				"price": -1,
				"min_expansion_level": 1,
				"requires": [],
				"area_kind": "gate",
			}
		],
		problems
	)
	_check(problems.size() > 0, "a negative price is refused")
	problems.clear()
	broken.parse(
		[
			{
				"id": "teleporter",
				"kind": "teleporter",
				"price": 1,
				"min_expansion_level": 1,
				"requires": [],
				"area_kind": "gate",
			}
		],
		problems
	)
	_check(problems.size() > 0, "an unknown kind is refused")
	problems.clear()
	broken.parse(
		[
			{
				"id": "hall",
				"kind": "terminal_section",
				"price": 1,
				"min_expansion_level": 1,
				"requires": [],
				"area_kind": "terminal",
			}
		],
		problems
	)
	_check(problems.size() > 0, "a terminal section without seats is refused")
	problems.clear()
	broken.parse(
		[
			{
				"id": "twice",
				"kind": "gate",
				"price": 1,
				"min_expansion_level": 1,
				"requires": [],
				"area_kind": "gate",
			},
			{
				"id": "twice",
				"kind": "gate",
				"price": 1,
				"min_expansion_level": 1,
				"requires": [],
				"area_kind": "gate",
			},
		],
		problems
	)
	_check(problems.size() > 0, "a duplicate id is refused")
	problems.clear()
	broken.parse(
		[
			{
				"id": "nowhere",
				"kind": "gate",
				"price": 1,
				"min_expansion_level": 1,
				"requires": ["atlantis"],
				"area_kind": "gate",
			}
		],
		problems
	)
	_check_equal(problems.size(), 0, "the unknown parcel is not a parse problem")
	_check(broken.validate(registry).size() > 0, "an unknown required parcel is reported")
	_done()


func _case_flight_schedule() -> void:
	var world = _make_world()
	var state = world.state
	var rules = ExpansionRulesScript.build_sample()
	var schedule = FlightScheduleScript.build_sample()

	_check_equal(schedule.flight_count(), 8, "eight flights in the day")
	_check_equal(schedule.ids().size(), 8, "every flight has an id")
	_check_equal(schedule.validate(state.gate_count()).size(), 0, "the sample schedule is valid")
	_check_equal(schedule.gate_conflicts().size(), 0, "no two flights share a gate at once")

	var first: Dictionary = schedule.flight(&"FL001")
	_check_equal(String(first["airline"]), "Northwind Air", "the airline is in the data")
	_check_equal(String(first["aircraft"]), "small", "the aircraft type is in the data")
	_check_equal(int(first["gate"]), 0, "FL001 is assigned to gate 0")
	_check_equal(int(first["arrival"]), 420, "FL001 arrives at minute 420")
	_check_equal(int(first["departure"]), 495, "FL001 leaves at minute 495")
	_check_equal(schedule.gate_of(&"FL001"), 0, "gate_of agrees with the row")
	_check_equal(schedule.duration_minutes(&"FL001"), 75, "FL001 is on the ground for 75 minutes")
	_check_equal(schedule.duration_minutes(&"nope"), 0, "an unknown flight has no duration")
	_check(not schedule.has_flight(&"nope"), "an unknown flight is not found")
	_check_equal(schedule.flight(&"nope").size(), 0, "an unknown flight returns nothing")
	_check_equal(schedule.flight_at(99).size(), 0, "an out-of-range index returns nothing")

	# Times are minutes after midnight, printed as a clock.
	_check_equal(FlightScheduleScript.time_label(420), "07:00", "420 is 07:00")
	_check_equal(FlightScheduleScript.time_label(495), "08:15", "495 is 08:15")
	_check_equal(FlightScheduleScript.time_label(0), "00:00", "0 is midnight")
	_check_equal(FlightScheduleScript.time_label(1505), "01:05", "past midnight wraps")
	_check_equal(FlightScheduleScript.time_label(-1), "23:59", "before midnight wraps backwards")

	# Queries the interface needs.
	_check_equal(schedule.flights_at_gate(0).size(), 2, "gate 0 is used twice")
	_check_equal(schedule.flights_at_gate(3).size(), 2, "gate 3 is used twice")
	_check_equal(schedule.flights_at_gate(9).size(), 0, "an unused gate has no flights")
	_check_equal(schedule.flights_between(420, 560).size(), 3, "three flights arrive in the morning")
	_check_equal(schedule.flights_between(0, 420).size(), 0, "nothing arrives before the first flight")
	_check_equal(schedule.flights_between(1030, 1440).size(), 0, "nothing arrives after the last")
	_check(schedule.is_gate_free(3, 800, 930), "gate 3 is free between its two flights")
	_check(not schedule.is_gate_free(3, 750, 800), "gate 3 is busy while FL005 is there")
	_check(schedule.is_gate_free(9, 0, 1440), "an unused gate is free all day")

	# The two working gates are the two flights already standing there, and the
	# rest of the day needs expansion.
	_check_equal(String(state.gate(0).flight_id), "FL001", "gate 0 holds FL001")
	_check_equal(String(state.gate(1).flight_id), "FL002", "gate 1 holds FL002")
	var initial: Array = world.registry.owned_ids()
	var locked_gates: Array[int] = rules.locked_gates(initial, state.gate_count())
	var unlocked_gates: Array[int] = rules.unlocked_gates(initial)
	_check_equal(str(locked_gates), str([2, 3, 4, 5]), "gates 2-5 start locked")
	_check_equal(
		schedule.flights_at_gates(locked_gates).size(),
		5,
		"five of the day's flights are on locked gates"
	)
	_check_equal(
		schedule.flights_at_gates(unlocked_gates).size(),
		3,
		"three of them are on the two working gates"
	)

	# Broken rows are refused, and overlapping gate use is reported.
	var broken = FlightScheduleScript.new()
	var problems: Array = []
	broken.parse(
		[{"flight_id": "X1", "aircraft": "small", "arrival": 100, "departure": 90, "gate": 0}],
		problems
	)
	_check(problems.size() > 0, "a departure before arrival is refused")
	problems.clear()
	broken.parse(
		[{"flight_id": "X2", "aircraft": "balloon", "arrival": 10, "departure": 20, "gate": 0}],
		problems
	)
	_check(problems.size() > 0, "an unknown aircraft is refused")
	problems.clear()
	broken.parse(
		[{"flight_id": "X3", "aircraft": "small", "arrival": -5, "departure": 20, "gate": 0}],
		problems
	)
	_check(problems.size() > 0, "a negative arrival is refused")
	problems.clear()
	broken.parse(
		[
			{"flight_id": "X4", "aircraft": "small", "arrival": 10, "departure": 20, "gate": 0},
			{"flight_id": "X4", "aircraft": "small", "arrival": 30, "departure": 40, "gate": 0},
		],
		problems
	)
	_check(problems.size() > 0, "a duplicate flight id is refused")
	problems.clear()
	broken.parse(
		[
			{"flight_id": "A1", "aircraft": "small", "arrival": 100, "departure": 200, "gate": 0},
			{"flight_id": "A2", "aircraft": "small", "arrival": 150, "departure": 250, "gate": 0},
		],
		problems
	)
	_check_equal(problems.size(), 0, "overlapping rows still parse")
	_check_equal(broken.gate_conflicts().size(), 1, "the overlap is reported as a conflict")
	_check(broken.validate().size() > 0, "and validate() reports it")
	_check(broken.validate(1).size() > 0, "a gate past the gate list is reported")
	_check_equal(broken.to_rows().size(), 2, "rows round trip out of the schedule")
	_done()


func _case_terminal_capacity() -> void:
	var schedule = FlightScheduleScript.build_sample()
	var catalogue = BuildCatalogueScript.build_sample()
	var capacity = TerminalCapacityScript.build_sample()

	_check_equal(capacity.base_seats, 500, "the finished terminal seats 500")
	_check_equal(capacity.validate(catalogue).size(), 0, "the capacity data is coherent")
	_check_equal(schedule.total_passengers(), 1610, "the day brings 1,610 passengers")
	_check_equal(schedule.passengers_of(&"FL001"), 140, "FL001 brings 140 passengers")
	_check_equal(schedule.passengers_of(&"FL005"), 340, "FL005 brings 340 passengers")
	_check_equal(schedule.passengers_of(&"nope"), 0, "an unknown flight brings nobody")

	# Demand is every flight on the ground at that minute.
	_check_equal(schedule.passengers_on_ground(0), 0, "the terminal is empty at midnight")
	_check_equal(schedule.passengers_on_ground(420), 140, "only FL001 is in at 07:00")
	_check_equal(schedule.passengers_on_ground(470), 360, "FL002 doubles the load at 07:50")
	_check_equal(schedule.passengers_on_ground(540), 400, "FL001 has left by 09:00")
	_check_equal(schedule.passengers_on_ground(930), 520, "the evening peak is 520")
	_check_equal(schedule.passengers_on_ground(1030), 0, "the terminal empties after the last flight")

	var peak: Dictionary = schedule.peak_load()
	_check_equal(int(peak["minute"]), 930, "the peak arrives with FL008")
	_check_equal(int(peak["passengers"]), 520, "and is 520 passengers")
	_check_equal(capacity.demand_at(schedule, 930), 520, "demand_at agrees with the schedule")
	_check_equal(int(capacity.peak_demand(schedule)["passengers"]), 520, "peak_demand agrees too")

	# Capacity is the base plus built terminal sections.
	_check_equal(capacity.capacity_for([], catalogue), 500, "the base terminal seats 500")
	_check_equal(capacity.section_seats([], catalogue), 0, "nothing built adds nothing")
	_check_equal(
		capacity.capacity_for([&"terminal_section_basic"], catalogue),
		950,
		"the first section adds 450 seats"
	)
	_check_equal(
		capacity.capacity_for(
			[&"terminal_section_basic", &"terminal_section_cargo"], catalogue
		),
		1250,
		"both sections add 750 seats"
	)
	_check_equal(capacity.section_seats([&"terminal_section_basic"], catalogue), 450, "450 seats")
	_check_equal(
		capacity.capacity_for([&"gate_stand_small"], catalogue),
		500,
		"a gate stand adds no seats"
	)
	_check_equal(
		capacity.capacity_for([&"terminal_section_basic"]),
		500,
		"without a catalogue only the base counts"
	)

	# The starting airport is over capacity at the peak, and one section fixes it.
	_check(capacity.is_over_capacity(schedule, [], catalogue), "the base terminal is too small")
	_check_equal(capacity.spare_seats(schedule, [], catalogue), -20, "it is 20 seats short")
	_check(
		not capacity.is_over_capacity(schedule, [&"terminal_section_basic"], catalogue),
		"one terminal section is enough"
	)
	_check_equal(
		capacity.spare_seats(schedule, [&"terminal_section_basic"], catalogue),
		430,
		"and leaves 430 spare seats"
	)
	var ratio: float = capacity.occupancy_ratio(schedule, [], catalogue)
	_check(
		absf(ratio - 1.04) < 0.001,
		"the peak fills 104% of the base terminal (got %s)" % str(ratio)
	)
	var calm: float = capacity.occupancy_ratio(
		schedule, [&"terminal_section_basic"], catalogue
	)
	_check(absf(calm - 0.547) < 0.002, "one section brings it to 55% (got %s)" % str(calm))

	# An empty or missing schedule is handled, not crashed on.
	var empty = FlightScheduleScript.new()
	_check_equal(int(empty.peak_load()["minute"]), -1, "an empty schedule has no peak")
	_check_equal(int(empty.peak_load()["passengers"]), 0, "and no demand")
	_check(not capacity.is_over_capacity(empty, [], catalogue), "an empty day is never over capacity")
	_check_equal(capacity.demand_at(empty, 500), 0, "an empty schedule has no demand at any minute")
	_check_equal(capacity.demand_at(null, 500), 0, "a missing schedule has no demand")
	_check_equal(int(capacity.peak_demand(null)["minute"]), -1, "a missing schedule has no peak")
	_check_equal(capacity.spare_seats(empty, [], catalogue), 500, "an empty day leaves every seat")

	# Bad data is refused.
	var broken = FlightScheduleScript.new()
	var problems: Array = []
	broken.parse(
		[
			{
				"flight_id": "X1",
				"aircraft": "small",
				"arrival": 10,
				"departure": 20,
				"gate": 0,
				"passengers": -5,
			}
		],
		problems
	)
	_check(problems.size() > 0, "negative passengers are refused")
	var broken_capacity = TerminalCapacityScript.new()
	broken_capacity.base_seats = -1
	_check(broken_capacity.validate(catalogue).size() > 0, "a negative base is reported")
	_check_equal(broken_capacity.capacity_for([], catalogue), 0, "and never seats fewer than zero")
	_done()


func _case_initial_ownership() -> void:
	var registry = SampleAirportScript.build_registry()
	var owned: Array[StringName] = registry.owned_ids()

	_check_equal(owned.size(), 2, "two parcels owned at the start")
	_check(owned.has(&"core_terminal"), "core terminal is owned")
	_check(owned.has(&"nw_apron"), "northwest apron is owned")
	_check_equal(registry.owned_count(), 2, "owned count")
	_check_equal(registry.locked_count(), 5, "five parcels not owned")
	_check_equal(registry.expansion_level(), 2, "one owned expansion parcel gives level 2")
	_check(not registry.is_owned(&"ne_cargo"), "cargo yard is not owned")
	_check_equal(registry.ownership_of(&"core_terminal"), LandParcelScript.Ownership.OWNED, "enum")
	_done()


func _case_locked_and_available() -> void:
	var registry = SampleAirportScript.build_registry()

	_check(registry.is_locked(&"se_parking"), "parking is locked")
	_check(not registry.is_available(&"se_parking"), "locked land is not on offer")
	_check(registry.is_available(&"ne_cargo"), "cargo yard is available")
	_check(not registry.is_locked(&"ne_cargo"), "available land is not locked")
	_check(registry.is_owned(&"core_terminal"), "core land is owned")
	_check(not registry.is_available(&"core_terminal"), "owned land is not on offer")
	_check(not registry.is_owned(&"se_parking"), "locked land is not owned")

	var available: Array[StringName] = registry.available_ids()
	_check_equal(available.size(), 3, "three parcels on offer")
	_check(available.has(&"ne_cargo"), "cargo on offer")
	_check(available.has(&"west_fuel"), "fuel depot on offer")
	_check(available.has(&"north_strip"), "runway strip on offer")
	_check_equal(registry.locked_ids().size(), 5, "locked list holds every unowned parcel")
	_done()


func _case_selection_view() -> void:
	var world = _make_world()
	var registry = world.registry
	var balance: int = world.state.balance

	var owned: Dictionary = registry.parcel_view(&"core_terminal", balance)
	_check(not owned.is_empty(), "owned parcel has a view")
	_check(bool(owned["is_owned"]), "view reports owned")
	_check_equal(int(owned["blocked_code"]), LandRegistryScript.PurchaseResult.ALREADY_OWNED, "code")
	_check(not bool(owned["can_request_purchase"]), "owned parcel cannot be bought")
	_check_equal(int(owned["purchase_price"]), 0, "core price")

	var locked: Dictionary = registry.parcel_view(&"se_parking", balance)
	_check_equal(
		int(locked["blocked_code"]), LandRegistryScript.PurchaseResult.NOT_AVAILABLE, "locked code"
	)
	_check(String(locked["blocked_label"]) == "NOT_AVAILABLE", "blocked label")
	_check_equal(int(locked["purchase_price"]), 10000, "locked price is still shown")

	var available: Dictionary = registry.parcel_view(&"ne_cargo", balance)
	_check_equal(int(available["blocked_code"]), LandRegistryScript.PurchaseResult.OK, "buyable")
	_check(bool(available["can_request_purchase"]), "cargo can be bought")
	_check(bool(available["can_afford"]), "cargo is affordable at the sample balance")
	_check(bool(available["balance_known"]), "balance is known when passed in")
	_check(String(available["requirements_summary"]).is_empty(), "no requirements summary")
	_check_equal(int(available["expansion_level"]), 2, "view carries the current level")

	var too_poor: Dictionary = registry.parcel_view(&"ne_cargo", 100)
	_check(not bool(too_poor["can_afford"]), "cargo is not affordable with 100 credits")
	_check_equal(int(too_poor["available_funds"]), 100, "view echoes the funds it was given")

	var unknown_balance: Dictionary = registry.parcel_view(&"ne_cargo")
	_check(not bool(unknown_balance["balance_known"]), "balance unknown by default")
	_check(bool(unknown_balance["can_afford"]), "affordability is assumed when balance is unknown")

	var missing: Dictionary = registry.parcel_view(&"parcel_moon", balance)
	_check(missing.is_empty(), "unknown parcel gives an empty view")
	_done()


func _case_purchase_success() -> void:
	var world = _make_world()
	var registry = world.registry
	var balance_before: int = world.state.balance
	var level_before: int = registry.expansion_level()
	var price: int = int(registry.get_parcel(&"ne_cargo").purchase_price)

	var code: int = registry.request_purchase(&"ne_cargo")
	_check_equal(code, LandRegistryScript.PurchaseResult.OK, "purchase accepted")
	_check(registry.is_owned(&"ne_cargo"), "parcel is owned after the purchase")
	_check_equal(_purchase_events.size(), 1, "one purchase signal")
	_check_equal(String(_purchase_events[0]["parcel_id"]), "ne_cargo", "signal parcel id")
	_check_equal(int(_purchase_events[0]["price"]), price, "signal price")
	_check_equal(_ownership_events.size(), 1, "one ownership signal")
	_check_equal(registry.expansion_level(), level_before + 1, "expansion level rose")
	_check_equal(world.state.balance, balance_before - price, "state balance was updated")
	_check_equal(registry.owned_count(), 3, "three parcels owned")
	_check_equal(_expansion_events.size(), 1, "one expansion signal")
	_check_equal(int(_expansion_events[0]), level_before + 1, "expansion signal value")
	_done()


func _case_duplicate_purchase() -> void:
	var world = _make_world()
	var registry = world.registry
	var economy = world.economy

	_check_equal(registry.request_purchase(&"ne_cargo"), LandRegistryScript.PurchaseResult.OK, "first")
	var balance_after: int = world.state.balance
	var second: int = registry.request_purchase(&"ne_cargo")

	_check_equal(second, LandRegistryScript.PurchaseResult.ALREADY_OWNED, "second purchase refused")
	_check_equal(world.state.balance, balance_after, "no money left on the duplicate")
	_check_equal(_purchase_events.size(), 1, "only one purchase signal")
	_check_equal(_rejection_events.size(), 1, "one rejection signal")
	_check_equal(
		int(_rejection_events[0]["code"]), LandRegistryScript.PurchaseResult.ALREADY_OWNED, "code"
	)
	_check(not economy.purchase_log.is_empty(), "the economy only saw the real purchase")
	_check_equal(economy.purchase_log.size(), 1, "one charge in the economy log")
	_done()


func _case_insufficient_funds() -> void:
	var world = _make_world()
	var registry = world.registry
	# The economy service reports a much smaller balance than the sample start.
	world.state.set_financials(100, world.state.total_income, world.state.total_expenses)

	var code: int = registry.request_purchase(&"west_fuel")
	_check_equal(code, LandRegistryScript.PurchaseResult.INSUFFICIENT_FUNDS, "refused")
	_check(registry.is_available(&"west_fuel"), "parcel is still on offer")
	_check(not registry.is_owned(&"west_fuel"), "parcel was not handed over")
	_check_equal(world.state.balance, 100, "balance untouched")
	_check_equal(_purchase_events.size(), 0, "no purchase signal")
	_check_equal(_rejection_events.size(), 1, "one rejection signal")
	_check(
		not String(_rejection_events[0]["message"]).is_empty(), "rejection carries a message"
	)
	_done()


func _case_no_economy_service() -> void:
	var world = SampleAirportScript.build_world(false)
	var registry = world.registry
	var balance_before: int = world.state.balance

	_check(not registry.has_economy_service(), "no economy connected")
	var code: int = registry.request_purchase(&"west_fuel")
	_check_equal(code, LandRegistryScript.PurchaseResult.NO_ECONOMY_SERVICE, "purchase blocked")
	_check(registry.is_available(&"west_fuel"), "ownership unchanged")
	_check_equal(world.state.balance, balance_before, "balance unchanged")

	world.attach_placeholder_economy()
	_check(registry.has_economy_service(), "economy connected")
	_check_equal(
		registry.request_purchase(&"west_fuel"), LandRegistryScript.PurchaseResult.OK, "now works"
	)
	_done()


func _case_invalid_purchase_requests() -> void:
	var world = _make_world()
	var registry = world.registry

	_check_equal(
		registry.request_purchase(&""), LandRegistryScript.PurchaseResult.INVALID_REQUEST, "empty id"
	)
	_check_equal(
		registry.request_purchase(&"parcel_moon"),
		LandRegistryScript.PurchaseResult.UNKNOWN_PARCEL,
		"unknown id"
	)
	_check_equal(
		registry.request_purchase(&"se_parking"),
		LandRegistryScript.PurchaseResult.NOT_AVAILABLE,
		"locked parcel"
	)
	_check_equal(
		registry.request_purchase(&"north_strip"),
		LandRegistryScript.PurchaseResult.REQUIREMENTS_UNMET,
		"requirements unmet"
	)
	_check(
		not registry.requirements_summary(&"north_strip").is_empty(),
		"the summary explains what is missing"
	)
	_check_equal(registry.owned_count(), 2, "no parcel changed hands")

	# A broken economy service must be refused, not trusted.
	registry.set_economy_validator(func(_parcel_id: StringName, _price: int) -> Variant: return 42)
	_check_equal(
		registry.request_purchase(&"ne_cargo"),
		LandRegistryScript.PurchaseResult.INVALID_REQUEST,
		"non-dictionary verdict refused"
	)

	# A refusing economy service gets its own code and message through.
	registry.set_economy_validator(
		func(_parcel_id: StringName, _price: int) -> Dictionary:
			return {
				"approved": false,
				"code": LandRegistryScript.PurchaseResult.REJECTED,
				"message": "The bank says no.",
			}
	)
	_check_equal(
		registry.request_purchase(&"ne_cargo"),
		LandRegistryScript.PurchaseResult.REJECTED,
		"custom refusal passed through"
	)
	_check_equal(String(_rejection_events[-1]["message"]), "The bank says no.", "custom message")
	_check(not registry.is_owned(&"ne_cargo"), "still not owned")
	_done()


func _case_requirements_gate_purchase() -> void:
	var world = _make_world()
	var registry = world.registry

	_check(not registry.requirements_met(&"north_strip"), "runway strip needs more first")
	_check(
		registry.blocked_code(&"north_strip") == LandRegistryScript.PurchaseResult.REQUIREMENTS_UNMET,
		"blocked by requirements"
	)

	_check_equal(registry.request_purchase(&"ne_cargo"), LandRegistryScript.PurchaseResult.OK, "cargo")
	_check(registry.requirements_met(&"north_strip"), "cargo yard satisfies the requirement")
	_check(
		String(registry.requirements_summary(&"north_strip")).is_empty(), "nothing left to explain"
	)
	_check_equal(
		registry.request_purchase(&"north_strip"), LandRegistryScript.PurchaseResult.OK, "strip"
	)
	_check_equal(registry.expansion_level(), 4, "level 4 after two expansion parcels")
	_done()


func _case_ownership_changes() -> void:
	var registry = SampleAirportScript.build_registry()

	_check_equal(
		registry.set_ownership(&"se_parking", LandParcelScript.Ownership.AVAILABLE),
		LandRegistryScript.PurchaseResult.OK,
		"locked land can be put on offer"
	)
	_check(registry.is_available(&"se_parking"), "parking is now available")
	_check_equal(
		registry.blocked_code(&"se_parking"),
		LandRegistryScript.PurchaseResult.REQUIREMENTS_UNMET,
		"but still blocked by the expansion level"
	)
	_check_equal(
		registry.set_ownership(&"parcel_moon", LandParcelScript.Ownership.OWNED),
		LandRegistryScript.PurchaseResult.UNKNOWN_PARCEL,
		"unknown parcel"
	)
	_check_equal(
		registry.set_ownership(&"ne_cargo", 99),
		LandRegistryScript.PurchaseResult.INVALID_REQUEST,
		"invalid ownership value"
	)
	_check_equal(
		registry.set_ownership(&"", LandParcelScript.Ownership.OWNED),
		LandRegistryScript.PurchaseResult.INVALID_REQUEST,
		"empty id"
	)
	_check_equal(registry.ownership_of(&"ne_cargo"), LandParcelScript.Ownership.AVAILABLE, "unchanged")
	_done()


func _case_data_consistency() -> void:
	var registry = SampleAirportScript.build_registry()
	var problems: Array[String] = registry.validate_data()
	for problem in problems:
		_check(false, "problem: %s" % problem)
	_check_equal(problems.size(), 0, "no data problems")

	# Neighbours must be symmetric.
	for parcel_id in registry.parcel_ids():
		var parcel = registry.get_parcel(parcel_id)
		for neighbour in parcel.neighbours:
			var other = registry.get_parcel(neighbour)
			_check(other != null, "%s knows %s" % [String(parcel_id), String(neighbour)])
			if other != null:
				_check(other.neighbours.has(parcel.id), "%s links back" % String(neighbour))

	# The parcel graph must be reachable from the core.
	var core = _core_parcel_id(registry)
	var reached: Dictionary = {String(core): true}
	var queue: Array[StringName] = [core]
	while not queue.is_empty():
		var current: StringName = queue.pop_front()
		var parcel = registry.get_parcel(current)
		for neighbour in parcel.neighbours:
			if not reached.has(String(neighbour)):
				reached[String(neighbour)] = true
				queue.append(neighbour)
	_check_equal(reached.size(), registry.parcel_count(), "every parcel is reachable from the core")

	# Footprints must not overlap.
	var ids: Array[StringName] = registry.parcel_ids()
	for first in ids.size():
		for second in range(first + 1, ids.size()):
			var a = registry.get_parcel(ids[first])
			var b = registry.get_parcel(ids[second])
			_check(not _overlaps(a, b), "%s and %s do not overlap" % [String(a.id), String(b.id)])
	_done()


func _case_expansion_level_tracking() -> void:
	var world = _make_world()
	var registry = world.registry

	_check_equal(registry.expansion_level(), 2, "level starts at 2")
	_check_equal(
		registry.request_purchase(&"ne_cargo"), LandRegistryScript.PurchaseResult.OK, "cargo"
	)
	_check_equal(registry.expansion_level(), 3, "level 3 after one more parcel")
	_check_equal(world.state.expansion_level, 3, "state follows")

	_check_equal(
		registry.set_ownership(&"sw_commercial", LandParcelScript.Ownership.OWNED),
		LandRegistryScript.PurchaseResult.OK,
		"direct ownership change"
	)
	_check_equal(registry.expansion_level(), 4, "level 4")
	_check_equal(world.state.expansion_level, 4, "state follows again")
	_check_equal(world.state.owned_land_count(), 4, "state land list grew")
	_check_equal(world.state.locked_land_count(), 3, "state locked list shrank")
	_check(_expansion_events.size() >= 2, "expansion changes were signalled")
	_done()


func _case_summary_counters() -> void:
	var world = _make_world()
	var registry = world.registry
	var summary: Dictionary = registry.summary()

	_check_equal(int(summary["parcels"]), 7, "seven parcels")
	_check_equal(int(summary["owned"]), 2, "two owned")
	_check_equal(int(summary["locked"]), 5, "five not owned")
	_check_equal(int(summary["available"]), 3, "three on offer")
	_check_equal(int(summary["expansion_level"]), 2, "level 2")
	_check_equal(int(summary["available_price_total"]), 25700, "price of everything on offer")

	var land: Dictionary = world.state.land_summary()
	_check_equal(int(land["owned"]), 2, "state owned count")
	_check_equal(int(land["locked"]), 5, "state locked count")
	_check_equal(int(land["total"]), 7, "state total")
	_check_equal(int(land["expansion_level"]), 2, "state level")

	var purchases: Array = world.economy.purchase_log
	_check_equal(purchases.size(), 0, "nothing bought yet")
	_done()


# --- Harness -----------------------------------------------------------------


func _make_world() -> Variant:
	var world = SampleAirportScript.build_world(true)
	_purchase_events.clear()
	_rejection_events.clear()
	_ownership_events.clear()
	_expansion_events.clear()

	world.registry.parcel_purchased.connect(
		func(parcel_id: StringName, price: int) -> void:
			_purchase_events.append({"parcel_id": parcel_id, "price": price})
	)
	world.registry.purchase_rejected.connect(
		func(parcel_id: StringName, code: int, message: String) -> void:
			_rejection_events.append({"parcel_id": parcel_id, "code": code, "message": message})
	)
	world.registry.ownership_changed.connect(
		func(parcel_id: StringName, ownership: int) -> void:
			_ownership_events.append({"parcel_id": parcel_id, "ownership": ownership})
	)
	world.registry.expansion_level_changed.connect(
		func(level: int) -> void:
			_expansion_events.append(level)
	)
	return world


func _core_parcel_id(registry: Variant) -> StringName:
	for parcel_id in registry.parcel_ids():
		if registry.get_parcel(parcel_id).is_core:
			return parcel_id
	return &""


## True when a landmark footprint lies completely inside a parcel footprint.
func _inside(centre: Vector3, footprint: Vector2, parcel: Variant) -> bool:
	var half: Vector2 = footprint * 0.5
	var parcel_half: Vector2 = Vector2(parcel.size.x, parcel.size.y) * 0.5
	var parcel_centre: Vector2 = Vector2(parcel.position.x, parcel.position.z)
	return (
		centre.x - half.x >= parcel_centre.x - parcel_half.x - 0.001
		and centre.x + half.x <= parcel_centre.x + parcel_half.x + 0.001
		and centre.z - half.y >= parcel_centre.y - parcel_half.y - 0.001
		and centre.z + half.y <= parcel_centre.y + parcel_half.y + 0.001
	)


func _overlaps(a: Variant, b: Variant) -> bool:
	var a_half: Vector2 = Vector2(a.size.x, a.size.y) * 0.5
	var b_half: Vector2 = Vector2(b.size.x, b.size.y) * 0.5
	var a_centre: Vector2 = Vector2(a.position.x, a.position.z)
	var b_centre: Vector2 = Vector2(b.position.x, b.position.z)
	return (
		absf(a_centre.x - b_centre.x) < a_half.x + b_half.x
		and absf(a_centre.y - b_centre.y) < a_half.y + b_half.y
	)


## True when any of the problem strings contains [param text].
func _mentions(problems: Array, text: String) -> bool:
	for problem in problems:
		if String(problem).find(text) >= 0:
			return true
	return false


func _run_case(case_name: String, test: Callable) -> void:
	_current_case = case_name
	_cases += 1
	var completions_before: int = _case_completions
	var checks_before: int = _checks
	test.call()
	# Every case ends with _done(). A case killed by a script error never reaches
	# that call, so an engine error in a case fails the whole run loudly instead
	# of skipping the rest of the case and reporting success.
	if _case_completions == completions_before:
		_checks += 1
		_failures += 1
		printerr(
			"FAIL [%s] the case was aborted before it finished - a script error stopped it"
			% case_name
		)
	elif _checks == checks_before:
		_checks += 1
		_failures += 1
		printerr("FAIL [%s] the case ran but made no checks" % case_name)


## Marks the end of a case. [_run_case] fails the run when a case never gets here.
func _done() -> void:
	_case_completions += 1


func _check(condition: Variant, message: String) -> void:
	_checks += 1
	# An int in a bool slot reads as `false` when it is 0 - which is exactly how
	# PurchaseResult.OK used to turn a passing call into a failing check. Refuse
	# it loudly instead of coercing.
	if not (condition is bool):
		_failures += 1
		printerr(
			(
				"FAIL [%s] %s (the condition was %s, not a bool)"
				% [_current_case, message, type_string(typeof(condition))]
			)
		)
		return
	if not condition:
		_failures += 1
		printerr("FAIL [%s] %s" % [_current_case, message])


func _check_equal(actual: Variant, expected: Variant, message: String) -> void:
	_check(actual == expected, "%s (expected %s, got %s)" % [message, str(expected), str(actual)])


## Reads [param key] out of [param data]. A missing key is a failing check with a
## readable message, never a raw engine script error that aborts the case.
func _value(data: Dictionary, key: String, where: String) -> Variant:
	if not data.has(key):
		_check(false, "missing key '%s' in %s" % [key, where])
		return null
	return data[key]


## Fails loudly when a row dictionary is missing any of [param keys].
func _require_keys(data: Dictionary, keys: Array, where: String) -> void:
	for key in keys:
		_check(data.has(key), "%s has key '%s'" % [where, String(key)])


func _case_hud_formatter() -> void:
	# Primitives.
	_check_equal(HudFormatterScript.format_number(0), "0", "zero")
	_check_equal(HudFormatterScript.format_number(5), "5", "single digit")
	_check_equal(HudFormatterScript.format_number(999), "999", "three digits")
	_check_equal(HudFormatterScript.format_number(1000), "1,000", "four digits")
	_check_equal(HudFormatterScript.format_number(24500), "24,500", "five digits")
	_check_equal(HudFormatterScript.format_number(1234567), "1,234,567", "seven digits")
	_check_equal(HudFormatterScript.format_number(-800), "-800", "negative number")
	_check_equal(HudFormatterScript.format_money(24500), "24,500", "money uses grouping")
	_check_equal(HudFormatterScript.format_signed_number(1200), "+1,200", "positive is signed")
	_check_equal(HudFormatterScript.format_signed_number(-800), "-800", "negative keeps its sign")
	_check_equal(HudFormatterScript.format_signed_number(0), "0", "zero has no sign")
	_check_equal(HudFormatterScript.format_count(0, "gate"), "0 gates", "zero is plural")
	_check_equal(HudFormatterScript.format_count(1, "gate"), "1 gate", "one is singular")
	_check_equal(HudFormatterScript.format_count(3, "flight"), "3 flights", "plural adds s")
	_check_equal(
		HudFormatterScript.format_count(2, "parcel", "parcels"), "2 parcels", "explicit plural"
	)

	var world = _make_world()
	var state = world.state

	var money: Dictionary = HudFormatterScript.money_values(state)
	_require_keys(
		money,
		[
			"balance",
			"balance_label",
			"total_income",
			"total_income_label",
			"total_expenses",
			"total_expenses_label",
			"net",
			"net_is_negative",
		],
		"money_values()"
	)
	_check_equal(String(money["balance"]), "24,500", "formatted balance")
	_check_equal(String(money["balance_label"]), "24,500 credits", "balance label")
	_check_equal(String(money["total_income"]), "86,300", "formatted income")
	_check_equal(String(money["total_income_label"]), "86,300 earned", "income label")
	_check_equal(String(money["total_expenses"]), "61,800", "formatted expenses")
	_check_equal(String(money["total_expenses_label"]), "61,800 spent", "expenses label")
	_check_equal(String(money["net"]), "+24,500", "net carries its sign")
	_check(not bool(money["net_is_negative"]), "the sample airport is in surplus")

	var gates: Dictionary = HudFormatterScript.gate_values(state)
	_require_keys(
		gates,
		["total", "working", "free", "occupied", "locked", "label", "detail_label"],
		"gate_values()"
	)
	_check_equal(String(gates["total"]), "6", "gate total")
	_check_equal(String(gates["working"]), "2", "working gates")
	_check_equal(String(gates["free"]), "0", "free gates")
	_check_equal(String(gates["occupied"]), "2", "occupied gates")
	_check_equal(String(gates["locked"]), "4", "locked gates")
	_check_equal(String(gates["label"]), "2 of 6 gates working", "gate label")
	_check_equal(String(gates["detail_label"]), "0 free, 2 occupied, 4 locked", "gate detail")

	var flights: Dictionary = HudFormatterScript.flight_values(state)
	_require_keys(
		flights, ["active", "active_label", "passengers", "passenger_label"], "flight_values()"
	)
	_check_equal(String(flights["active"]), "3", "active flights")
	_check_equal(String(flights["active_label"]), "3 flights active", "flight label")
	_check_equal(String(flights["passengers"]), "1,480", "passenger count is grouped")
	_check_equal(String(flights["passenger_label"]), "1,480 passengers", "passenger label")

	var parcels: Dictionary = HudFormatterScript.parcel_values(world.registry)
	_require_keys(
		parcels,
		[
			"total",
			"owned",
			"available",
			"locked",
			"level",
			"level_label",
			"owned_label",
			"available_value",
			"available_value_label",
		],
		"parcel_values()"
	)
	_check_equal(String(parcels["total"]), "7", "parcel total")
	_check_equal(String(parcels["owned"]), "2", "owned parcels")
	_check_equal(String(parcels["available"]), "3", "parcels on offer")
	_check_equal(String(parcels["locked"]), "2", "locked parcels")
	_check_equal(String(parcels["level"]), "2", "expansion level")
	_check_equal(String(parcels["level_label"]), "Expansion level 2", "level label")
	_check_equal(String(parcels["owned_label"]), "2 of 7 parcels owned", "owned label")
	_check_equal(String(parcels["available_value"]), "25,700", "value of land on offer")
	# owned + available + locked must be the total: three disjoint buckets.
	var owned_count: int = int(parcels["owned"])
	var available_count: int = int(parcels["available"])
	var locked_count: int = int(parcels["locked"])
	_check_equal(available_count, 3, "three parcels are on offer")
	_check_equal(
		owned_count + available_count + locked_count,
		int(parcels["total"]),
		"owned + available + locked is the parcel total"
	)

	# A deficit reads as a negative net.
	var deficit_state = SampleAirportScript.build_state()
	deficit_state.set_financials(100, 50, 150)
	var deficit: Dictionary = HudFormatterScript.money_values(deficit_state)
	_check_equal(String(deficit["net"]), "-100", "deficit is negative")
	_check(bool(deficit["net_is_negative"]), "deficit flag is set")
	_check_equal(String(deficit["balance"]), "100", "no separator under a thousand")

	# Formatting is read-only.
	var balance_before: int = state.balance
	var owned_before: int = world.registry.owned_count()
	var level_before: int = world.registry.expansion_level()
	HudFormatterScript.money_values(state)
	HudFormatterScript.gate_values(state)
	HudFormatterScript.flight_values(state)
	HudFormatterScript.parcel_values(world.registry)
	_check_equal(state.balance, balance_before, "formatting changed no money")
	_check_equal(world.registry.owned_count(), owned_before, "formatting changed no ownership")
	_check_equal(world.registry.expansion_level(), level_before, "formatting changed no level")
	_done()


func _case_state_save_round_trip() -> void:
	var path: String = "user://test_airport_state.save"
	AirportStateStoreScript.erase(path)
	_check(not AirportStateStoreScript.has_save(path), "there is no save file yet")

	var source = SampleAirportScript.build_state()
	_check(source.set_financials(12345, 67890, 1000), "source money is stored")
	_check(source.set_flight_activity(4, 987), "source flight activity is stored")
	_check(
		source.set_gate_status(2, GateStateScript.Status.MAINTENANCE),
		"gate 2 goes to maintenance"
	)
	_check(source.set_runway_status(0, RunwayStateScript.Status.BUSY, &"FL009"), "runway 0 is busy")
	_check(
		source.set_land([&"core_terminal", &"nw_apron"], [&"ne_cargo"], 3),
		"source land is stored"
	)
	source.airport_name = "Test Field"
	_check(
		source.set_built_items([&"terminal_section_basic", &"gate_stand_small"]),
		"the source records two built items"
	)
	_check(not source.set_built_items([42]), "a non-id built item is refused")
	_check_equal(source.built_item_count(), 2, "the refused update changed nothing")
	_check_equal(
		int(AirportStateStoreScript.to_payload(source)["version"]),
		AirportStateStoreScript.SAVE_VERSION,
		"the payload uses the current save version"
	)

	_check_equal(
		AirportStateStoreScript.save_state(source, path),
		AirportStateStoreScript.Status.SAVED,
		"the save is written"
	)
	_check(AirportStateStoreScript.has_save(path), "the save file exists")
	_check(
		not FileAccess.file_exists(path + ".tmp"), "the temporary file was renamed, not left behind"
	)

	var target = AirportStateScript.new()
	_check_equal(
		AirportStateStoreScript.load_state(target, path),
		AirportStateStoreScript.Status.LOADED,
		"the save loads"
	)

	_check_equal(target.balance, 12345, "balance round trips")
	_check_equal(target.total_income, 67890, "income round trips")
	_check_equal(target.total_expenses, 1000, "expenses round trips")
	_check_equal(target.net_income(), 66890, "net is derived from the loaded values")
	_check_equal(target.active_flights, 4, "flights round trip")
	_check_equal(target.passenger_count, 987, "passengers round trip")
	_check_equal(target.expansion_level, 3, "expansion level round trips")
	_check_equal(target.airport_name, "Test Field", "the name round trips")
	_check_equal(String(target.airport_id), "apt_main", "the id round trips")

	_check_equal(target.gates.size(), source.gates.size(), "every gate round trips")
	_check_equal(target.gates.size(), 6, "the sample has six gates")
	_check_equal(
		int(target.gates[0].status), GateStateScript.Status.OCCUPIED, "gate 0 is still occupied"
	)
	_check_equal(String(target.gates[0].flight_id), "FL001", "gate 0 keeps its flight")
	_check_equal(
		int(target.gates[2].status),
		GateStateScript.Status.MAINTENANCE,
		"gate 2 is still in maintenance"
	)

	_check_equal(target.runways.size(), source.runways.size(), "every runway round trips")
	_check_equal(
		int(target.runways[0].status), RunwayStateScript.Status.BUSY, "runway 0 is still busy"
	)
	_check_equal(
		String(target.runways[0].active_flight_id), "FL009", "runway 0 keeps its flight"
	)
	_check_equal(
		target.runways[0].display_name,
		source.runways[0].display_name,
		"the runway name round trips"
	)

	_check_equal(target.owned_land().size(), 2, "owned land round trips")
	_check(target.owned_land().has(&"nw_apron"), "the owned apron comes back")
	_check_equal(target.locked_land().size(), 1, "not-owned land round trips")
	_check(target.locked_land().has(&"ne_cargo"), "the not-owned parcel comes back")
	_check_equal(
		int(target.gate_summary()["occupied"]), 2, "the loaded summary agrees with the gates"
	)

	_check_equal(target.built_item_count(), 2, "built items round trip")
	_check(target.has_built_item(&"terminal_section_basic"), "the built section comes back")
	_check(target.has_built_item(&"gate_stand_small"), "the built stand comes back")
	_check_equal(
		str(target.built_items()),
		str([&"terminal_section_basic", &"gate_stand_small"]),
		"and keeps their order"
	)
	var catalogue = BuildCatalogueScript.build_sample()
	var capacity = TerminalCapacityScript.build_sample()
	_check_equal(
		capacity.capacity_for(target.built_items(), catalogue),
		950,
		"the loaded build state raises the terminal capacity"
	)

	_check(AirportStateStoreScript.erase(path), "the test save is removed")
	_check(not AirportStateStoreScript.has_save(path), "the save is gone")
	_done()


func _case_state_load_failures() -> void:
	var path: String = "user://test_airport_state_bad.save"
	AirportStateStoreScript.erase(path)

	var target = SampleAirportScript.build_state()
	var balance_before: int = target.balance
	var name_before: String = target.airport_name
	var gates_before: int = target.gates.size()

	_check_equal(
		AirportStateStoreScript.load_state(target, path),
		AirportStateStoreScript.Status.MISSING,
		"a missing file reports MISSING"
	)
	_check_equal(target.balance, balance_before, "a missing file changes nothing")

	_write_text(path, "this is not a save file")
	_check_equal(
		AirportStateStoreScript.load_state(target, path),
		AirportStateStoreScript.Status.CORRUPT,
		"garbage reports CORRUPT"
	)
	_check_equal(target.balance, balance_before, "a corrupt file changes nothing")

	_write_text(path, "")
	_check_equal(
		AirportStateStoreScript.load_state(target, path),
		AirportStateStoreScript.Status.CORRUPT,
		"an empty file reports CORRUPT"
	)

	_write_text(path, var_to_str({"version": 99}))
	_check_equal(
		AirportStateStoreScript.load_state(target, path),
		AirportStateStoreScript.Status.VERSION_MISMATCH,
		"another version reports VERSION_MISMATCH"
	)
	_check_equal(target.balance, balance_before, "a version mismatch changes nothing")

	var negative_money: Dictionary = AirportStateStoreScript.to_payload(target)
	negative_money["balance"] = -5
	_write_text(path, var_to_str(negative_money))
	_check_equal(
		AirportStateStoreScript.load_state(target, path),
		AirportStateStoreScript.Status.INVALID_STATE,
		"negative money reports INVALID_STATE"
	)
	_check_equal(target.balance, balance_before, "invalid values change nothing")

	var bad_gate: Dictionary = AirportStateStoreScript.to_payload(target)
	bad_gate["gates"][0]["status"] = 42
	_write_text(path, var_to_str(bad_gate))
	_check_equal(
		AirportStateStoreScript.load_state(target, path),
		AirportStateStoreScript.Status.INVALID_STATE,
		"an unknown gate status reports INVALID_STATE"
	)

	_write_text(path, var_to_str({"version": 1, "balance": 1}))
	_check_equal(
		AirportStateStoreScript.load_state(target, path),
		AirportStateStoreScript.Status.VERSION_MISMATCH,
		"a version 1 save is refused with VERSION_MISMATCH"
	)
	_write_text(
		path, var_to_str({"version": AirportStateStoreScript.SAVE_VERSION, "balance": 1})
	)
	_check_equal(
		AirportStateStoreScript.load_state(target, path),
		AirportStateStoreScript.Status.CORRUPT,
		"a missing field reports CORRUPT"
	)
	var bad_built: Dictionary = AirportStateStoreScript.to_payload(target)
	bad_built["built_items"] = "not a list"
	_write_text(path, var_to_str(bad_built))
	_check_equal(
		AirportStateStoreScript.load_state(target, path),
		AirportStateStoreScript.Status.CORRUPT,
		"a malformed built-items list reports CORRUPT"
	)
	_check_equal(target.gates.size(), gates_before, "the gate list is untouched")
	_check_equal(target.airport_name, name_before, "the name is untouched")

	AirportStateStoreScript.erase(path)
	_check(not AirportStateStoreScript.has_save(path), "the bad save is removed")
	_done()


## Writes raw text to a `user://` path for the failure cases.
func _write_text(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_check(false, "could not write %s" % path)
		return
	file.store_string(text)
	file.close()


func _case_schedule_save_and_load() -> void:
	var path: String = "user://test_flight_schedule.save"
	AirportStateStoreScript.erase(path)
	var source = FlightScheduleScript.build_sample()
	_check_equal(
		AirportStateStoreScript.save_schedule(source, path),
		AirportStateStoreScript.Status.SAVED,
		"the schedule is written"
	)
	_check(AirportStateStoreScript.has_save(path), "the schedule file exists")
	_check_equal(
		int(AirportStateStoreScript.schedule_payload(source)["version"]),
		AirportStateStoreScript.SAVE_VERSION,
		"the schedule payload uses the current version"
	)

	var target = FlightScheduleScript.new()
	_check_equal(
		AirportStateStoreScript.load_schedule(target, path),
		AirportStateStoreScript.Status.LOADED,
		"the schedule loads"
	)
	_check_equal(target.flight_count(), source.flight_count(), "every flight round trips")
	_check_equal(target.flight_count(), 8, "eight flights in the file")
	for flight_id in source.ids():
		var before: Dictionary = source.flight(flight_id)
		var after: Dictionary = target.flight(flight_id)
		_check_equal(int(after["gate"]), int(before["gate"]), "%s keeps its gate" % String(flight_id))
		_check_equal(
			int(after["arrival"]), int(before["arrival"]), "%s keeps its arrival" % String(flight_id)
		)
		_check_equal(
			int(after["departure"]),
			int(before["departure"]),
			"%s keeps its departure" % String(flight_id)
		)
		_check_equal(
			int(after["passengers"]),
			int(before["passengers"]),
			"%s keeps its passengers" % String(flight_id)
		)
		_check_equal(
			String(after["aircraft"]),
			String(before["aircraft"]),
			"%s keeps its aircraft" % String(flight_id)
		)
	_check_equal(target.total_passengers(), 1610, "the day's passengers round trip")
	_check_equal(str(target.peak_load()), str(source.peak_load()), "the peak round trips")
	_check_equal(target.validate(6).size(), 0, "the loaded schedule is valid")

	# Failures leave the schedule alone.
	var untouched = FlightScheduleScript.build_sample()
	var before_rows: String = str(untouched.to_rows())
	AirportStateStoreScript.erase(path)
	_check_equal(
		AirportStateStoreScript.load_schedule(untouched, path),
		AirportStateStoreScript.Status.MISSING,
		"a missing schedule reports MISSING"
	)
	_check_equal(str(untouched.to_rows()), before_rows, "a missing file changes nothing")
	_write_text(path, "not a schedule")
	_check_equal(
		AirportStateStoreScript.load_schedule(untouched, path),
		AirportStateStoreScript.Status.CORRUPT,
		"garbage reports CORRUPT"
	)
	_check_equal(str(untouched.to_rows()), before_rows, "a corrupt file changes nothing")
	_write_text(path, var_to_str({"version": 1, "flights": []}))
	_check_equal(
		AirportStateStoreScript.load_schedule(untouched, path),
		AirportStateStoreScript.Status.VERSION_MISMATCH,
		"another version is refused"
	)
	_write_text(path, var_to_str({"version": AirportStateStoreScript.SAVE_VERSION}))
	_check_equal(
		AirportStateStoreScript.load_schedule(untouched, path),
		AirportStateStoreScript.Status.CORRUPT,
		"a payload without flights is corrupt"
	)
	var bad_flights: Array = source.to_rows()
	bad_flights[0]["departure"] = 1
	_write_text(
		path,
		var_to_str({"version": AirportStateStoreScript.SAVE_VERSION, "flights": bad_flights})
	)
	_check_equal(
		AirportStateStoreScript.load_schedule(untouched, path),
		AirportStateStoreScript.Status.INVALID_STATE,
		"an impossible flight is refused"
	)
	_check_equal(str(untouched.to_rows()), before_rows, "an invalid file changes nothing")

	# The text helpers work without the disk.
	_check_equal(
		AirportStateStoreScript.load_schedule_from_text(
			target, var_to_str(AirportStateStoreScript.schedule_payload(source))
		),
		AirportStateStoreScript.Status.LOADED,
		"a schedule loads from text"
	)
	AirportStateStoreScript.erase(path)
	_check(not AirportStateStoreScript.has_save(path), "the test schedule file is removed")
	_done()


func _report() -> void:
	_check_equal(_cases, EXPECTED_CASES, "every registered case ran")
	_check(_checks > 0, "the suite ran at least one check")
	print("")
	print("----------------------------------------")
	if _failures == 0:
		print("RESULT: PASS - %d checks across %d cases." % [_checks, _cases])
		print("PASS: %d checks across %d cases." % [_checks, _cases])
	else:
		var summary: String = "FAIL: %d of %d checks failed across %d cases." % [
			_failures, _checks, _cases
		]
		print("RESULT: FAIL")
		print(summary)
		printerr(summary)


## Exit code for the process: 0 only when something actually ran and nothing
## failed.
func _exit_code() -> int:
	if _failures > 0 or _checks == 0 or _cases != EXPECTED_CASES:
		return 1
	return 0


# --- Preflight ---------------------------------------------------------------


## Records a failure for every script the suite needs but cannot use.
func _preflight() -> void:
	_current_case = "preflight"
	_check_script("airport_state.gd", AirportStateScript)
	_check_script("airport_state_store.gd", AirportStateStoreScript)
	_check_script("expansion_rules.gd", ExpansionRulesScript)
	_check_script("build_catalogue.gd", BuildCatalogueScript)
	_check_script("flight_schedule.gd", FlightScheduleScript)
	_check_script("terminal_capacity.gd", TerminalCapacityScript)
	_check_script("gate_state.gd", GateStateScript)
	_check_script("land_parcel.gd", LandParcelScript)
	_check_script("land_registry.gd", LandRegistryScript)
	_check_script("runway_state.gd", RunwayStateScript)
	_check_script("sample_airport.gd", SampleAirportScript)
	_check_script("data/world/airport_layout.gd", LayoutScript)


func _check_script(label: String, p_script: Variant) -> void:
	_checks += 1
	if p_script == null:
		_failures += 1
		_scripts_ok = false
		printerr("FAIL [preflight] %s did not load" % label)
		return
	if not (p_script is Script):
		_failures += 1
		_scripts_ok = false
		printerr("FAIL [preflight] %s is not a script" % label)
		return
	if not (p_script as Script).can_instantiate():
		_failures += 1
		_scripts_ok = false
		printerr("FAIL [preflight] %s cannot be instantiated (compile error?)" % label)


## Builds the sample world once for the preflight, only when every script
## loaded; returns `false` when the world came back unusable.
func _sample_world_built() -> bool:
	if not _scripts_ok:
		return false
	var world: Variant = SampleAirportScript.build_world(true)
	if world == null:
		return false
	if world.state == null or world.registry == null:
		return false
	return world.state.is_valid() and world.registry.parcel_count() > 0
