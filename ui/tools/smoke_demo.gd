extends SceneTree
## Headless smoke test for ui/demo/ui_demo.tscn: checks panels start closed,
## opens each panel from the bottom bar, checks one-at-a-time and the
## gate sample data (two working gates, later ones locked), switches every
## land state, performs the mock purchase, prints evidence.
##   godot --headless --path . --script res://ui/tools/smoke_demo.gd

func _init() -> void:
	_run()

func _run() -> void:
	var scene: PackedScene = load("res://ui/demo/ui_demo.tscn")
	if scene == null:
		print("FAIL demo load")
		quit(1)
		return
	var demo: Node = scene.instantiate()
	root.add_child(demo)
	await process_frame
	await process_frame
	var failures: int = 0
	var hud: Node = demo.get_node("%HUD")
	var land: Node = demo.call("get_land_panel")
	var gate_panel: Control = hud.get_node("%GatePanel")
	var flight_panel: Control = hud.get_node("%FlightPanel")
	# Panels start closed.
	if land.visible or gate_panel.visible or flight_panel.visible:
		failures += 1
		print("FAIL panels not closed at start: land=", land.visible, " gates=", gate_panel.visible, " flights=", flight_panel.visible)
	else:
		print("PASS panels closed at start")
	# Open from the bottom bar, one at a time.
	(hud.get_node("%FlightsToggleBtn") as Button).emit_signal("pressed")
	await process_frame
	print("bottom Flights -> open=", hud.call("get_open_panel"), " flight_panel=", flight_panel.visible, " gate_panel=", gate_panel.visible, " land=", land.visible)
	if StringName(hud.call("get_open_panel")) != &"flights" or not flight_panel.visible or gate_panel.visible or land.visible:
		failures += 1
	(hud.get_node("%GatesToggleBtn") as Button).emit_signal("pressed")
	await process_frame
	print("bottom Gates -> open=", hud.call("get_open_panel"), " flight_panel=", flight_panel.visible, " gate_panel=", gate_panel.visible, " land=", land.visible)
	if StringName(hud.call("get_open_panel")) != &"gates" or flight_panel.visible or not gate_panel.visible or land.visible:
		failures += 1
	(hud.get_node("%LandBtn") as Button).emit_signal("pressed")
	await process_frame
	await process_frame
	print("bottom Land -> open=", hud.call("get_open_panel"), " flight_panel=", flight_panel.visible, " gate_panel=", gate_panel.visible, " land=", land.visible)
	if StringName(hud.call("get_open_panel")) != &"land" or flight_panel.visible or gate_panel.visible or not land.visible:
		failures += 1
	if gate_panel.visible and land.visible:
		failures += 1
		print("FAIL gate panel and land panel both visible")
	# Gate sample data: 2 working gates, locked later gates.
	var gate_lines: Array[String] = []
	for lbl in (hud.get_node("%GateList") as Node).get_children():
		gate_lines.append((lbl as Label).text)
	print("gate summary: ", (hud.get_node("%GateSummary") as Label).text)
	print("gate lines: ", gate_lines)
	var locked: int = 0
	for i in gate_lines.size():
		var is_locked: bool = gate_lines[i].contains("Locked")
		if is_locked:
			locked += 1
		elif i >= 2:
			failures += 1
			print("FAIL working gate after the first two: ", gate_lines[i])
	if gate_lines.size() != 4 or locked != 2:
		failures += 1
		print("FAIL gate sample: expected 4 gates with 2 locked")
	# Every land state.
	for pair in [["affordable", 0], ["lowfunds", 1], ["locked", 2], ["owned", 3]]:
		demo.call("show_land_state", pair[0])
		await process_frame
		var got: int = int(land.call("get_state"))
		print("demo state ", pair[0], " -> panel_state=", got, " visible=", land.visible, " open_panel=", hud.call("get_open_panel"))
		if got != int(pair[1]) or not land.visible or gate_panel.visible:
			failures += 1
	demo.call("hide_land_panel")
	await process_frame
	print("after hide: land visible=", land.visible, " open_panel='", hud.call("get_open_panel"), "'")
	if land.visible:
		failures += 1
	# Full mock purchase flow from the affordable state.
	demo.call("show_land_state", "affordable")
	await process_frame
	(land.get_node("%BuyButton") as Button).emit_signal("pressed")
	await process_frame
	var dialog: Control = land.get_node("%ConfirmDialog")
	print("dialog visible: ", dialog.visible)
	dialog.emit_signal("confirmed")
	await process_frame
	await process_frame
	print("after purchase: panel_state=", int(land.call("get_state")), " (3=owned expected)")
	if int(land.call("get_state")) != 3:
		failures += 1
	print("DEMO SMOKE failures=", failures)
	quit(1 if failures > 0 else 0)
