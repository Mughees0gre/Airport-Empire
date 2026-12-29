extends SceneTree
## Layout verification for ui/hud.tscn + ui/demo/ui_demo.tscn at the
## resolution given by the first user arg ("1280x720" / "2400x1080").
## Run (Xvfb so the window size is honoured):
##   xvfb-run -a godot --path . --resolution 1280x720 \
##     --script res://ui/tools/layout_check.gd -- 1280x720
## Checks: panels inside the viewport, centre strip clear of both side
## panels, top/bottom bars anchored, touch targets >= 48px. Exit 0 = pass.

var _failures: int = 0

func _init() -> void:
	_run()

func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("PASS ", name, " ", detail)
	else:
		_failures += 1
		print("FAIL ", name, " ", detail)

func _run() -> void:
	var args: Array = OS.get_cmdline_user_args()
	var expected := Vector2i(1280, 720)
	if args.size() > 0:
		var parts: PackedStringArray = String(args[0]).split("x")
		if parts.size() == 2:
			expected = Vector2i(int(parts[0]), int(parts[1]))
	await process_frame
	await process_frame
	var vp: Vector2i = root.size
	print("viewport actual=", vp, " expected=", expected)
	_check("viewport size matches request", vp == expected)

	# --- HUD checks ---
	var hud_scene: PackedScene = load("res://ui/hud.tscn")
	var hud: Node = hud_scene.instantiate()
	root.add_child(hud)
	await process_frame
	await process_frame
	await process_frame
	hud.call("set_state_dict", {"airport_name": "International Airport", "balance": 24500, "passenger_count": 1480, "active_flights": 3,
		"gates": [{"gate_index": 0, "status": "Free", "flight_id": "", "aircraft_type": ""}]})
	hud.call("set_flights", [
		{"flight_id": "FL001", "aircraft_type": "Medium", "route": "NOR - SKP", "status_label": "At gate", "status_kind": "ok", "gate_label": "Gate 1"},
		{"flight_id": "FL003", "aircraft_type": "Small", "route": "SKP - NOR", "status_label": "Waiting for runway", "status_kind": "warn", "gate_label": "Gate 3"},
	])
	await process_frame
	await process_frame
	# NOTE: project stretch is canvas_items/expand from a 1152x648 base, so
	# control rects live in canvas (pre-stretch) coordinates. Compare like
	# with like: HUD children against the HUD root size, demo against demo.
	var view_rect := Rect2(Vector2.ZERO, (hud as Control).size)
	var topbar: Control = hud.get_node("Layout/TopBar")
	var bottombar: Control = hud.get_node("Layout/BottomBar")
	var flight_panel: Control = hud.get_node("Layout/Middle/FlightPanel")
	var gate_panel: Control = hud.get_node("Layout/Middle/GatePanel")
	var centre: Control = hud.get_node("Layout/Middle/Centre")
	_check("topbar full width", topbar.get_global_rect().size.x >= (hud as Control).size.x - 2.0, str(topbar.get_global_rect()))
	_check("topbar inside viewport", view_rect.encloses(topbar.get_global_rect()))
	_check("bottombar anchored to bottom", absf(bottombar.get_global_rect().end.y - (hud as Control).size.y) <= 2.0, str(bottombar.get_global_rect()))
	_check("flight panel inside viewport", view_rect.encloses(flight_panel.get_global_rect()), str(flight_panel.get_global_rect()))
	_check("gate panel inside viewport", view_rect.encloses(gate_panel.get_global_rect()), str(gate_panel.get_global_rect()))
	_check("centre clear of flight panel", not centre.get_global_rect().intersects(flight_panel.get_global_rect()), str(centre.get_global_rect()))
	_check("centre clear of gate panel", not centre.get_global_rect().intersects(gate_panel.get_global_rect()))
	_check("centre width >= 25% viewport", centre.size.x >= (hud as Control).size.x * 0.25, "centre=" + str(centre.size))
	var touch_ok: bool = true
	for path in ["Layout/BottomBar/HBox/FlightsToggleBtn", "Layout/BottomBar/HBox/GatesToggleBtn", "Layout/BottomBar/HBox/LandBtn", "Layout/TopBar/HBox/PauseButton"]:
		var b: Control = hud.get_node_or_null(path)
		if b == null or b.get_combined_minimum_size().y < 48.0:
			touch_ok = false
			print("  small target: ", path, " min=", b.get_combined_minimum_size() if b else "missing")
	_check("touch targets >= 48px", touch_ok)
	var rows_ok: bool = true
	var list: Control = hud.get_node("Layout/Middle/FlightPanel/FlightVBox/FlightBody/FlightList")
	for row in list.get_children():
		var rr: Rect2 = (row as Control).get_global_rect()
		var pr: Rect2 = flight_panel.get_global_rect()
		if rr.position.x < pr.position.x - 1.0 or rr.end.x > pr.end.x + 1.0:
			rows_ok = false
	_check("flight rows within panel width", rows_ok)
	# Collapse behaviour keeps panels inside the viewport too.
	hud.call("set_flight_panel_collapsed", true)
	hud.call("set_gate_panel_collapsed", true)
	await process_frame
	await process_frame
	_check("collapsed panels inside viewport", view_rect.encloses(flight_panel.get_global_rect()) and view_rect.encloses(gate_panel.get_global_rect()), str(flight_panel.get_global_rect()))
	hud.call("set_flight_panel_collapsed", false)
	hud.call("set_gate_panel_collapsed", false)
	await process_frame
	root.remove_child(hud)
	hud.queue_free()
	await process_frame

	# --- Demo overlay checks ---
	var demo_scene: PackedScene = load("res://ui/demo/ui_demo.tscn")
	var demo: Node = demo_scene.instantiate()
	root.add_child(demo)
	await process_frame
	await process_frame
	await process_frame
	var demo_rect := Rect2(Vector2.ZERO, (demo as Control).size)
	var land_panel: Control = demo.get_node("%LandPanel")
	var demo_bar: Control = demo.get_node("%DemoBar")
	_check("demo land panel inside viewport", demo_rect.encloses(land_panel.get_global_rect()), str(land_panel.get_global_rect()))
	_check("demo bar inside viewport", demo_rect.encloses(demo_bar.get_global_rect()), str(demo_bar.get_global_rect()))
	var buy_min: Vector2 = (land_panel.get_node("%BuyButton") as Control).get_combined_minimum_size()
	_check("land Buy target >= 48px", buy_min.y >= 48.0, str(buy_min))
	print("LAYOUT CHECK failures=", _failures, " viewport=", vp)
	quit(1 if _failures > 0 else 0)
