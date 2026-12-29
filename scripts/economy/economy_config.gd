extends Resource
class_name EconomyConfig

## Every tunable economy value in one place.
##
## No other file in the economy module contains a financial constant: the
## manager reads every amount from an [EconomyConfig] instance, so rebalancing is
## a data change rather than a code change. The numbers below are placeholders
## for the first balancing pass, not final values.
##
## The type is a plain [Resource] so that a later milestone can save it as a
## `.tres` file and tune it from the editor without touching GDScript.

## Balance the airport starts with.
@export var starting_balance: int = 600

## Income for a flight whose aircraft type is not listed in
## [member flight_income_by_type].
@export var default_flight_income: int = 120

## Income per aircraft type. Keys are plain [String] aircraft type names,
## values are whole credits.
@export var flight_income_by_type: Dictionary = {
	"small": 120,
	"medium": 220,
}

## Per-flight operating expense: servicing the aircraft.
@export var servicing_cost: int = 10
## Per-flight operating expense: staff.
@export var staff_cost: int = 15
## Per-flight operating expense: general airport operation.
@export var operating_cost: int = 20
## Per-flight operating expense: infrastructure maintenance.
@export var maintenance_cost: int = 5

## Gates the airport owns before the player buys anything.
@export var initial_gate_count: int = 1

## Total gates the economy knows about.
@export var gate_count: int = 3

## Cost to unlock each gate, indexed by gate index. Entries for gates the
## airport already owns (`index < initial_gate_count`) are ignored.
@export var gate_unlock_costs: Array[int] = [0, 800, 1400]

## Upgrade definitions installed by [method EconomyManager.install_default_upgrades].
## Each entry needs: `name`, `base_cost`, `max_level`, `effect_per_level`,
## `cost_growth`.
@export var default_upgrades: Dictionary = {
	"crew_training": {
		"name": "Crew Training",
		"base_cost": 300,
		"max_level": 3,
		"effect_per_level": 5.0,
		"cost_growth": 1.5,
	},
	"shop_lease": {
		"name": "Shop Lease",
		"base_cost": 450,
		"max_level": 2,
		"effect_per_level": 25.0,
		"cost_growth": 1.8,
	},
}

## Maximum number of history entries kept; 0 keeps every entry.
@export var max_history_entries: int = 0


## Income for [param aircraft_type], falling back to
## [member default_flight_income] for an unknown or empty type.
func flight_income_for(aircraft_type: StringName) -> int:
	var key: String = String(aircraft_type)
	if key != "" and flight_income_by_type.has(key):
		return int(flight_income_by_type[key])
	return default_flight_income


## Cost to unlock [param gate_index], or `-1` when that gate is not priced.
func gate_unlock_cost(gate_index: int) -> int:
	if gate_index < 0 or gate_index >= gate_unlock_costs.size():
		return -1
	return gate_unlock_costs[gate_index]


## Sum of the four per-flight expense categories, never negative.
func total_flight_expenses() -> int:
	return (
		maxi(servicing_cost, 0)
		+ maxi(staff_cost, 0)
		+ maxi(operating_cost, 0)
		+ maxi(maintenance_cost, 0)
	)
