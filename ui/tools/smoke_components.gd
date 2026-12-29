extends SceneTree
## Headless smoke test for ui/components: instantiates every component,
## calls its public API with sample AirportState/parcel_view-shaped data,
## prints scene-tree rects. Exit 0 = pass.
##   godot --headless --path . --script res://ui/tools/smoke_components.gd

const PATHS: Array[String] = [
	"res://ui/components/stat_chip.tscn",
	"res://ui/components/status_badge.tscn",
	"res://ui/components/flight_row.tscn",
	"res://ui/components/ui_progress_bar.tscn",
	"res://ui/components/ui_panel.tscn",
	"res://ui/components/top_bar.tscn",
	"res://ui/components/ui_button.tscn",
	"res://ui/components/confirm_dialog.tscn",
]

func _init() -> void:
	_run()

func _run() -> void:
	var failures: int = 0
	var holder := VBoxContainer.new()
	root.add_child(holder)
	for p in PATHS:
		var scene: PackedScene = load(p)
		if scene == null:
			failures += 1
			print("FAIL load ", p)
			continue
		var inst: Node = scene.instantiate()
		holder.add_child(inst)
		await process_frame
		print("OK instance ", p, " size=", (inst as Control).size if inst is Control else "n/a")
		if p.ends_with("stat_chip.tscn"):
			inst.call("set_data", "Money", "24,500", "$", Color(1, 0.8, 0.3))
		elif p.ends_with("status_badge.tscn"):
			inst.call("set_status", "On time", 0)
		elif p.ends_with("flight_row.tscn"):
			inst.set("flight_id", &"FL001")
			inst.call("setup", {"flight_id": "FL001", "aircraft_type": "Medium", "route": "NOR - SKP", "status_label": "Waiting for runway", "status_kind": "warn", "gate_label": "Gate 2"})
			inst.call("set_selected_row", true)
			inst.connect("selected", func(id: StringName) -> void: print("  row selected -> ", id))
			inst.emit_signal("selected", &"FL001")
		elif p.ends_with("ui_progress_bar.tscn"):
			inst.call("set_progress", 62.0, Color(0.9, 0.63, 0.23), "Turnaround 62%")
		elif p.ends_with("ui_panel.tscn"):
			inst.call("set_title", "Gates")
		elif p.ends_with("top_bar.tscn"):
			inst.call("set_from_state_dict", {"airport_name": "International Airport", "balance": 24500, "passenger_count": 1480, "active_flights": 3})
			inst.call("set_balance", 17000)
		elif p.ends_with("confirm_dialog.tscn"):
			inst.connect("confirmed", func() -> void: print("  dialog confirmed"))
			inst.call("show_dialog", "Buy parcel?", "Northeast Cargo Yard - 7,500 credits")
			await process_frame
			inst.emit_signal("confirmed")
			inst.call("hide_dialog")
	print("SMOKE DONE failures=", failures)
	quit(1 if failures > 0 else 0)
