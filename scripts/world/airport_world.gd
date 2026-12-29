extends RefCounted
class_name AirportWorld

## Ties the [AirportState] mirror and the [LandRegistry] data together.
##
## The world keeps the state's land summary and expansion level in step with the
## registry, so the interface layer only ever reads one consistent object. It is
## also the object to hold one reference to: `world.state`, `world.registry`.
##
## Ownership of each field stays where it was:
## - land is decided by the registry;
## - money arrives from the economy service via [method AirportState.set_financials];
## - flights, gates and runways arrive from the flight simulation.
##
## Nothing here computes money or simulates a flight.

const AirportStateScript = preload("res://scripts/world/airport_state.gd")
const LandRegistryScript = preload("res://scripts/world/land_registry.gd")
const PlaceholderEconomyScript = preload("res://scripts/world/placeholder_economy.gd")

## The airport mirror the HUD reads.
var state: Variant
## The land data contract.
var registry: Variant
## Keeps the attached placeholder economy alive. `null` in production.
var economy: Variant = null


func _init(p_state: Variant = null, p_registry: Variant = null) -> void:
	state = p_state if p_state != null else AirportStateScript.new()
	registry = p_registry if p_registry != null else LandRegistryScript.new()
	registry.ownership_changed.connect(_on_ownership_changed)
	registry.parcel_added.connect(_on_parcel_added)
	registry.expansion_level_changed.connect(_on_expansion_level_changed)
	sync_land()


## Copies the registry's land data into the airport state.
func sync_land() -> void:
	state.set_land(
		registry.owned_ids(), registry.locked_ids(), registry.expansion_level()
	)


## Connects a stand-in economy so purchases can be tried without a backend.
## Only for the demo and for tests; production injects the real service.
func attach_placeholder_economy() -> Variant:
	economy = PlaceholderEconomyScript.new(state)
	registry.set_economy_validator(economy.validator())
	return economy


## Selection data for one parcel, straight from the registry.
func parcel_view(parcel_id: Variant, available_funds: int = -1) -> Dictionary:
	return registry.parcel_view(parcel_id, available_funds)


## Sends a purchase request through the registry to the economy service.
func request_purchase(parcel_id: Variant) -> int:
	return registry.request_purchase(parcel_id)


## Everything the world knows, as plain data.
func summary() -> Dictionary:
	return {
		"airport": state.to_dictionary(),
		"land": registry.summary(),
		"data_problems": registry.validate_data(),
	}


func _on_ownership_changed(_parcel_id: StringName, _ownership: int) -> void:
	sync_land()


func _on_parcel_added(_parcel_id: StringName) -> void:
	sync_land()


func _on_expansion_level_changed(level: int) -> void:
	state.set_expansion_level(level)
