extends Control
## Airport Empire gameplay HUD (1280x720 landscape design canvas).
## Presentation only: no gameplay/economy logic. The integrator feeds data
## in with set_state_dict() / set_flights() / set_selected_flight() and
## listens to the signals below. Centre of the screen is intentionally
## left clear for the 3D airport (the root Control ignores mouse input).

signal flight_selected(flight_id: StringName)
signal land_requested
signal pause_requested

const FLIGHT_ROW_SCENE: PackedScene = preload("res://ui/components/flight_row.tscn")

var _rows: Array[Node] = []
var _flights_collapsed: bool = false
var _gates_collapsed: bool = false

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
@onready var _detail_code: Label = %DetailCode
@onready var _detail_badge: PanelContainer = %DetailBadge
@onready var _detail_gate: Label = %DetailGate
@onready var _detail_progress: VBoxContainer = %DetailProgress

func _ready() -> void:
	_hide_flights_btn.pressed.connect(func() -> void: set_flight_panel_collapsed(not _flights_collapsed))
	_hide_gates_btn.pressed.connect(func() -> void: set_gate_panel_collapsed(not _gates_collapsed))
	(%FlightsToggleBtn as Button).pressed.connect(func() -> void: set_flight_panel_collapsed(not _flights_collapsed))
	(%GatesToggleBtn as Button).pressed.connect(func() -> void: set_gate_panel_collapsed(not _gates_collapsed))
	(%LandBtn as Button).pressed.connect(func() -> void: land_requested.emit())
	var pause_btn: Node = _top_bar.get_node_or_null("HBox/PauseButton")
	if pause_btn is Button:
		(pause_btn as Button).pressed.connect(func() -> void: pause_requested.emit())

## Top bar + gates from an AirportState.to_dictionary() shaped Dictionary.
## Gates entries: {gate_index:int, status:String label, flight_id:String,
## aircraft_type:String}. A ready-made "gate_summary" {total,free,occupied}
## is used when present; otherwise counts are derived from "gates".
func set_state_dict(state: Dictionary) -> void:
	_top_bar.call("set_from_state_dict", state)
	var gates: Array = state.get("gates", [])
	_rebuild_gate_list(gates)
	var summary: Dictionary = state.get("gate_summary", {})
	if summary.is_empty():
		var free_count: int = 0
		var occupied_count: int = 0
		for g_v in gates:
			var g: Dictionary = g_v
			var st: String = String(g.get("status", "")).to_lower()
			if st.begins_with("free"):
				free_count += 1
			elif st.begins_with("occupied") or not String(g.get("flight_id", "")).is_empty():
				occupied_count += 1
		summary = {"total": gates.size(), "free": free_count, "occupied": occupied_count}
	_gate_summary.text = "Gates free: %d of %d (occupied: %d)" % [
		int(summary.get("free", 0)), int(summary.get("total", 0)), int(summary.get("occupied", 0))]

func _rebuild_gate_list(gates: Array) -> void:
	for child in _gate_list.get_children():
		_gate_list.remove_child(child)
		child.queue_free()
	for g_v in gates:
		var g: Dictionary = g_v
		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var line := "Gate %d — %s" % [int(g.get("gate_index", 0)) + 1, String(g.get("status", "-"))]
		var fid: String = String(g.get("flight_id", ""))
		if not fid.is_empty():
			line += " · %s" % fid
			var ac: String = String(g.get("aircraft_type", ""))
			if not ac.is_empty():
				line += " (%s)" % ac
		lbl.text = line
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

func set_flight_panel_collapsed(collapsed: bool) -> void:
	_flights_collapsed = collapsed
	_flight_body.visible = not collapsed
	_flight_title.visible = not collapsed
	_flight_panel.custom_minimum_size.x = 64.0 if collapsed else 340.0
	_hide_flights_btn.text = ">" if collapsed else "Hide"

func set_gate_panel_collapsed(collapsed: bool) -> void:
	_gates_collapsed = collapsed
	_gate_body.visible = not collapsed
	_gates_title.visible = not collapsed
	_gate_panel.custom_minimum_size.x = 64.0 if collapsed else 320.0
	_hide_gates_btn.text = "<" if collapsed else "Hide"

func _on_flight_row_selected(flight_id: StringName) -> void:
	for row in _rows:
		row.call("set_selected_row", StringName(row.get("flight_id")) == flight_id)
	flight_selected.emit(flight_id)
