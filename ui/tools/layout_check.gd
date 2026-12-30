extends SceneTree
## Layout verification for ui/hud.tscn + ui/demo/ui_demo.tscn at the
## resolution given by the first user arg ("1280x720" / "2400x1080").
## Run (windowed, so the window size is honoured):
##   godot --path . --resolution 1280x720 \
##     --script res://ui/tools/layout_check.gd -- 1280x720
## If the desktop is smaller than the requested size, render offscreen:
##   godot --headless --path . --script res://ui/tools/layout_check.gd -- 2400x1080 offscreen
## (SubViewport of that size with the project's canvas_items/expand stretch).
## Checks: panels start closed, open one at a time from the bottom bar,
## side panel width (about 280 px at 1280x720), slim top and bottom bars,
## Land panel and Gate panel never overlap, centre strip clear, contents
## inside their panels, touch targets >= 48 px. Exit 0 = pass.

const PANEL_WIDTH: float = 252.0
const BAR_MAX_HEIGHT: float = 60.0

var _failures: int = 0

func _init() -> void:
	_run()

func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("PASS ", name, " ", detail)
	else:
		_failures += 1
		print("FAIL ", name, " ", detail)

func _children_within(container: Control, parent_rect: Rect2, tol: float = 1.0) -> bool:
	var ok: bool = true
	for child in container.get_children():
		if child is Control and (child as Control).visible:
			var r: Rect2 = (child as Control).get_global_rect()
			if r.position.x < parent_rect.position.x - tol or r.end.x > parent_rect.end.x + tol:
				ok = false
				print("  outside: ", child.name, " ", r, " parent ", parent_rect)
	return ok

func _run() -> void:
	var args: Array = OS.get_cmdline_user_args()
	var expected := Vector2i(1280, 720)
	if args.size() > 0:
		var parts: PackedStringArray = String(args[0]).split("x")
		if parts.size() == 2:
			expected = Vector2i(int(parts[0]), int(parts[1]))
	var use_offscreen: bool = args.size() > 1 and String(args[1]) == "offscreen"
	var host: Viewport = root
	var host_vp: SubViewport = null
	# Canvas size after the project's canvas_items/expand stretch (base 1152x648).
	var canvas_expected := Vector2i(1152, 648)
	if expected.x * 648 > expected.y * 1152:
		canvas_expected = Vector2i(int(roundf(648.0 * float(expected.x) / float(expected.y))), 648)
	else:
		canvas_expected = Vector2i(1152, int(roundf(1152.0 * float(expected.y) / float(expected.x))))
	if use_offscreen:
		# Layout is measured in canvas units, so an offscreen viewport of the
		# canvas size gives the same rects as a window of the requested size.
		host_vp = SubViewport.new()
		host_vp.size = canvas_expected
		root.add_child(host_vp)
		host = host_vp
		for i in 4:
			await process_frame
	await process_frame
	await process_frame
	var vp: Vector2i = host_vp.size if host_vp != null else root.size
	print("viewport actual=", vp, " expected=", expected, " canvas=", canvas_expected, " offscreen=", use_offscreen)
	_check("viewport/canvas size matches request", vp == (canvas_expected if use_offscreen else expected))

	# --- HUD checks ---
	var hud_scene: PackedScene = load("res://ui/hud.tscn")
	var hud: Node = hud_scene.instantiate()
	host.add_child(hud)
	await process_frame
	await process_frame
	await process_frame
	hud.call("set_state_dict", {"airport_name": "International Airport", "balance": 24500, "passenger_count": 1480, "active_flights": 2,
		"gates": [
			{"gate_index": 0, "status": "Occupied", "flight_id": "FL001", "aircraft_type": "Medium"},
			{"gate_index": 1, "status": "Free", "flight_id": "", "aircraft_type": ""},
			{"gate_index": 2, "status": "Locked", "flight_id": "", "aircraft_type": ""},
			{"gate_index": 3, "status": "Locked", "flight_id": "", "aircraft_type": ""},
		]})
	hud.call("set_flights", [
		{"flight_id": "FL001", "aircraft_type": "Medium", "route": "NOR - SKP", "status_label": "At gate", "status_kind": "ok", "gate_label": "Gate 1"},
		{"flight_id": "FL002", "aircraft_type": "Small", "route": "SKP - NOR", "status_label": "Taxiing in", "status_kind": "info", "gate_label": "Gate 2"},
	])
	hud.call("set_selected_flight", {"flight_id": "FL001", "status_label": "At gate", "status_kind": "ok", "gate_label": "Gate 1", "turnaround_pct": 62.0})
	await process_frame
	await process_frame
	# NOTE: project stretch is canvas_items/expand from a 1152x648 base, so
	# control rects live in canvas (pre-stretch) coordinates. Physical px on
	# the window = canvas px * (window width / canvas width).
	var hud_size: Vector2 = (hud as Control).size
	var scale: float = float(expected.x) / hud_size.x
	var view_rect := Rect2(Vector2.ZERO, hud_size)
	var topbar: Control = hud.get_node("Layout/TopBar")
	var bottombar: Control = hud.get_node("Layout/BottomBar")
	var flight_panel: Control = hud.get_node("%FlightPanel")
	var gate_panel: Control = hud.get_node("%GatePanel")
	var land_panel: Control = hud.get_node("%LandPanel")
	var centre: Control = hud.get_node("Layout/Middle/Centre")
	var flights_btn: Button = hud.get_node("%FlightsToggleBtn")
	var gates_btn: Button = hud.get_node("%GatesToggleBtn")
	var land_btn: Button = hud.get_node("%LandBtn")

	print("canvas=", hud_size, " window=", vp, " scale=", snappedf(scale, 0.001))
	print("topbar=", topbar.get_global_rect(), " bottombar=", bottombar.get_global_rect())
	_check("topbar full width", topbar.get_global_rect().size.x >= hud_size.x - 2.0, str(topbar.get_global_rect()))
	_check("topbar inside viewport", view_rect.encloses(topbar.get_global_rect()))
	_check("topbar slim (<= 60 canvas px, was ~72)", topbar.get_global_rect().size.y <= BAR_MAX_HEIGHT, "h=" + str(topbar.get_global_rect().size.y))
	_check("bottombar anchored to bottom", absf(bottombar.get_global_rect().end.y - hud_size.y) <= 2.0, str(bottombar.get_global_rect()))
	_check("bottombar slim (<= 60 canvas px, was ~72)", bottombar.get_global_rect().size.y <= BAR_MAX_HEIGHT, "h=" + str(bottombar.get_global_rect().size.y))

	# Panels start closed.
	_check("panels closed at start", not flight_panel.visible and not gate_panel.visible and not land_panel.visible,
		"flights=%s gates=%s land=%s" % [flight_panel.visible, gate_panel.visible, land_panel.visible])
	_check("open panel empty at start", StringName(hud.call("get_open_panel")) == &"", str(hud.call("get_open_panel")))
	_check("centre full width when closed", absf(centre.get_global_rect().size.x - hud_size.x) <= 2.0, str(centre.get_global_rect()))

	# Open from the bottom bar: Flights.
	flights_btn.emit_signal("pressed")
	await process_frame
	await process_frame
	_check("Flights button opens only the flight panel", flight_panel.visible and not gate_panel.visible and not land_panel.visible)
	_check("flight panel inside viewport", view_rect.encloses(flight_panel.get_global_rect()), str(flight_panel.get_global_rect()))
	_check("flight panel width = 252 canvas px", absf(flight_panel.size.x - PANEL_WIDTH) <= 1.5, "w=" + str(flight_panel.size.x))
	if expected == Vector2i(1280, 720):
		var pw_phys: float = flight_panel.size.x * scale
		_check("flight panel ~280 px on 1280x720", absf(pw_phys - 280.0) <= 10.0, "px=" + str(snappedf(pw_phys, 0.1)))
	_check("centre clear of flight panel", not centre.get_global_rect().intersects(flight_panel.get_global_rect()), str(centre.get_global_rect()))
	_check("centre width >= 60% when one panel open", centre.size.x >= hud_size.x * 0.6, "centre=" + str(centre.size))
	var list: Control = hud.get_node("%FlightList")
	var rows_ok: bool = true
	for row in list.get_children():
		var rr: Rect2 = (row as Control).get_global_rect()
		var pr: Rect2 = flight_panel.get_global_rect()
		if rr.position.x < pr.position.x - 1.0 or rr.end.x > pr.end.x + 1.0:
			rows_ok = false
			print("  row overflow: ", rr, " panel ", pr)
	_check("flight rows within panel width", rows_ok)

	# Gates button closes Flights and opens Gates.
	gates_btn.emit_signal("pressed")
	await process_frame
	await process_frame
	_check("Gates button opens only the gate panel", gate_panel.visible and not flight_panel.visible and not land_panel.visible)
	_check("gate panel inside viewport", view_rect.encloses(gate_panel.get_global_rect()), str(gate_panel.get_global_rect()))
	_check("gate panel width = 252 canvas px", absf(gate_panel.size.x - PANEL_WIDTH) <= 1.5, "w=" + str(gate_panel.size.x))
	if expected == Vector2i(1280, 720):
		var gw_phys: float = gate_panel.size.x * scale
		_check("gate panel ~280 px on 1280x720", absf(gw_phys - 280.0) <= 10.0, "px=" + str(snappedf(gw_phys, 0.1)))
	_check("centre clear of gate panel", not centre.get_global_rect().intersects(gate_panel.get_global_rect()), str(centre.get_global_rect()))
	_check("gate list inside gate panel width", _children_within(hud.get_node("%GateList"), gate_panel.get_global_rect()))
	_check("gate summary text", (hud.get_node("%GateSummary") as Label).text.begins_with("Gates free: 1 of 2"), (hud.get_node("%GateSummary") as Label).text)

	# Land button closes Gates and opens Land. Land and Gate never overlap.
	land_btn.emit_signal("pressed")
	await process_frame
	await process_frame
	_check("Land button opens only the land panel", land_panel.visible and not gate_panel.visible and not flight_panel.visible)
	_check("land panel inside viewport", view_rect.encloses(land_panel.get_global_rect()), str(land_panel.get_global_rect()))
	_check("land panel width = 252 canvas px", absf(land_panel.size.x - PANEL_WIDTH) <= 1.5, "w=" + str(land_panel.size.x))
	if expected == Vector2i(1280, 720):
		var lw_phys: float = land_panel.size.x * scale
		_check("land panel ~280 px on 1280x720", absf(lw_phys - 280.0) <= 10.0, "px=" + str(snappedf(lw_phys, 0.1)))
	# Both panels use the same right-hand slot. While the land panel is open
	# the gate panel must be hidden, so the two can never overlap on screen.
	var both_visible: bool = land_panel.visible and gate_panel.visible
	var same_slot: bool = absf(land_panel.get_global_rect().end.x - gate_panel.get_global_rect().end.x) <= 1.0
	_check("land panel never overlaps gate panel (gate hidden, same right slot)", not both_visible and same_slot,
		"gate_visible=%s land_visible=%s land=%s gate=%s" % [gate_panel.visible, land_panel.visible, land_panel.get_global_rect(), gate_panel.get_global_rect()])
	_check("land contents inside land panel width", _children_within(land_panel, land_panel.get_global_rect()))
	_check("centre clear of land panel", not centre.get_global_rect().intersects(land_panel.get_global_rect()), str(centre.get_global_rect()))

	# Cycle all panels: never more than one visible, never overlapping.
	var all_ok: bool = true
	for i in 6:
		var btn: Button = [flights_btn, gates_btn, land_btn][i % 3] as Button
		btn.emit_signal("pressed")
		await process_frame
		var visible_panels: Array[Control] = []
		for p in [flight_panel, gate_panel, land_panel]:
			if (p as Control).visible:
				visible_panels.append(p as Control)
		if visible_panels.size() > 1:
			all_ok = false
			print("  more than one panel visible: ", visible_panels)
		if land_panel.visible and gate_panel.visible:
			all_ok = false
			print("  land + gates both visible")
		if visible_panels.size() == 1 and visible_panels[0].get_global_rect().intersects(centre.get_global_rect()):
			all_ok = false
			print("  visible panel overlaps centre: ", visible_panels[0].name)
	_check("panel toggle cycle: at most one open, never overlaps", all_ok)

	# Back-compat collapse API.
	hud.call("set_flight_panel_collapsed", false)
	await process_frame
	_check("set_flight_panel_collapsed(false) opens flights", flight_panel.visible and not gate_panel.visible and not land_panel.visible)
	hud.call("set_flight_panel_collapsed", true)
	await process_frame
	_check("set_flight_panel_collapsed(true) closes flights", not flight_panel.visible)
	hud.call("set_gate_panel_collapsed", false)
	await process_frame
	_check("set_gate_panel_collapsed(false) opens gates", gate_panel.visible and not flight_panel.visible and not land_panel.visible)
	hud.call("set_gate_panel_collapsed", true)
	await process_frame
	_check("set_gate_panel_collapsed(true) closes gates", not gate_panel.visible)

	var touch_ok: bool = true
	for path in ["Layout/BottomBar/HBox/FlightsToggleBtn", "Layout/BottomBar/HBox/GatesToggleBtn", "Layout/BottomBar/HBox/LandBtn", "Layout/TopBar/HBox/PauseButton"]:
		var b: Control = hud.get_node_or_null(path)
		if b == null or b.get_combined_minimum_size().y < 48.0:
			touch_ok = false
			print("  small target: ", path, " min=", b.get_combined_minimum_size() if b else "missing")
	_check("touch targets >= 48px", touch_ok)
	host.remove_child(hud)
	hud.queue_free()
	await process_frame

	# --- Demo overlay checks ---
	var demo_scene: PackedScene = load("res://ui/demo/ui_demo.tscn")
	var demo: Node = demo_scene.instantiate()
	host.add_child(demo)
	await process_frame
	await process_frame
	await process_frame
	var demo_rect := Rect2(Vector2.ZERO, (demo as Control).size)
	var demo_bar: Control = demo.get_node("%DemoBar")
	var demo_hud: Node = demo.get_node("%HUD")
	var demo_land: Control = demo_hud.get_node("%LandPanel")
	var demo_gate: Control = demo_hud.get_node("%GatePanel")
	var bg: ColorRect = demo.get_node("Layout/Body/Bg")
	_check("demo panels closed at start", not demo_land.visible and not demo_gate.visible)
	_check("demo backdrop is mid-grey", bg.color.is_equal_approx(Color(0.5, 0.5, 0.5, 1.0)), str(bg.color))
	(demo_hud.get_node("%LandBtn") as Button).emit_signal("pressed")
	await process_frame
	await process_frame
	_check("demo land panel inside viewport", demo_rect.encloses(demo_land.get_global_rect()), str(demo_land.get_global_rect()))
	_check("demo land panel open, gate panel closed", demo_land.visible and not demo_gate.visible)
	_check("demo bar inside viewport", demo_rect.encloses(demo_bar.get_global_rect()), str(demo_bar.get_global_rect()))
	var buy_min: Vector2 = (demo_land.get_node("%BuyButton") as Control).get_combined_minimum_size()
	_check("land Buy target >= 48px", buy_min.y >= 48.0, str(buy_min))
	var gate_lines: Array[String] = []
	for lbl in (demo_hud.get_node("%GateList") as Node).get_children():
		gate_lines.append((lbl as Label).text)
	var locked: int = 0
	var working_ok: bool = true
	for i in gate_lines.size():
		if gate_lines[i].contains("Locked"):
			locked += 1
		elif i >= 2:
			working_ok = false
	_check("demo sample: 4 gates, 2 working first, rest locked", gate_lines.size() == 4 and locked == 2 and working_ok, str(gate_lines))
	host.remove_child(demo)
	demo.queue_free()
	await process_frame
	print("LAYOUT CHECK failures=", _failures, " viewport=", vp)
	quit(1 if _failures > 0 else 0)
