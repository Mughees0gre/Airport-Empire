extends Control
## Airport Empire gameplay HUD (1280x720 landscape design canvas).
## Presentation only: no gameplay/economy logic. The integrator feeds data
## in with set_state_dict() / set_flights() / set_selected_flight() and
## listens to the signals below. Centre of the screen is intentionally
## left clear for the 3D airport (the root Control ignores mouse input).
##
## Side panels: the three side panels (Flights, Gates, Land) start closed.
## They open from the bottom bar, one at a time. Opening one panel closes
## the others, so the Land panel and the Gate panel are never both visible.

signal flight_selected(flight_id: StringName)
signal land_requested
signal pause_requested
## Emitted when the open side panel changes. "" means all panels are closed.
signal panel_changed(panel: StringName)

const FLIGHT_ROW_SCENE: PackedScene = preload("res://ui/components/flight_row.tscn")
const PANEL_FLIGHTS: StringName = &"flights"
const PANEL_GATES: StringName = &"gates"
const PANEL_LAND: StringName = &"land"
const PANELS: Array[StringName] = [PANEL_FLIGHTS, PANEL_GATES, PANEL_LAND]
## 252 canvas units = about 280 px on a 1280x720 window (stretch base
## 1152x648, scale 1.111).
const PANEL_WIDTH: float = 252.0

const MUTED_COLOR: Color = Color(0.624, 0.69, 0.8, 1)

var _open_panel: StringName = &""
var _rows: Array[Node] = []

@onready var _top_bar: PanelContainer = %TopBar
@onready var _flight_panel: PanelContainer = %FlightPanel
@onready var _flight_title: Label = %FlightsTitle
@onready var _flight_body: ScrollContainer = %FlightBody
@onready var _flight_list: VBoxContainer = %FlightList
@onready var _hide_flights_btn: Button = %HideFlightsBtn
@onready var _gate_panel: PanelContainer = %GatePanel
@onready var _gates_title: Label = %GatesTitle
@onready var _gate_body: VBoxContainer = %GateBody
@onready var _hide_gates_btn: Button = %HideGatesBtn
@onready var _gate_summary: Label = %GateSummary
@onready var _gate_list: VBoxContainer = %GateList
@onready var _land_panel: PanelContainer = %LandPanel
@onready var _detail_code: Label = %DetailCode
@onready var _detail_badge: PanelContainer = %DetailBadge
@onready var _detail_gate: Label = %DetailGate
@onready var _detail_progress: VBoxContainer = %DetailProgress

func _ready() -> void:
	_hide_flights_btn.pressed.connect(close_panels)
	_hide_gates_btn.pressed.connect(close_panels)
	(%FlightsToggleBtn as Button).pressed.connect(func() -> void: toggle_panel(PANEL_FLIGHTS))
	(%GatesToggleBtn as Button).pressed.connect(func() -> void: toggle_panel(PANEL_GATES))
	(%LandBtn as Button).pressed.connect(_on_land_pressed)
	var pause_btn: Node = _top_bar.get_node_or_null("HBox/PauseButton")
	if pause_btn is Button:
		(pause_btn as Button).pressed.connect(func() -> void: pause_requested.emit())
	close_panels()

## Name of the open side panel: "flights", "gates", "land", or "".
func get_open_panel() -> StringName:
	return _open_panel

## The land purchase panel node (set_parcel_view() / purchase_requested).
func get_land_panel() -> Control:
	return _land_panel

## Open the given side panel and close the others. Same panel twice = no-op.
func open_panel(panel: StringName) -> void:
	if not PANELS.has(panel):
		return
	_open_panel = panel
	_apply_panel_state()
	panel_changed.emit(_open_panel)

## Close every side panel.
func close_panels() -> void:
	if _open_panel == &"":
		_apply_panel_state()
		return
	_open_panel = &""
	_apply_panel_state()
	panel_changed.emit(_open_panel)

## Bottom-bar button action: open the panel, or close it if already open.
func toggle_panel(panel: StringName) -> void:
	if _open_panel == panel:
		close_panels()
	else:
		open_panel(panel)

func _apply_panel_state() -> void:
	_flight_panel.visible = _open_panel == PANEL_FLIGHTS
	_gate_panel.visible = _open_panel == PANEL_GATES
	_land_panel.visible = _open_panel == PANEL_LAND

func _on_land_pressed() -> void:
	if _open_panel == PANEL_LAND:
		close_panels()
		return
	land_requested.emit()
	open_panel(PANEL_LAND)

## Back-compat helpers. collapsed = true closes the panel; false opens it
## (and closes the other panels).
func set_flight_panel_collapsed(collapsed: bool) -> void:
	if collapsed:
		if _open_panel == PANEL_FLIGHTS:
			close_panels()
	else:
		open_panel(PANEL_FLIGHTS)

func set_gate_panel_collapsed(collapsed: bool) -> void:
	if collapsed:
		if _open_panel == PANEL_GATES:
			close_panels()
	else:
		open_panel(PANEL_GATES)

## Top bar + gates from an AirportState.to_dictionary() shaped Dictionary.
## Gates entries: {gate_index:int, status:String label, flight_id:String,
## aircraft_type:String}. A ready-made "gate_summary" {total,free,occupied}
## is used when present; otherwise counts are derived from the working
## (non-locked) gates in "gates". Locked gates are counted separately.
func set_state_dict(state: Dictionary) -> void:
	_top_bar.call("set_from_state_dict", state)
	var gates: Array = state.get("gates", [])
	_rebuild_gate_list(gates)
	var locked_count: int = 0
	var working_count: int = 0
	var free_count: int = 0
	var occupied_count: int = 0
	for g_v in gates:
		var g: Dictionary = g_v
		var st: String = String(g.get("status", "")).to_lower()
		if st.begins_with("locked"):
			locked_count += 1
			continue
		working_count += 1
		if st.begins_with("free"):
			free_count += 1
		elif st.begins_with("occupied") or not String(g.get("flight_id", "")).is_empty():
			occupied_count += 1
	var summary: Dictionary = state.get("gate_summary", {})
	if summary.is_empty():
		summary = {"total": working_count, "free": free_count, "occupied": occupied_count}
	var text := "Gates free: %d of %d (occupied: %d)" % [
		int(summary.get("free", 0)), int(summary.get("total", 0)), int(summary.get("occupied", 0))]
	if locked_count > 0:
		text += " · %d locked" % locked_count
	_gate_summary.text = text

func _rebuild_gate_list(gates: Array) -> void:
	for child in _gate_list.get_children():
		_gate_list.remove_child(child)
		child.queue_free()
	for g_v in gates:
		var g: Dictionary = g_v
		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var status_text: String = String(g.get("status", "-"))
		var line := "Gate %d — %s" % [int(g.get("gate_index", 0)) + 1, status_text]
		var fid: String = String(g.get("flight_id", ""))
		if not fid.is_empty():
			line += " · %s" % fid
			var ac: String = String(g.get("aircraft_type", ""))
			if not ac.is_empty():
				line += " (%s)" % ac
		lbl.text = line
		if status_text.to_lower().begins_with("locked"):
			lbl.add_theme_color_override("font_color", MUTED_COLOR)
		_gate_list.add_child(lbl)

## Replace the flight list. Each entry: {flight_id, aircraft_type, route,
## status_label, status_kind (ok|warn|bad|info|locked), gate_label}.
func set_flights(flights: Array) -> void:
	for child in _flight_list.get_children():
		_flight_list.remove_child(child)
		child.queue_free()
	_rows.clear()
	for f_v in flights:
		var row: Node = FLIGHT_ROW_SCENE.instantiate()
		_flight_list.add_child(row)
		row.call("setup", f_v)
		row.connect("selected", _on_flight_row_selected)
		_rows.append(row)

## Right-hand detail block for the tapped flight. Keys: flight_id,
## status_label, status_kind, gate_label, turnaround_pct (optional float).
func set_selected_flight(data: Dictionary) -> void:
	_detail_code.text = String(data.get("flight_id", "—"))
	var kind_name: String = String(data.get("status_kind", "info"))
	var kind_map: Dictionary = {"ok": 0, "warn": 1, "bad": 2, "info": 3, "locked": 4}
	_detail_badge.call("set_status", String(data.get("status_label", "-")), int(kind_map.get(kind_name, 3)))
	_detail_gate.text = "Gate: %s" % String(data.get("gate_label", "—"))
	if data.has("turnaround_pct"):
		var pct: float = float(data["turnaround_pct"])
		_detail_progress.call("set_progress", pct, Color(0.9098, 0.6314, 0.2353), "Turnaround %.0f%%" % pct)
	else:
		_detail_progress.call("set_progress", 0.0, Color(0.3725, 0.6275, 0.9255), "")

func _on_flight_row_selected(flight_id: StringName) -> void:
	for row in _rows:
		row.call("set_selected_row", StringName(row.get("flight_id")) == flight_id)
	flight_selected.emit(flight_id)
