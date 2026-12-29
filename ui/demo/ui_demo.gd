extends Control
## Demo scene: HUD + land purchase panel with sample data only.
## The DEMO bar switches the land panel between its states. The mock
## purchase flow (balance -= price, panel -> Owned) is demo glue showing
## the intended integrator wiring — it is NOT game/economy logic and must
## not ship. Real wiring: registry.request_purchase(id) on
## purchase_requested, then refresh from AirportState.

var _balance: int = 24500

var _flights: Array = [
	{"flight_id": "FL001", "aircraft_type": "Medium", "route": "NOR - SKP", "status_label": "At gate", "status_kind": "ok", "gate_label": "Gate 1"},
	{"flight_id": "FL002", "aircraft_type": "Small", "route": "SKP - NOR", "status_label": "Ready for departure", "status_kind": "warn", "gate_label": "Gate 2"},
	{"flight_id": "FL003", "aircraft_type": "Small", "route": "NOR - SKP", "status_label": "Waiting for runway", "status_kind": "warn", "gate_label": "Gate 3"},
	{"flight_id": "FL004", "aircraft_type": "Large", "route": "SKP - NOR", "status_label": "Taxiing in", "status_kind": "info", "gate_label": "Gate 4"},
]

var _views: Dictionary = {
	"affordable": {"id": "ne_cargo", "display_name": "Northeast Cargo Yard", "description": "Freight apron and warehousing close to the taxiway.", "purchase_price": 7500, "ownership_label": "Available", "is_owned": false, "is_locked": false, "development_label": "Cargo", "requirements_met": true, "requirements_summary": "", "blocked_label": "", "can_request_purchase": true},
	"lowfunds": {"id": "ne_cargo", "display_name": "Northeast Cargo Yard", "description": "Freight apron and warehousing close to the taxiway.", "purchase_price": 7500, "ownership_label": "Available", "is_owned": false, "is_locked": false, "development_label": "Cargo", "requirements_met": true, "requirements_summary": "", "blocked_label": "Not enough credits.", "can_request_purchase": true, "funds_override": 5000},
	"locked": {"id": "se_parking", "display_name": "Southeast Parking Fields", "description": "Long-stay parking on the south-east fields.", "purchase_price": 10000, "ownership_label": "Locked", "is_owned": false, "is_locked": true, "development_label": "Parking", "requirements_met": false, "requirements_summary": "Requires expansion level 3", "blocked_label": "Locked", "can_request_purchase": false},
	"owned": {"id": "nw_apron", "display_name": "Northwest Apron", "description": "Aircraft parking apron.", "purchase_price": 5000, "ownership_label": "Owned", "is_owned": true, "is_locked": false, "development_label": "Apron", "requirements_met": true, "requirements_summary": "", "blocked_label": "", "can_request_purchase": false},
}

@onready var _hud: Control = %HUD
@onready var _land: PanelContainer = %LandPanel

func _ready() -> void:
	_refresh_hud()
	_hud.call("set_flights", _flights)
	_hud.call("set_selected_flight", _flights[0])
	_hud.connect("flight_selected", _on_flight_selected)
	_hud.connect("land_requested", func() -> void: show_land_state("affordable"))
	_hud.connect("pause_requested", func() -> void: print("DEMO: pause requested (integrator would open the pause menu)"))
	_land.connect("purchase_requested", _on_purchase_requested)
	(%BtnAffordable as Button).pressed.connect(func() -> void: show_land_state("affordable"))
	(%BtnLowFunds as Button).pressed.connect(func() -> void: show_land_state("lowfunds"))
	(%BtnLocked as Button).pressed.connect(func() -> void: show_land_state("locked"))
	(%BtnOwned as Button).pressed.connect(func() -> void: show_land_state("owned"))
	(%BtnHideLand as Button).pressed.connect(hide_land_panel)
	show_land_state("affordable")

func _refresh_hud() -> void:
	_hud.call("set_state_dict", {
		"airport_name": "International Airport", "balance": _balance,
		"passenger_count": 1480, "active_flights": 3, "expansion_level": 2,
		"gates": [
			{"gate_index": 0, "status": "Occupied", "flight_id": "FL001", "aircraft_type": "Medium"},
			{"gate_index": 1, "status": "Occupied", "flight_id": "FL002", "aircraft_type": "Small"},
			{"gate_index": 2, "status": "Reserved", "flight_id": "FL003", "aircraft_type": "Small"},
			{"gate_index": 3, "status": "Free", "flight_id": "", "aircraft_type": ""},
			{"gate_index": 4, "status": "Locked", "flight_id": "", "aircraft_type": ""},
			{"gate_index": 5, "status": "Free", "flight_id": "", "aircraft_type": ""},
		],
	})

## state_key: affordable | lowfunds | locked | owned
func show_land_state(state_key: String) -> void:
	var view: Dictionary = (_views.get(state_key, {}) as Dictionary).duplicate()
	if view.is_empty():
		return
	view["balance_known"] = true
	# "lowfunds" simulates a 5,000-credit wallet so the insufficient state
	# can be shown without draining the HUD mock balance.
	view["available_funds"] = int(view.get("funds_override", _balance))
	view["can_afford"] = int(view["available_funds"]) >= int(view["purchase_price"])
	view["expansion_level"] = 2
	_land.visible = true
	_land.call("set_parcel_view", view)
	_hud.call("set_gate_panel_collapsed", true)

func hide_land_panel() -> void:
	_land.visible = false
	_hud.call("set_gate_panel_collapsed", false)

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
