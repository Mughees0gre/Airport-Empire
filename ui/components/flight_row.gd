extends PanelContainer
## One flight in the operations list. Display only — no simulation logic.
## setup() consumes a plain Dictionary with these keys (integrator contract):
##   flight_id (String), aircraft_type (String), route (String),
##   status_label (String), status_kind (String: ok|warn|bad|info|locked),
##   gate_label (String)
## Emits selected(flight_id) on click / ui_accept.
## Layout fits a 280 px side panel (1280x720): line 1 = code + gate,
## line 2 = status, line 3 = aircraft type + route.

signal selected(flight_id: StringName)

const KIND_COLORS: Dictionary = {
	"ok": Color(0.2745, 0.7255, 0.4118),
	"warn": Color(0.9098, 0.6314, 0.2353),
	"bad": Color(0.8784, 0.3569, 0.3412),
	"info": Color(0.3725, 0.6275, 0.9255),
	"locked": Color(0.5059, 0.5804, 0.702),
}

var flight_id: StringName = &""

@onready var _dot: Panel = $VBox/Top/Dot
@onready var _code: Label = $VBox/Top/Code
@onready var _route: Label = $VBox/Route
@onready var _status: Label = $VBox/Status
@onready var _gate: Label = $VBox/Top/Gate

func setup(data: Dictionary) -> void:
	flight_id = StringName(String(data.get("flight_id", "")))
	_code.text = String(flight_id)
	var aircraft: String = String(data.get("aircraft_type", ""))
	var route: String = String(data.get("route", ""))
	_route.text = route
	if not aircraft.is_empty() and not route.is_empty():
		_route.text = "%s · %s" % [aircraft, route]
	elif not aircraft.is_empty():
		_route.text = aircraft
	_status.text = String(data.get("status_label", ""))
	_gate.text = String(data.get("gate_label", ""))
	_gate.visible = not _gate.text.is_empty()
	var kind: String = String(data.get("status_kind", "info"))
	var col: Color = KIND_COLORS.get(kind, KIND_COLORS["info"])
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(6)
	_dot.add_theme_stylebox_override("panel", sb)
	_status.add_theme_color_override("font_color", col)

func set_selected_row(is_selected: bool) -> void:
	var sb := StyleBoxFlat.new()
	if is_selected:
		sb.bg_color = Color(0.1137, 0.1725, 0.3059, 1.0)
		sb.border_color = Color(0.1843, 0.4902, 0.8824, 1.0)
	else:
		sb.bg_color = Color(0.051, 0.0824, 0.149, 1.0)
		sb.border_color = Color(0.1373, 0.2, 0.3294, 1.0)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	add_theme_stylebox_override("panel", sb)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			selected.emit(flight_id)
			accept_event()
	elif event.is_action_pressed("ui_accept"):
		selected.emit(flight_id)
		accept_event()
