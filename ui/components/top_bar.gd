extends PanelContainer
## Slim top information bar. Field names mirror AirportState in
## docs/WORLD_DATA_API.md: balance, passenger_count, active_flights.
## Display only — writes nothing, reads Dictionaries or int setters.

const MONEY_COLOR: Color = Color(0.949, 0.7569, 0.3059)

@onready var _airport_name: Label = $HBox/AirportName
@onready var _money_chip: PanelContainer = $HBox/MoneyChip
@onready var _passengers_chip: PanelContainer = $HBox/PassengersChip
@onready var _flights_chip: PanelContainer = $HBox/FlightsChip

func _ready() -> void:
	set_balance(0)
	set_passenger_count(0)
	set_active_flights(0)

func set_airport_name(n: String) -> void:
	_airport_name.text = n

func set_balance(amount: int) -> void:
	_money_chip.call("set_data", "Money", _fmt(amount), "$", MONEY_COLOR)

func set_passenger_count(n: int) -> void:
	_passengers_chip.call("set_data", "Passengers", _fmt(n), "", Color.WHITE)

func set_active_flights(n: int) -> void:
	_flights_chip.call("set_data", "Flights", _fmt(n), "", Color.WHITE)

## Convenience: read the top-bar fields out of AirportState.to_dictionary().
func set_from_state_dict(state: Dictionary) -> void:
	if state.has("airport_name"):
		set_airport_name(String(state["airport_name"]))
	if state.has("balance"):
		set_balance(int(state["balance"]))
	if state.has("passenger_count"):
		set_passenger_count(int(state["passenger_count"]))
	if state.has("active_flights"):
		set_active_flights(int(state["active_flights"]))

static func _fmt(n: int) -> String:
	var neg := n < 0
	var s := str(absi(n))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if neg else "") + out
