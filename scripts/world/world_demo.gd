extends SceneTree

## Runnable demonstration of the world data layer: the airport state the HUD
## reads, the land parcels around it, and the purchase flow the interface will
## call.
##
## Run from the project root:
## [codeblock]
## godot --headless --path . --script scripts/world/world_demo.gd
## [/codeblock]
##
## No scene, no nodes and no flight simulation: the script builds the sample
## world with [SampleAirport] and drives the public API only.

const GateStateScript = preload("res://scripts/world/gate_state.gd")
const HudFormatterScript = preload("res://scripts/world/hud_formatter.gd")
const LayoutScript = preload("res://data/world/airport_layout.gd")
const LandRegistryScript = preload("res://scripts/world/land_registry.gd")
const RunwayStateScript = preload("res://scripts/world/runway_state.gd")
const SampleAirportScript = preload("res://scripts/world/sample_airport.gd")


func _init() -> void:
	print("=== Airport Empire - world data demo ===")
	print("NOTE: every balance, income, expense and parcel price below is a")
	print("      PLACEHOLDER. No economy service exists yet.")
	print("")

	var world = SampleAirportScript.build_world()
	_print_airport(world.state)
	_print_parcels(world.registry)
	_print_layout(world)
	_print_hud_formatting(world)
	_print_selection(world)
	_print_purchase_flow(world)
	_print_boundary()
	_print_summary(world)

	print("Demo complete.")
	quit(0)


func _print_airport(state: Variant) -> void:
	print("-- Airport -------------------------------------------------------")
	print("   name ............. %s (%s)" % [state.airport_name, String(state.airport_id)])
	print("   balance .......... %d" % state.balance)
	print("   income ........... %d" % state.total_income)
	print("   expenses ......... %d" % state.total_expenses)
	print("   net .............. %d" % state.net_income())
	print("   active flights ... %d" % state.active_flights)
	print("   passengers ....... %d" % state.passenger_count)
	print("   expansion level .. %d" % state.expansion_level)
	var gate_summary: Dictionary = state.gate_summary()
	print(
		"   gates ............ %d total, %d free, %d occupied"
		% [int(gate_summary["total"]), int(gate_summary["free"]), int(gate_summary["occupied"])]
	)
	for gate_state in state.gates:
		var flight: String = String(gate_state.flight_id)
		print(
			"      gate %d: %s%s"
			% [
				int(gate_state.gate_index),
				gate_state.status_label(),
				"" if flight.is_empty() else " (%s)" % flight,
			]
		)
	var runway_summary: Dictionary = state.runway_summary()
	print(
		"   runways .......... %d total, %d operational"
		% [int(runway_summary["total"]), int(runway_summary["operational"])]
	)
	for runway_state in state.runways:
		print(
			"      %s: %s"
			% [runway_state.display_name, runway_state.status_label()]
		)
	print("")


func _print_parcels(registry: Variant) -> void:
	print("-- Land parcels --------------------------------------------------")
	for parcel_id in registry.parcel_ids():
		var parcel = registry.get_parcel(parcel_id)
		print(
			"   %s  %s" % [String(parcel_id).rpad(16), parcel.display_name]
		)
		print(
			"      price %d, %s, %s, %d x %d m"
			% [
				int(parcel.purchase_price),
				parcel.ownership_label(),
				parcel.development_label(),
				int(parcel.size.x),
				int(parcel.size.y),
			]
		)
		var neighbours: Array[StringName] = parcel.neighbours
		print("      neighbours: %s" % ", ".join(_as_text(neighbours)))
	var land_summary: Dictionary = registry.summary()
	print(
		"   totals: %d parcels, %d owned, %d available, %d locked, level %d"
		% [
			int(land_summary["parcels"]),
			int(land_summary["owned"]),
			int(land_summary["available"]),
			int(land_summary["locked"]),
			int(land_summary["expansion_level"]),
		]
	)
	print("")


func _print_layout(world: Variant) -> void:
	print("-- World layout (1 unit = 1 m, airside +Z, runway along X) --------")
	var core = world.registry.get_parcel(&"core_terminal")
	print(
		"   core parcel ...... x %.0f..%.0f, z %.0f..%.0f"
		% [
			core.position.x - core.size.x * 0.5,
			core.position.x + core.size.x * 0.5,
			core.position.z - core.size.y * 0.5,
			core.position.z + core.size.y * 0.5,
		]
	)
	for landmark in LayoutScript.landmarks():
		var centre: Vector3 = landmark["position"]
		var footprint: Vector2 = landmark["size"]
		print(
			"   %s %s at (%.0f, %.0f), %.0f x %.0f m, inside the core: %s"
			% [
				String(landmark["kind"]).rpad(9),
				String(landmark["display_name"]),
				centre.x,
				centre.z,
				footprint.x,
				footprint.y,
				str(_inside(centre, footprint, core)),
			]
		)
	print("")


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


func _print_hud_formatting(world: Variant) -> void:
	print("-- HUD formatting (read-only helpers) ----------------------------")
	var money: Dictionary = HudFormatterScript.money_values(world.state)
	print(
		"   money ............ %s, %s, net %s"
		% [String(money["balance_label"]), String(money["total_income_label"]), String(money["net"])]
	)
	var gates: Dictionary = HudFormatterScript.gate_values(world.state)
	print(
		"   gates ............ %s (%s)"
		% [String(gates["label"]), String(gates["detail_label"])]
	)
	var flights: Dictionary = HudFormatterScript.flight_values(world.state)
	print(
		"   flights .......... %s, %s"
		% [String(flights["active_label"]), String(flights["passenger_label"])]
	)
	var parcels: Dictionary = HudFormatterScript.parcel_values(world.registry)
	print(
		"   parcels .......... %s, %s"
		% [String(parcels["level_label"]), String(parcels["owned_label"])]
	)
	print("")


func _print_selection(world: Variant) -> void:
	print("-- Selection contract: what the panel binds to -------------------")
	var view: Dictionary = world.parcel_view(&"ne_cargo", int(world.state.balance))
	print("   parcel ........... %s" % String(view["display_name"]))
	print("   price ............ %d" % int(view["purchase_price"]))
	print("   state ............ %s" % String(view["ownership_label"]))
	print("   development ...... %s" % String(view["development_label"]))
	print("   requirements ..... %s" % _or_dash(String(view["requirements_summary"])))
	print("   can request ...... %s" % str(bool(view["can_request_purchase"])))
	print("   can afford ....... %s" % str(bool(view["can_afford"])))
	print(
		"   blocked .......... %s (%d)" % [String(view["blocked_label"]), int(view["blocked_code"])]
	)
	print("")


func _print_purchase_flow(world: Variant) -> void:
	print("-- Purchase flow -------------------------------------------------")
	_report(world, "buy the core terminal", &"core_terminal")
	_report(world, "buy an unknown parcel", &"parcel_moon")
	_report(world, "buy locked parking", &"se_parking")
	_report(world, "buy the runway extension", &"north_strip")
	_report(world, "buy the cargo yard", &"ne_cargo")
	_report(world, "buy the cargo yard twice", &"ne_cargo")
	_report(world, "buy the runway extension", &"north_strip")
	_report(world, "buy the fuel depot", &"west_fuel")
	print("")


func _print_boundary() -> void:
	print("-- Economy boundary ----------------------------------------------")
	var world = SampleAirportScript.build_world(false)
	var before: int = world.registry.ownership_of(&"west_fuel")
	var code: int = world.request_purchase(&"west_fuel")
	print(
		"   without an economy service: %s (ownership unchanged: %s)"
		% [
			LandRegistryScript.result_to_string(code),
			str(world.registry.ownership_of(&"west_fuel") == before),
		]
	)
	print(
		"   the registry asks the economy service; it never moves money itself."
	)
	print("")


func _print_summary(world: Variant) -> void:
	print("-- Summary -------------------------------------------------------")
	var land: Dictionary = world.state.land_summary()
	print(
		"   land ............. %d owned, %d locked, expansion level %d"
		% [int(land["owned"]), int(land["locked"]), int(land["expansion_level"])]
	)
	print("   balance .......... %d" % world.state.balance)
	var problems: Array[String] = world.registry.validate_data()
	if problems.is_empty():
		print("   data ............. consistent, no problems")
	else:
		print("   data ............. %d problems" % problems.size())
		for problem in problems:
			print("      %s" % problem)
	print("")


func _report(world: Variant, label: String, parcel_id: StringName) -> void:
	var code: int = world.request_purchase(parcel_id)
	print(
		"   %s -> %s (balance %d, level %d)"
		% [
			label.rpad(26),
			LandRegistryScript.result_to_string(code),
			int(world.state.balance),
			int(world.registry.expansion_level()),
		]
	)


func _or_dash(value: String) -> String:
	return "-" if value.is_empty() else value


func _as_text(ids: Array[StringName]) -> Array[String]:
	var text: Array[String] = []
	for parcel_id in ids:
		text.append(String(parcel_id))
	return text
