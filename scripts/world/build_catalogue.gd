extends RefCounted
class_name BuildCatalogue

## The build price list and its requirements, parsed from
## `data/world/build_items.gd`.
##
## Read-only and money-free: it answers "what is this, what does it cost, what
## does it need" and "could this be built with the land the player owns". It does
## not spend anything, does not place anything and does not touch the scene. A
## future build mode asks [method can_build] and then talks to the economy
## service itself.
##
## Requirements come from three places: the expansion level, the parcels that
## must already be owned, and - when [method can_build] is given the
## [ExpansionRules] - an unlocked area of the item's `area_kind`. That last check
## is what stops a stand being built on land the player does not own yet.

## The buildable kinds. Terminal sections are the only items that carry seats.
const KINDS: Array[String] = ["gate", "taxiway", "terminal_section"]

## Area kinds an item may need (a subset of [constant ExpansionRules.AREA_KINDS]).
const AREA_KINDS: Array[String] = ["gate", "taxiway", "terminal"]

const DataScript = preload("res://data/world/build_items.gd")

var _items: Array = []
var _by_id: Dictionary = {}


## The catalogue shipped with the sample airport.
static func build_sample() -> Variant:
	var catalogue: Variant = BuildCatalogue.new()
	var problems: Array = []
	catalogue.parse(DataScript.items(), problems)
	return catalogue


## Parses catalogue entries. Unusable entries are appended to [param problems]
## and skipped. Returns `true` when nothing was reported.
func parse(specs: Array, problems: Array) -> bool:
	_items.clear()
	_by_id.clear()
	for index in specs.size():
		var spec: Variant = specs[index]
		if not (spec is Dictionary):
			problems.append("catalogue %d: not a dictionary" % index)
			continue
		var item_id: String = String(spec.get("id", "")).strip_edges()
		if item_id.is_empty():
			problems.append("catalogue %d: missing id" % index)
			continue
		if _by_id.has(item_id):
			problems.append("catalogue: duplicate id '%s'" % item_id)
			continue
		var kind: String = String(spec.get("kind", ""))
		if not KINDS.has(kind):
			problems.append("item %s: unknown kind '%s'" % [item_id, kind])
			continue
		var area_kind: String = String(spec.get("area_kind", ""))
		if not AREA_KINDS.has(area_kind):
			problems.append("item %s: unknown area kind '%s'" % [item_id, area_kind])
			continue
		var price: Variant = spec.get("price")
		if not (price is int) or int(price) < 0:
			problems.append("item %s: price must be zero or more" % item_id)
			continue
		var level: Variant = spec.get("min_expansion_level", 1)
		if not (level is int) or int(level) < 1:
			problems.append("item %s: min_expansion_level must be at least 1" % item_id)
			continue
		var requires: Array[StringName] = []
		var raw_requires: Variant = spec.get("requires", [])
		if not (raw_requires is Array):
			problems.append("item %s: requires must be an array" % item_id)
			continue
		for parcel_id in raw_requires:
			if not (parcel_id is String or parcel_id is StringName):
				problems.append("item %s: bad required parcel %s" % [item_id, str(parcel_id)])
				continue
			requires.append(StringName(parcel_id))
		var seats: Variant = spec.get("seats", 0)
		if not (seats is int) or int(seats) < 0:
			problems.append("item %s: seats must be zero or more" % item_id)
			continue
		if kind == "terminal_section" and int(seats) <= 0:
			problems.append("item %s: a terminal section needs seats" % item_id)
			continue
		if kind != "terminal_section" and int(seats) != 0:
			problems.append("item %s: only terminal sections have seats" % item_id)
			continue
		var item: Dictionary = {
			"id": item_id,
			"display_name": String(spec.get("display_name", item_id)),
			"description": String(spec.get("description", "")),
			"kind": kind,
			"price": int(price),
			"min_expansion_level": int(level),
			"requires": requires,
			"area_kind": area_kind,
			"seats": int(seats),
		}
		_items.append(item)
		_by_id[item_id] = item
	return problems.is_empty()


## Number of parsed entries.
func item_count() -> int:
	return _items.size()


## Every entry id, in data order.
func ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for item in _items:
		result.append(StringName(item["id"]))
	return result


## True when the catalogue knows [param item_id].
func has_item(item_id: Variant) -> bool:
	return _by_id.has(String(item_id))


## The entry for [param item_id], or an empty dictionary.
func entry(item_id: Variant) -> Dictionary:
	var item: Variant = _by_id.get(String(item_id))
	if item == null:
		return {}
	return item


## Entries of one [param kind] (see [constant KINDS]), in data order.
func items_of_kind(kind: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item in _items:
		if String(item["kind"]) == kind:
			result.append(item)
	return result


## Price of [param item_id], or `-1` for an unknown item. Placeholder money.
func price_of(item_id: Variant) -> int:
	var item: Variant = _by_id.get(String(item_id))
	if item == null:
		return -1
	return int(item["price"])


## Seats [param item_id] adds, `0` when it is not a terminal section.
func seats_of(item_id: Variant) -> int:
	var item: Variant = _by_id.get(String(item_id))
	if item == null:
		return 0
	return int(item["seats"])


## The requirement block for [param item_id], for a panel to render.
func requirements_of(item_id: Variant) -> Dictionary:
	var item: Variant = _by_id.get(String(item_id))
	if item == null:
		return {}
	return {
		"min_expansion_level": int(item["min_expansion_level"]),
		"requires_parcels": item["requires"].duplicate(),
		"area_kind": String(item["area_kind"]),
	}


## True when [param owned] parcels and [param expansion_level] meet the item's
## requirements. With [param rules] the item also needs an unlocked area of its
## `area_kind`, which is what ties the catalogue to [ExpansionRules].
##
## Money is deliberately not checked: affordability is the economy service's
## answer, not this catalogue's.
func can_build(
	item_id: Variant, owned: Array, expansion_level: int, rules: Variant = null
) -> bool:
	return missing_requirements(item_id, owned, expansion_level, rules).is_empty()


## Player-facing reasons the item cannot be built yet, empty when it can.
##
## Unknown ids produce a single "Unknown item" line, so a HUD never shows an
## empty requirement list for something that does not exist.
func missing_requirements(
	item_id: Variant, owned: Array, expansion_level: int, rules: Variant = null
) -> Array[String]:
	var missing: Array[String] = []
	var item: Variant = _by_id.get(String(item_id))
	if item == null:
		missing.append("Unknown item")
		return missing
	if expansion_level < int(item["min_expansion_level"]):
		missing.append("Requires expansion level %d" % int(item["min_expansion_level"]))
	var owned_set: Dictionary = {}
	for parcel_id in owned:
		owned_set[String(parcel_id)] = true
	for parcel_id in item["requires"]:
		if not owned_set.has(String(parcel_id)):
			missing.append("Requires parcel %s" % String(parcel_id))
	if rules != null and rules is Object and rules.has_method("areas_of_kind"):
		var areas: Array = rules.areas_of_kind(owned, String(item["area_kind"]))
		if areas.is_empty():
			missing.append("No unlocked %s area" % String(item["area_kind"]))
	return missing


## Checks the catalogue itself. With [param parcels] (a [LandRegistry]) every
## `requires` entry must name a real parcel. Returns an empty list when coherent.
func validate(parcels: Variant = null) -> Array[String]:
	var problems: Array[String] = []
	var seen: Dictionary = {}
	for item in _items:
		var item_id: String = String(item["id"])
		if seen.has(item_id):
			problems.append("catalogue: duplicate id '%s'" % item_id)
		seen[item_id] = true
		if not KINDS.has(String(item["kind"])):
			problems.append("item %s: unknown kind" % item_id)
		if not AREA_KINDS.has(String(item["area_kind"])):
			problems.append("item %s: unknown area kind" % item_id)
		if int(item["price"]) < 0:
			problems.append("item %s: negative price" % item_id)
		if int(item["min_expansion_level"]) < 1:
			problems.append("item %s: min_expansion_level below 1" % item_id)
		if String(item["kind"]) == "terminal_section" and int(item["seats"]) <= 0:
			problems.append("item %s: terminal section without seats" % item_id)
		if parcels == null:
			continue
		for parcel_id in item["requires"]:
			var parcel: Variant = null
			if parcels is Object and parcels.has_method("get_parcel"):
				parcel = parcels.get_parcel(StringName(parcel_id))
			if parcel == null:
				problems.append("item %s: requires unknown parcel %s" % [item_id, String(parcel_id)])
	return problems
