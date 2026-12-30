extends Control
## Demo scene: HUD + sample land data over a mid-grey backdrop, with a
## DEMO bar that switches the land panel between its states. The mock
## purchase flow (balance -= price, panel -> Owned) is demo glue showing
## the intended integrator wiring — it is NOT game/economy logic and must
## not ship. Real wiring: registry.request_purchase(id) on
## purchase_requested, then refresh from AirportState.
##
## Side panels start closed. Open them with the HUD bottom bar
## (Flights / Gates / Land). Only one panel is open at a time.

var _balance: int = 24500

## Sample data: two working gates (1 and 2). Gates 3 and 4 are locked.
var _gates: Array = [
	{"gate_index": 0, "status": "Occupied", "flight_id": "FL001", "aircraft_type": "Medium"},
	{"gate_index": 1, "status": "Free", "flight_id": "", "aircraft_type": ""},
	{"gate_index": 2, "status": "Locked", "flight_id": "", "aircraft_type": ""},
	{"gate_index": 3, "status": "Locked", "flight_id": "", "aircraft_type": ""},
]

var _flights: Array = [
	{"flight_id": "FL001", "aircraft_type": "Medium", "route": "NOR - SKP", "status_label": "At gate", "status_kind": "ok", "gate_label": "Gate 1"},
	{"flight_id": "FL002", "aircraft_type": "Small", "route": "SKP - NOR", "status_label": "Taxiing in", "status_kind": "info", "gate_label": "Gate 2"},
]

var _views: Dictionary = {
	"affordable": {"id": "ne_cargo", "display_name": "Northeast Cargo Yard", "description": "Freight apron and warehousing close to the taxiway.", "purchase_price": 7500, "ownership_label": "Available", "is_owned": false, "is_locked": false, "development_label": "Cargo", "requirements_met": true, "requirements_summary": "", "blocked_label": "", "can_request_purchase": true},
	"lowfunds": {"id": "ne_cargo", "display_name": "Northeast Cargo Yard", "description": "Freight apron and warehousing close to the taxiway.", "purchase_price": 7500, "ownership_label": "Available", "is_owned": false, "is_locked": false, "development_label": "Cargo", "requirements_met": true, "requirements_summary": "", "blocked_label": "Not enough credits.", "can_request_purchase": true, "funds_override": 5000},
	"locked": {"id": "se_parking", "display_name": "Southeast Parking Fields", "description": "Long-stay parking on the south-east fields.", "purchase_price": 10000, "ownership_label": "Locked", "is_owned": false, "is_locked": true, "development_label": "Parking", "requirements_met": false, "requirements_summary": "Requires expansion level 3", "blocked_label": "Locked", "can_request_purchase": false},
	"owned": {"id": "nw_apron", "display_name": "Northwest Apron", "description": "Aircraft parking apron.", "purchase_price": 5000, "ownership_label": "Owned", "is_owned": true, "is_locked": false, "development_label": "Apron", "requirements_met": true, "requirements_summary": "", "blocked_label": "", "can_request_purchase": false},
}

@onready var _hud: Control = %HUD
@onready var _land: PanelContainer = _hud.get_land_panel()

func _ready() -> void:
	_refresh_hud()
	_hud.call("set_flights", _flights)
	_hud.call("set_selected_flight", _flights[0])
	_hud.connect("flight_selected", _on_flight_selected)
	_hud.connect("land_requested", func() -> void: _apply_land_state("affordable"))
	_hud.connect("pause_requested", func() -> void: print("DEMO: pause requested (integrator would open the pause menu)"))
	_land.connect("purchase_requested", _on_purchase_requested)
	(%BtnAffordable as Button).pressed.connect(func() -> void: show_land_state("affordable"))
	(%BtnLowFunds as Button).pressed.connect(func() -> void: show_land_state("lowfunds"))
	(%BtnLocked as Button).pressed.connect(func() -> void: show_land_state("locked"))
	(%BtnOwned as Button).pressed.connect(func() -> void: show_land_state("owned"))
	(%BtnHideLand as Button).pressed.connect(hide_land_panel)

func _refresh_hud() -> void:
	_hud.call("set_state_dict", {
		"airport_name": "International Airport", "balance": _balance,
		"passenger_count": 1480, "active_flights": 2, "expansion_level": 2,
		"gates": _gates.duplicate(true),
	})

## state_key: affordable | lowfunds | locked | owned
## Opens the land panel (HUD closes the other side panels) and fills it.
func show_land_state(state_key: String) -> void:
	if _apply_land_state(state_key):
		_hud.call("open_panel", &"land")

func _apply_land_state(state_key: String) -> bool:
	var view: Dictionary = (_views.get(state_key, {}) as Dictionary).duplicate()
	if view.is_empty():
		return false
	view["balance_known"] = true
	# "lowfunds" simulates a 5,000-credit wallet so the insufficient state
	# can be shown without draining the HUD mock balance.
	view["available_funds"] = int(view.get("funds_override", _balance))
	view["can_afford"] = int(view["available_funds"]) >= int(view["purchase_price"])
	view["expansion_level"] = 2
	_land.call("set_parcel_view", view)
	return true

func hide_land_panel() -> void:
	if StringName(_hud.call("get_open_panel")) == &"land":
		_hud.call("close_panels")

func get_land_panel() -> Control:
	return _land

func _on_flight_selected(flight_id: StringName) -> void:
	for f_v in _flights:
		var f: Dictionary = f_v
		if StringName(String(f["flight_id"])) == flight_id:
			var data: Dictionary = f.duplicate()
			data["turnaround_pct"] = 62.0
			_hud.call("set_selected_flight", data)
			break

func _on_purchase_requested(parcel_id: StringName) -> void:
	# DEMO GLUE ONLY: a real integrator calls registry.request_purchase()
	# and refreshes from AirportState signals instead of editing a balance.
	for key in _views.keys():
		var v: Dictionary = _views[key]
		if StringName(String(v["id"])) == parcel_id and not bool(v["is_owned"]):
			_balance -= int(v["purchase_price"])
			break
	_refresh_hud()
	show_land_state("owned")
	print("DEMO: purchase_requested(", parcel_id, ") -> mock balance ", _balance)
