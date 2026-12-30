extends Resource
class_name LandParcel

## One piece of land around the airport.
##
## Pure data plus small read-only helpers: ownership is changed by
## [LandRegistry] only, never by the UI or by the 3D presentation layer.
## The class is a [Resource] so a parcel can also be saved as a `.tres` and
## tuned in the inspector; [SampleAirport] builds the same objects from the
## plain data in `data/world/airport_layout.gd`.
##
## [b]Coordinates[/b] are placeholders for the visual world, not final art
## placement: [member position] is the centre of the parcel on the ground plane
## (`y = 0`) and [member size] is the `x` (width) by `z` (depth) footprint in
## metres. Arena 2's presentation reads both and owns the actual meshes.

## Where the parcel is in the purchase flow.
enum Ownership {
	## Not offered yet. Visible as a locked region, cannot be bought.
	LOCKED = 0,
	## On offer. A purchase still has to pass requirements and funds checks.
	AVAILABLE = 1,
	OWNED = 2,
}

## What the land is meant to become once it is owned.
enum DevelopmentType {
	TERMINAL = 0,
	APRON = 1,
	PARKING = 2,
	CARGO = 3,
	FUEL_DEPOT = 4,
	COMMERCIAL = 5,
	HOTEL = 6,
	RUNWAY_EXTENSION = 7,
}

## Stable identifier used by the registry, the UI and saved games.
@export var id: StringName = &""
## Player-facing name.
@export var display_name: String = ""
## One-line description for the purchase panel.
@export var description: String = ""
## Centre of the parcel on the ground plane.
@export var position: Vector3 = Vector3.ZERO
## Footprint in metres: `x` is width, `y` is depth along the world `z` axis.
@export var size: Vector2 = Vector2.ONE
## Price in whole credits. `0` for land that is owned from the start.
@export var purchase_price: int = 0
## Current ownership state.
@export var ownership: Ownership = Ownership.LOCKED
## What the parcel is intended to hold.
@export var development_type: DevelopmentType = DevelopmentType.APRON
## True for the original airport land; expansion parcels are everything else.
@export var is_core: bool = false
## Directly adjacent parcels, used for the neighbourhood graph and the UI.
@export var neighbours: Array[StringName] = []
## Expansion level the airport needs before this parcel can be bought.
@export var min_expansion_level: int = 1
## Other parcels that must already be owned before this one can be bought.
@export var requires_parcels: Array[StringName] = []


## True when the airport owns this parcel.
func is_owned() -> bool:
	return ownership == Ownership.OWNED


## True when the parcel is not offered yet.
func is_locked() -> bool:
	return ownership == Ownership.LOCKED


## True when the parcel is on offer (a purchase may still be blocked).
func is_available() -> bool:
	return ownership == Ownership.AVAILABLE


## True when this parcel counts towards the airport expansion level.
func is_expansion_parcel() -> bool:
	return not is_core


## Footprint area in square metres, never negative.
func footprint_area() -> float:
	return maxf(size.x, 0.0) * maxf(size.y, 0.0)


## The four outline corners on the ground plane, in order:
## minimum-x/minimum-z, maximum-x/minimum-z, maximum-x/maximum-z,
## minimum-x/maximum-z. Every corner shares the parcel's `y`.
##
## The presentation layer draws the selection outline and the locked-land
## border from this; nothing here modifies the parcel.
func outline_corners() -> Array[Vector3]:
	var half: Vector2 = size * 0.5
	var min_x: float = position.x - half.x
	var max_x: float = position.x + half.x
	var min_z: float = position.z - half.y
	var max_z: float = position.z + half.y
	var corners: Array[Vector3] = []
	corners.append(Vector3(min_x, position.y, min_z))
	corners.append(Vector3(max_x, position.y, min_z))
	corners.append(Vector3(max_x, position.y, max_z))
	corners.append(Vector3(min_x, position.y, max_z))
	return corners


## True when the ground point ([param x], [param z]) lies inside this footprint,
## borders included.
func contains_point(x: float, z: float) -> bool:
	var half: Vector2 = size * 0.5
	return (
		x >= position.x - half.x
		and x <= position.x + half.x
		and z >= position.z - half.y
		and z <= position.z + half.y
	)


## Unlock requirements as plain data, for the UI and for validation.
func requirements() -> Dictionary:
	return {
		"min_expansion_level": min_expansion_level,
		"requires_parcels": requires_parcels.duplicate(),
		"outline": outline_corners(),
	}


## Human-readable ownership state, for labels.
func ownership_label() -> String:
	return ownership_to_string(ownership)


## Human-readable development type, for labels.
func development_label() -> String:
	return development_to_string(development_type)


## Plain-data copy. Vectors and arrays are copied so callers cannot mutate the
## parcel through the dictionary.
func to_dictionary() -> Dictionary:
	return {
		"id": String(id),
		"display_name": display_name,
		"description": description,
		"position": position,
		"size": size,
		"purchase_price": purchase_price,
		"ownership": ownership,
		"ownership_label": ownership_label(),
		"development_type": development_type,
		"development_label": development_label(),
		"is_core": is_core,
		"neighbours": neighbours.duplicate(),
		"min_expansion_level": min_expansion_level,
		"requires_parcels": requires_parcels.duplicate(),
	}


static func ownership_to_string(value: int) -> String:
	match value:
		Ownership.LOCKED:
			return "Locked"
		Ownership.AVAILABLE:
			return "Available"
		Ownership.OWNED:
			return "Owned"
		_:
			return "Unknown"


static func development_to_string(value: int) -> String:
	match value:
		DevelopmentType.TERMINAL:
			return "Terminal"
		DevelopmentType.APRON:
			return "Apron"
		DevelopmentType.PARKING:
			return "Parking"
		DevelopmentType.CARGO:
			return "Cargo"
		DevelopmentType.FUEL_DEPOT:
			return "Fuel depot"
		DevelopmentType.COMMERCIAL:
			return "Commercial"
		DevelopmentType.HOTEL:
			return "Hotel"
		DevelopmentType.RUNWAY_EXTENSION:
			return "Runway extension"
		_:
			return "Unknown"


## Parses a data-file ownership name. Returns `-1` for anything unknown so the
## caller can report a data error instead of silently defaulting.
static func ownership_from_string(value: String) -> int:
	match value.strip_edges().to_lower():
		"locked":
			return Ownership.LOCKED
		"available":
			return Ownership.AVAILABLE
		"owned":
			return Ownership.OWNED
		_:
			return -1


## Parses a data-file development name. Returns `-1` when unknown.
static func development_from_string(value: String) -> int:
	match value.strip_edges().to_lower():
		"terminal":
			return DevelopmentType.TERMINAL
		"apron":
			return DevelopmentType.APRON
		"parking":
			return DevelopmentType.PARKING
		"cargo":
			return DevelopmentType.CARGO
		"fuel_depot":
			return DevelopmentType.FUEL_DEPOT
		"commercial":
			return DevelopmentType.COMMERCIAL
		"hotel":
			return DevelopmentType.HOTEL
		"runway_extension":
			return DevelopmentType.RUNWAY_EXTENSION
		_:
			return -1
