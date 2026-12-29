extends SceneTree
## Headless smoke test for ui/hud.tscn with sample AirportState-shaped data.
##   godot --headless --path . --script res://ui/tools/smoke_hud.gd

func _init() -> void:
	_run()

func _run() -> void:
	var scene: PackedScene = load("res://ui/hud.tscn")
	if scene == null:
		print("FAIL hud load")
		quit(1)
		return
	var hud: Node = scene.instantiate()
	root.add_child(hud)
	await process_frame
	await process_frame
	hud.connect("flight_selected", func(id: StringName) -> void: print("  HUD flight_selected -> ", id))
	hud.connect("land_requested", func() -> void: print("  HUD land_requested"))
	hud.connect("pause_requested", func() -> void: print("  HUD pause_requested"))
	hud.call("set_state_dict", {
		"airport_name": "International Airport", "balance": 24500,
		"passenger_count": 1480, "active_flights": 3,
		"gates": [
			{"gate_index": 0, "status": "Occupied", "flight_id": "FL001", "aircraft_type": "Medium"},
			{"gate_index": 1, "status": "Free", "flight_id": "", "aircraft_type": ""},
			{"gate_index": 2, "status": "Reserved", "flight_id": "FL003", "aircraft_type": "Small"},
			{"gate_index": 3, "status": "Locked", "flight_id": "", "aircraft_type": ""},
		],
	})
	hud.call("set_flights", [
		{"flight_id": "FL001", "aircraft_type": "Medium", "route": "NOR - SKP", "status_label": "At gate", "status_kind": "ok", "gate_label": "Gate 1"},
		{"flight_id": "FL003", "aircraft_type": "Small", "route": "SKP - NOR", "status_label": "Waiting for runway", "status_kind": "warn", "gate_label": "Gate 3"},
	])
	hud.call("set_selected_flight", {"flight_id": "FL001", "status_label": "At gate", "status_kind": "ok", "gate_label": "Gate 1", "turnaround_pct": 62.0})
	hud.emit_signal("flight_selected", &"FL001")
	hud.call("set_flight_panel_collapsed", true)
	hud.call("set_gate_panel_collapsed", true)
	await process_frame
	hud.call("set_flight_panel_collapsed", false)
	hud.call("set_gate_panel_collapsed", false)
	await process_frame
	var centre: Control = hud.get_node("Layout/Middle/Centre")
	var fp: Control = hud.get_node("Layout/Middle/FlightPanel")
	var gp: Control = hud.get_node("Layout/Middle/GatePanel")
	print("HUD OK centre=", centre.get_global_rect(), " flight_panel=", fp.get_global_rect(), " gate_panel=", gp.get_global_rect())
	quit(0)
