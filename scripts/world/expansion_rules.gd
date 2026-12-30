extends RefCounted
class_name ExpansionRules

## What owning a parcel unlocks: building areas and gate slots.
##
## The rules are plain data in `data/world/airport_layout.gd` (`expansion()`);
## this class parses them, answers "what does this set of owned parcels open
## up" and validates the data. It reads ownership only - it never buys, prices
## or builds anything.
##
## [b]Ownership is the unlock.[/b] A parcel that is not owned contributes no
## gates and no areas, so the HUD can derive the whole "what can I do here" set
## from `registry.owned_ids()` and stays in step with the land registry instead
## of keeping a second unlock table.
##
## The sample airport owns the core terminal and the northwest apron at the
## start, which unlocks gates 0 and 1 only - exactly the two working gates of
## the hero slice. Buying the cargo yard adds gates 2 and 3, the northern strip
## adds 4 and 5.

## Area kinds a rule may declare. `support` is an area with no catalogue items
## (hardstanding, service land); the rest match the build catalogue's
## `area_kind` requirement.
const AREA_KINDS: Array[String] = [
	"gate", "taxiway", "terminal", "runway", "parking", "commercial", "support"
]

const LayoutScript = preload("res://data/world/airport_layout.gd")

var _rules: Array = []
var _by_parcel: Dictionary = {}
var _gate_owner: Dictionary = {}


## The rules shipped with the sample airport.
static func build_sample() -> Variant:
	var rules: Variant = ExpansionRules.new()
	var problems: Array = []
	rules.parse(LayoutScript.expansion(), problems)
	return rules


## Parses expansion rules. Anything unusable is appended to [param problems] and
## skipped; the object keeps whatever did parse. Returns `true` when nothing was
## reported.
func parse(specs: Array, problems: Array) -> bool:
	_rules.clear()
	_by_parcel.clear()
	_gate_owner.clear()
	for index in specs.size():
		var spec: Variant = specs[index]
		if not (spec is Dictionary):
			problems.append("expansion %d: not a dictionary" % index)
			continue
		var rule_id: String = String(spec.get("id", "")).strip_edges()
		var parcel_id: String = String(spec.get("parcel", "")).strip_edges()
		if rule_id.is_empty():
			problems.append("expansion %d: missing id" % index)
			continue
		if parcel_id.is_empty():
			problems.append("expansion %s: missing parcel" % rule_id)
			continue
		if _by_parcel.has(parcel_id):
			problems.append("expansion %s: parcel %s already has a rule" % [rule_id, parcel_id])
			continue
		var gates: Array[int] = _parse_gates(rule_id, spec.get("gates", []), problems)
		var areas: Array = _parse_areas(rule_id, spec.get("areas", []), problems)
		for gate in gates:
			if _gate_owner.has(gate):
				problems.append(
					"gate %d is unlocked by both %s and %s"
					% [gate, String(_gate_owner[gate]), parcel_id]
				)
				continue
			_gate_owner[gate] = parcel_id
		var rule: Dictionary = {
			"id": rule_id,
			"parcel": parcel_id,
			"gates": gates,
			"areas": areas,
		}
		_rules.append(rule)
		_by_parcel[parcel_id] = rule
	return problems.is_empty()


## Number of parsed rules (one per parcel in the sample).
func rule_count() -> int:
	return _rules.size()


## Parcel ids that have a rule, in data order.
func parcel_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for rule in _rules:
		ids.append(StringName(rule["parcel"]))
	return ids


## Gate indices the parcel unlocks, empty for an unknown parcel.
func gates_for(parcel_id: Variant) -> Array[int]:
	var gates: Array[int] = []
	var rule: Variant = _by_parcel.get(String(parcel_id))
	if rule == null:
		return gates
	for gate in rule["gates"]:
		gates.append(gate)
	return gates


## Building areas the parcel unlocks, empty for an unknown parcel.
func areas_for(parcel_id: Variant) -> Array[Dictionary]:
	var areas: Array[Dictionary] = []
	var rule: Variant = _by_parcel.get(String(parcel_id))
	if rule == null:
		return areas
	for area in rule["areas"]:
		areas.append(area)
	return areas


## Every gate index unlocked by [param owned] (parcel ids), ascending.
func unlocked_gates(owned: Array) -> Array[int]:
	var unlocked: Array[int] = []
	var owned_set: Dictionary = _owned_set(owned)
	for rule in _rules:
		if not owned_set.has(rule["parcel"]):
			continue
		for gate in rule["gates"]:
			if not unlocked.has(gate):
				unlocked.append(gate)
	unlocked.sort()
	return unlocked


## Every gate index **not** unlocked by [param owned] and below [param gate_count],
## ascending. This is the set that stays `GateState.Status.LOCKED`.
func locked_gates(owned: Array, gate_count: int) -> Array[int]:
	var unlocked: Array[int] = unlocked_gates(owned)
	var locked: Array[int] = []
	for gate in maxi(gate_count, 0):
		if not unlocked.has(gate):
			locked.append(gate)
	return locked


## True when [param owned] includes the parcel that unlocks [param gate_index].
func is_gate_unlocked(gate_index: int, owned: Array) -> bool:
	return unlocked_gates(owned).has(gate_index)


## Every building area unlocked by [param owned], in parcel data order.
func unlocked_areas(owned: Array) -> Array[Dictionary]:
	var areas: Array[Dictionary] = []
	var owned_set: Dictionary = _owned_set(owned)
	for rule in _rules:
		if not owned_set.has(rule["parcel"]):
			continue
		for area in rule["areas"]:
			areas.append(area)
	return areas


## Unlocked areas of one [param kind] (see [constant AREA_KINDS]).
func areas_of_kind(owned: Array, kind: String) -> Array[Dictionary]:
	var matching: Array[Dictionary] = []
	for area in unlocked_areas(owned):
		if String(area["kind"]) == kind:
			matching.append(area)
	return matching


## True when some rule claims [param gate_index].
func has_gate_rule(gate_index: int) -> bool:
	return _gate_owner.has(gate_index)


## Parcel that unlocks [param gate_index], or an empty [StringName].
func gate_parcel(gate_index: int) -> StringName:
	if not _gate_owner.has(gate_index):
		return &""
	return StringName(_gate_owner[gate_index])


## Checks the parsed rules. With [param parcels] (a [LandRegistry]) every area
## must sit inside its own parcel; with [param gate_count] >= 0 every gate index
## must exist. Returns an empty list when the data is coherent.
func validate(parcels: Variant = null, gate_count: int = -1) -> Array[String]:
	var problems: Array[String] = []
	for rule in _rules:
		var parcel_id: String = String(rule["parcel"])
		if gate_count >= 0:
			for gate in rule["gates"]:
				if gate >= gate_count:
					problems.append(
						"gate %d unlocked by %s does not exist (gate count %d)"
						% [gate, parcel_id, gate_count]
					)
		if parcels == null:
			continue
		var parcel: Variant = null
		if parcels is Object and parcels.has_method("get_parcel"):
			parcel = parcels.get_parcel(StringName(parcel_id))
		if parcel == null:
			problems.append("expansion %s names unknown parcel %s" % [rule["id"], parcel_id])
			continue
		for area in rule["areas"]:
			var outside: bool = false
			for corner in area_corners(area):
				if not parcel.contains_point(corner.x, corner.z):
					outside = true
					break
			if outside:
				problems.append("area %s is outside parcel %s" % [area["id"], parcel_id])
	return problems


## The four ground corners of an area, in the same order as
## [method LandParcel.outline_corners].
static func area_corners(area: Dictionary) -> Array[Vector3]:
	var centre: Vector3 = area["position"]
	var size: Vector2 = area["size"]
	var half: Vector2 = size * 0.5
	var corners: Array[Vector3] = []
	corners.append(Vector3(centre.x - half.x, centre.y, centre.z - half.y))
	corners.append(Vector3(centre.x + half.x, centre.y, centre.z - half.y))
	corners.append(Vector3(centre.x + half.x, centre.y, centre.z + half.y))
	corners.append(Vector3(centre.x - half.x, centre.y, centre.z + half.y))
	return corners


func _owned_set(owned: Array) -> Dictionary:
	var owned_set: Dictionary = {}
	for parcel_id in owned:
		owned_set[String(parcel_id)] = true
	return owned_set


func _parse_gates(rule_id: String, raw: Variant, problems: Array) -> Array[int]:
	var gates: Array[int] = []
	if not (raw is Array):
		problems.append("expansion %s: gates must be an array" % rule_id)
		return gates
	for gate in raw:
		if not (gate is int) or int(gate) < 0:
			problems.append("expansion %s: bad gate index %s" % [rule_id, str(gate)])
			continue
		gates.append(int(gate))
	return gates


func _parse_areas(rule_id: String, raw: Variant, problems: Array) -> Array:
	var areas: Array = []
	if not (raw is Array):
		problems.append("expansion %s: areas must be an array" % rule_id)
		return areas
	for area_spec in raw:
		if not (area_spec is Dictionary):
			problems.append("expansion %s: area is not a dictionary" % rule_id)
			continue
		var area_id: String = String(area_spec.get("id", "")).strip_edges()
		var kind: String = String(area_spec.get("kind", ""))
		if area_id.is_empty():
			problems.append("expansion %s: area without id" % rule_id)
			continue
		if not AREA_KINDS.has(kind):
			problems.append("area %s: unknown kind '%s'" % [area_id, kind])
			continue
		if not (area_spec.get("position") is Vector3):
			problems.append("area %s: position must be a Vector3" % area_id)
			continue
		if not (area_spec.get("size") is Vector2):
			problems.append("area %s: size must be a Vector2" % area_id)
			continue
		var size: Vector2 = area_spec["size"]
		if size.x <= 0.0 or size.y <= 0.0:
			problems.append("area %s: size must be positive" % area_id)
			continue
		areas.append(
			{
				"id": area_id,
				"kind": kind,
				"label": String(area_spec.get("label", area_id)),
				"position": area_spec["position"],
				"size": size,
			}
		)
	return areas
