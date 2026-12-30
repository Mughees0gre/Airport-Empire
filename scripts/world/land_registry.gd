extends RefCounted
class_name LandRegistry

## The land data contract: every parcel around the airport, who owns it, and the
## single place a purchase request is answered.
##
## The registry owns [b]ownership data only[/b]. It never touches money: it asks
## an injected economy validator for a verdict and, when the verdict is yes,
## flips the parcel to owned. That keeps this milestone independent of the
## economy service, which is a later stage, and gives Arena 1 a stable interface
## to design against. See `docs/WORLD_DATA_API.md`.
##
## [b]Validator contract[/b] — anything callable the registry can call as
## `validator.call(parcel_id: StringName, price: int)` and that returns a
## [Dictionary]:
## [codeblock]
## {"approved": bool, "code": int, "message": String}
## [/codeblock]
## `code` is a [enum PurchaseResult] value; when the purchase is refused the
## registry returns it unchanged so the UI can explain why. Without a validator
## every purchase returns [constant PurchaseResult.NO_ECONOMY_SERVICE], which is
## the boundary being enforced rather than a bug.
##
## Parcel ids are [StringName]; the registry accepts plain [String] too and
## normalises internally, so UI code may keep ids as text.

const LandParcelScript = preload("res://scripts/world/land_parcel.gd")

## Outcome of a purchase request. Anything other than [constant OK] means
## ownership did not change.
enum PurchaseResult {
	OK = 0,
	## No parcel is registered under that id.
	UNKNOWN_PARCEL = 1,
	## The airport already owns the parcel.
	ALREADY_OWNED = 2,
	## The parcel is locked and not offered for sale.
	NOT_AVAILABLE = 3,
	## The expansion level or the required neighbour parcels are missing.
	REQUIREMENTS_UNMET = 4,
	## The economy service refused: not enough money.
	INSUFFICIENT_FUNDS = 5,
	## The request itself was malformed.
	INVALID_REQUEST = 6,
	## No economy service is connected, so nothing may be bought.
	NO_ECONOMY_SERVICE = 7,
	## The economy service refused for its own reason; see its message.
	REJECTED = 8,
}

const RESULT_NAMES: Dictionary = {
	PurchaseResult.OK: "OK",
	PurchaseResult.UNKNOWN_PARCEL: "UNKNOWN_PARCEL",
	PurchaseResult.ALREADY_OWNED: "ALREADY_OWNED",
	PurchaseResult.NOT_AVAILABLE: "NOT_AVAILABLE",
	PurchaseResult.REQUIREMENTS_UNMET: "REQUIREMENTS_UNMET",
	PurchaseResult.INSUFFICIENT_FUNDS: "INSUFFICIENT_FUNDS",
	PurchaseResult.INVALID_REQUEST: "INVALID_REQUEST",
	PurchaseResult.NO_ECONOMY_SERVICE: "NO_ECONOMY_SERVICE",
	PurchaseResult.REJECTED: "REJECTED",
}

## Emitted when a parcel was added to the registry.
signal parcel_added(parcel_id: StringName)
## Emitted whenever a parcel changed ownership state. [param ownership] is a
## [enum LandParcel.Ownership] value.
signal ownership_changed(parcel_id: StringName, ownership: int)
## Emitted after a successful purchase, with the price the economy approved.
signal parcel_purchased(parcel_id: StringName, price: int)
## Emitted for every refused purchase request.
signal purchase_rejected(parcel_id: StringName, code: int, message: String)
## Emitted when owning a parcel raised the airport expansion level.
signal expansion_level_changed(expansion_level: int)

## Optional economy hook. Set it with [method set_economy_validator].
var economy_validator: Callable = Callable()

var _parcels: Dictionary = {}
var _order: Array[String] = []
var _expansion_level: int = 1


# --- Collection --------------------------------------------------------------


## Registers one [LandParcel]. Returns `false` for a null, unnamed or duplicate
## parcel.
func add_parcel(parcel: Variant) -> bool:
	if parcel == null or not (parcel is Object):
		return false
	if parcel.get_script() != LandParcelScript:
		return false
	var key: String = String(parcel.id)
	if key.is_empty() or key == "<null>":
		return false
	if _parcels.has(key):
		return false
	_parcels[key] = parcel
	_order.append(key)
	parcel_added.emit(parcel.id)
	_recompute_expansion_level()
	return true


## Registers every parcel in [param parcels]. Returns how many were added.
func add_parcels(parcels: Array) -> int:
	var added: int = 0
	for parcel in parcels:
		if add_parcel(parcel):
			added += 1
	return added


## Every registered id, in registration order.
func parcel_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key in _order:
		ids.append(StringName(key))
	return ids


## True when a parcel with this id is registered.
func has_parcel(parcel_id: Variant) -> bool:
	return _parcels.has(String(parcel_id))


## The [LandParcel] with this id, or `null`.
func get_parcel(parcel_id: Variant) -> Variant:
	var key: String = String(parcel_id)
	if not _parcels.has(key):
		return null
	return _parcels[key]


## Number of registered parcels.
func parcel_count() -> int:
	return _order.size()


## The [LandParcel] whose footprint contains the world point
## ([param x], [param z]), or `null` when the point is outside every parcel.
##
## Borders belong to the parcel, so a point exactly on a corner or edge still
## selects it. If two parcels touch, the first in registration order wins; the
## sample layout has no shared borders at all.
func parcel_at(x: float, z: float) -> Variant:
	for key in _order:
		var parcel = _parcels[key]
		if bool(parcel.contains_point(x, z)):
			return parcel
	return null


# --- Ownership queries -------------------------------------------------------


## [enum LandParcel.Ownership] of the parcel, or `-1` when unknown.
func ownership_of(parcel_id: Variant) -> int:
	var key: String = String(parcel_id)
	if not _parcels.has(key):
		return -1
	return int(_parcels[key].ownership)


## True when the airport owns the parcel. Unknown ids are not owned.
func is_owned(parcel_id: Variant) -> bool:
	return ownership_of(parcel_id) == LandParcelScript.Ownership.OWNED


## True when the parcel is on offer (a purchase may still be blocked).
func is_available(parcel_id: Variant) -> bool:
	return ownership_of(parcel_id) == LandParcelScript.Ownership.AVAILABLE


## True when the parcel is not offered yet.
func is_locked(parcel_id: Variant) -> bool:
	return ownership_of(parcel_id) == LandParcelScript.Ownership.LOCKED


## Ids the airport owns, in registration order.
func owned_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key in _order:
		if _parcels[key].is_owned():
			ids.append(StringName(key))
	return ids


## Ids on offer that are not owned yet, in registration order.
func available_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key in _order:
		if _parcels[key].is_available():
			ids.append(StringName(key))
	return ids


## Ids that are not owned yet (available or locked), in registration order.
func locked_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key in _order:
		if not _parcels[key].is_owned():
			ids.append(StringName(key))
	return ids


func owned_count() -> int:
	return owned_ids().size()


func locked_count() -> int:
	return locked_ids().size()


## The airport expansion level implied by the parcels owned right now: 1 plus
## one per owned expansion parcel.
func expansion_level() -> int:
	return _expansion_level


## Changes ownership directly. Used when loading data, by the progression owner
## to put a parcel on offer, and by tests. Purchases go through
## [method request_purchase]. Returns a [enum PurchaseResult].
func set_ownership(parcel_id: Variant, ownership: int) -> int:
	var key: String = String(parcel_id)
	if key.is_empty():
		return PurchaseResult.INVALID_REQUEST
	if not _parcels.has(key):
		return PurchaseResult.UNKNOWN_PARCEL
	var valid_value: bool = (
		ownership >= LandParcelScript.Ownership.LOCKED
		and ownership <= LandParcelScript.Ownership.OWNED
	)
	if not valid_value:
		return PurchaseResult.INVALID_REQUEST
	_apply_ownership(key, ownership)
	return PurchaseResult.OK


# --- Requirements ------------------------------------------------------------


## True when the expansion level and the required parcels are satisfied.
func requirements_met(parcel_id: Variant) -> bool:
	var key: String = String(parcel_id)
	if not _parcels.has(key):
		return false
	var parcel = _parcels[key]
	if _expansion_level < int(parcel.min_expansion_level):
		return false
	for required in parcel.requires_parcels:
		if not is_owned(required):
			return false
	return true


## Player-facing explanation of what is still missing, or an empty string when
## the parcel can be bought.
func requirements_summary(parcel_id: Variant) -> String:
	var key: String = String(parcel_id)
	if not _parcels.has(key):
		return ""
	var parcel = _parcels[key]
	var parts: Array[String] = []
	if _expansion_level < int(parcel.min_expansion_level):
		parts.append("expansion level %d" % int(parcel.min_expansion_level))
	for required in parcel.requires_parcels:
		if not is_owned(required):
			parts.append(_parcel_name(String(required)))
	if parts.is_empty():
		return ""
	return "Requires " + ", ".join(parts)


## Why a purchase would fail right now, as a [enum PurchaseResult]. Returns
## [constant PurchaseResult.OK] when the request would go through to the economy
## service.
func blocked_code(parcel_id: Variant) -> int:
	var key: String = String(parcel_id)
	if key.is_empty():
		return PurchaseResult.INVALID_REQUEST
	if not _parcels.has(key):
		return PurchaseResult.UNKNOWN_PARCEL
	var parcel = _parcels[key]
	if parcel.is_owned():
		return PurchaseResult.ALREADY_OWNED
	if parcel.is_locked():
		return PurchaseResult.NOT_AVAILABLE
	if not requirements_met(parcel_id):
		return PurchaseResult.REQUIREMENTS_UNMET
	return PurchaseResult.OK


## True when [method request_purchase] would reach the economy service.
func can_request_purchase(parcel_id: Variant) -> bool:
	return blocked_code(parcel_id) == PurchaseResult.OK


# --- Selection contract ------------------------------------------------------


## Everything a selection panel needs about one parcel, as plain data.
##
## Returns an empty [Dictionary] for an unknown id, so the UI can clear the
## panel without error handling. Pass [param available_funds] (the balance the
## HUD is showing) to get [code]can_afford[/code] filled in; pass `-1` when the
## balance is unknown and check `balance_known`.
func parcel_view(parcel_id: Variant, available_funds: int = -1) -> Dictionary:
	var key: String = String(parcel_id)
	if not _parcels.has(key):
		return {}
	var parcel = _parcels[key]
	var blocked: int = blocked_code(parcel_id)
	var view: Dictionary = parcel.to_dictionary()
	view["requirements_met"] = requirements_met(parcel_id)
	view["requirements_summary"] = requirements_summary(parcel_id)
	view["blocked_code"] = blocked
	view["blocked_label"] = result_to_string(blocked)
	view["can_request_purchase"] = blocked == PurchaseResult.OK
	view["is_owned"] = parcel.is_owned()
	view["is_locked"] = parcel.is_locked()
	view["expansion_level"] = _expansion_level
	view["balance_known"] = available_funds >= 0
	view["available_funds"] = available_funds
	view["can_afford"] = (
		available_funds < 0 or int(parcel.purchase_price) <= available_funds
	)
	return view


# --- Purchasing --------------------------------------------------------------


## Asks the economy validator to approve buying [param parcel_id], then updates
## ownership. Returns a [enum PurchaseResult]; ownership only changes on
## [constant PurchaseResult.OK].
func request_purchase(parcel_id: Variant) -> int:
	var key: String = String(parcel_id)
	if key.is_empty():
		return _refuse(key, PurchaseResult.INVALID_REQUEST, "Empty parcel id.")
	if not _parcels.has(key):
		return _refuse(key, PurchaseResult.UNKNOWN_PARCEL, "No such parcel.")
	var parcel = _parcels[key]
	var blocked: int = blocked_code(parcel_id)
	if blocked != PurchaseResult.OK:
		return _refuse(key, blocked, _blocked_message(parcel_id, blocked))
	if not economy_validator.is_valid():
		return _refuse(
			key, PurchaseResult.NO_ECONOMY_SERVICE, "No economy service connected."
		)

	var verdict: Variant = economy_validator.call(parcel.id, int(parcel.purchase_price))
	if typeof(verdict) != TYPE_DICTIONARY:
		return _refuse(
			key, PurchaseResult.INVALID_REQUEST, "Economy service returned no verdict."
		)
	var decision: Dictionary = verdict
	if not bool(decision.get("approved", false)):
		var code: int = int(decision.get("code", PurchaseResult.INSUFFICIENT_FUNDS))
		var message: String = String(decision.get("message", "Purchase refused."))
		return _refuse(key, code, message)

	var price: int = int(parcel.purchase_price)
	_apply_ownership(key, LandParcelScript.Ownership.OWNED)
	parcel_purchased.emit(parcel.id, price)
	return PurchaseResult.OK


## Connects the economy hook. Pass an empty [Callable] to disconnect.
func set_economy_validator(validator: Callable) -> void:
	economy_validator = validator


## True when an economy service is connected.
func has_economy_service() -> bool:
	return economy_validator.is_valid()


# --- Data validation ---------------------------------------------------------


## Checks the layout for data errors. Returns a list of human-readable problems;
## an empty list means the data is consistent.
func validate_data() -> Array[String]:
	var problems: Array[String] = []
	var core_count: int = 0
	for key in _order:
		var parcel = _parcels[key]
		if parcel.is_core:
			core_count += 1
		if parcel.display_name.strip_edges().is_empty():
			problems.append("%s: empty display name" % key)
		if int(parcel.purchase_price) < 0:
			problems.append("%s: negative price" % key)
		if parcel.size.x <= 0.0 or parcel.size.y <= 0.0:
			problems.append("%s: empty footprint" % key)
		if int(parcel.min_expansion_level) < 1:
			problems.append("%s: expansion requirement below 1" % key)
		for neighbour in parcel.neighbours:
			var neighbour_key: String = String(neighbour)
			if neighbour_key == key:
				problems.append("%s: lists itself as a neighbour" % key)
			elif not _parcels.has(neighbour_key):
				problems.append("%s: unknown neighbour %s" % [key, neighbour_key])
			elif not _parcels[neighbour_key].neighbours.has(parcel.id):
				problems.append("%s: neighbour %s does not link back" % [key, neighbour_key])
		for required in parcel.requires_parcels:
			if not _parcels.has(String(required)):
				problems.append("%s: requires unknown parcel %s" % [key, String(required)])
	if core_count != 1:
		problems.append("expected exactly one core parcel, found %d" % core_count)
	if not _parcels.is_empty() and not _is_connected():
		problems.append("parcel graph is not connected")
	problems.append_array(_overlap_problems())
	return problems


## True when [method validate_data] reports no problems.
func is_consistent() -> bool:
	return validate_data().is_empty()


## Counts for the world panel, cheap to call every frame.
func summary() -> Dictionary:
	var available: int = 0
	var total_price: int = 0
	for key in _order:
		var parcel = _parcels[key]
		if parcel.is_available():
			available += 1
			total_price += int(parcel.purchase_price)
	return {
		"parcels": _order.size(),
		"owned": owned_count(),
		"locked": locked_count(),
		"available": available,
		"expansion_level": _expansion_level,
		"available_price_total": total_price,
	}


## Human-readable name of a [enum PurchaseResult] code.
static func result_to_string(code: int) -> String:
	return RESULT_NAMES.get(code, "UNKNOWN_RESULT(%d)" % code)


# --- Internals ---------------------------------------------------------------


func _apply_ownership(key: String, ownership: int) -> void:
	var parcel = _parcels[key]
	if int(parcel.ownership) == ownership:
		return
	parcel.ownership = ownership
	ownership_changed.emit(parcel.id, ownership)
	_recompute_expansion_level()


func _recompute_expansion_level() -> void:
	var level: int = 1
	for key in _order:
		var parcel = _parcels[key]
		if parcel.is_owned() and parcel.is_expansion_parcel():
			level += 1
	if level != _expansion_level:
		_expansion_level = level
		expansion_level_changed.emit(_expansion_level)


func _refuse(key: String, code: int, message: String) -> int:
	purchase_rejected.emit(StringName(key), code, message)
	return code


func _blocked_message(parcel_id: Variant, blocked: int) -> String:
	match blocked:
		PurchaseResult.ALREADY_OWNED:
			return "This land is already owned."
		PurchaseResult.NOT_AVAILABLE:
			return "This land is not on offer yet."
		PurchaseResult.REQUIREMENTS_UNMET:
			return requirements_summary(parcel_id)
		_:
			return result_to_string(blocked)


func _parcel_name(key: String) -> String:
	if not _parcels.has(key):
		return key
	return String(_parcels[key].display_name)


func _is_connected() -> bool:
	var start: String = ""
	for key in _order:
		if _parcels[key].is_core:
			start = key
			break
	if start.is_empty():
		start = _order[0]
	var seen: Dictionary = {start: true}
	var queue: Array[String] = [start]
	while not queue.is_empty():
		var current: String = queue.pop_front()
		for neighbour in _parcels[current].neighbours:
			var neighbour_key: String = String(neighbour)
			if _parcels.has(neighbour_key) and not seen.has(neighbour_key):
				seen[neighbour_key] = true
				queue.append(neighbour_key)
	return seen.size() == _order.size()


func _overlap_problems() -> Array[String]:
	var problems: Array[String] = []
	for first in _order.size():
		for second in range(first + 1, _order.size()):
			var a = _parcels[_order[first]]
			var b = _parcels[_order[second]]
			if _footprints_overlap(a, b):
				problems.append(
					"%s overlaps %s" % [_order[first], _order[second]]
				)
	return problems


func _footprints_overlap(a: Variant, b: Variant) -> bool:
	var a_half: Vector2 = Vector2(a.size.x, a.size.y) * 0.5
	var b_half: Vector2 = Vector2(b.size.x, b.size.y) * 0.5
	var a_centre: Vector2 = Vector2(a.position.x, a.position.z)
	var b_centre: Vector2 = Vector2(b.position.x, b.position.z)
	return (
		absf(a_centre.x - b_centre.x) < a_half.x + b_half.x
		and absf(a_centre.y - b_centre.y) < a_half.y + b_half.y
	)
