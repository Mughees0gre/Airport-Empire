extends RefCounted
class_name EconomyManager

## Airport economy for M3: balance, flight income, operating expenses, gate
## unlocks and upgrades.
##
## The module is deliberately independent of the flight simulation. It never
## reads a scene, a node or a flight manager; callers tell it what happened
## ("this flight finished", "the player wants gate 2") and it decides whether
## money may move. Everything it knows about prices comes from an
## [EconomyConfig], so no financial value is hardcoded in logic.
##
## [b]Money is whole credits (`int`).[/b] Integers avoid floating point drift in
## balances and make tests exact.
##
## [b]Every mutating call returns one of the [enum Result] codes[/b] and leaves
## the balance untouched on failure. Successful moves emit a signal, are written
## to the transaction history with the reason and the resulting balance, and are
## [i]idempotent[/i] when they carry a reference: awarding income for `FL001`
## twice pays once, the second call returns
## [constant Result.DUPLICATE_TRANSACTION].
##
## Example:
## [codeblock]
## var economy := EconomyManager.new(EconomyConfig.new())
## economy.install_default_upgrades()
##
## if economy.award_flight_income(&"FL001", &"small") == EconomyManager.Result.OK:
##     print("balance ", economy.balance())
##
## economy.buy_upgrade(&"crew_training")
## [/codeblock]
##
## The flight ids are [StringName]s, matching the rest of the simulation. The
## manager never stores flight objects, only the ids it was given.

const EconomyConfigScript = preload("res://scripts/economy/economy_config.gd")
const EconomyUpgradeScript = preload("res://scripts/economy/economy_upgrade.gd")

## Outcome of economy calls. Anything other than [constant Result.OK] means
## nothing changed.
enum Result {
	OK = 0,
	## The amount was zero, negative, or not a usable whole number of credits.
	INVALID_AMOUNT = 1,
	## The amount would push the balance past [constant MAX_BALANCE].
	AMOUNT_TOO_LARGE = 2,
	## A transaction needs a non-empty reason.
	INVALID_REASON = 3,
	## A flight id, gate reference or other identifier was empty.
	INVALID_REFERENCE = 4,
	## The airport cannot afford the charge or purchase.
	INSUFFICIENT_FUNDS = 5,
	## This referenced transaction (or this gate/upgrade purchase) already ran.
	DUPLICATE_TRANSACTION = 6,
	## The gate index is outside the configured gates.
	UNKNOWN_GATE = 7,
	## The airport already owns that gate.
	ALREADY_OWNED = 8,
	## No upgrade is registered under that id.
	UNKNOWN_UPGRADE = 9,
	## The upgrade is already at [member EconomyUpgrade.max_level].
	MAX_LEVEL = 10,
	## An upgrade definition was incomplete or reused an existing id.
	INVALID_CONFIG = 11,
}

## Balance ceiling; keeps every balance inside 32-bit signed range.
const MAX_BALANCE: int = 2147483647

## Reasons used by the built-in operations. The generic methods accept any
## non-empty reason, so gameplay code can invent its own.
const REASON_FLIGHT_INCOME: StringName = &"flight_income"
const REASON_FLIGHT_EXPENSES: StringName = &"flight_expenses"
const REASON_OPERATING: StringName = &"operating_cost"
const REASON_STAFF: StringName = &"staff_cost"
const REASON_SERVICING: StringName = &"servicing_cost"
const REASON_MAINTENANCE: StringName = &"maintenance_cost"
const REASON_GATE_UNLOCK: StringName = &"gate_unlock"
const REASON_UPGRADE: StringName = &"upgrade"

# Names for result_to_string().
const RESULT_NAMES: Dictionary = {
	Result.OK: "OK",
	Result.INVALID_AMOUNT: "INVALID_AMOUNT",
	Result.AMOUNT_TOO_LARGE: "AMOUNT_TOO_LARGE",
	Result.INVALID_REASON: "INVALID_REASON",
	Result.INVALID_REFERENCE: "INVALID_REFERENCE",
	Result.INSUFFICIENT_FUNDS: "INSUFFICIENT_FUNDS",
	Result.DUPLICATE_TRANSACTION: "DUPLICATE_TRANSACTION",
	Result.UNKNOWN_GATE: "UNKNOWN_GATE",
	Result.ALREADY_OWNED: "ALREADY_OWNED",
	Result.UNKNOWN_UPGRADE: "UNKNOWN_UPGRADE",
	Result.MAX_LEVEL: "MAX_LEVEL",
	Result.INVALID_CONFIG: "INVALID_CONFIG",
}
## Emitted after every balance change. [param delta] is signed.
signal balance_changed(new_balance: int, delta: int, reason: StringName)
## Emitted after money was added.
signal income_received(amount: int, reason: StringName, reference: StringName)
## Emitted after money was taken as an operating expense.
signal expense_charged(amount: int, reason: StringName, reference: StringName)
## Emitted after a gate was bought.
signal gate_unlocked(gate_index: int, cost: int, balance: int)
## Emitted after an upgrade level was bought.
signal upgrade_purchased(upgrade_id: StringName, level: int, cost: int, balance: int)
## Emitted for every rejected call, after the state was left untouched.
signal transaction_rejected(code: int, amount: int, label: StringName)

# Configuration is typed through the preload constant so this file parses even
# before the editor has built the global class cache.
var _config: EconomyConfigScript
# StringName -> EconomyUpgrade
var _upgrades: Dictionary = {}
var _upgrade_order: Array[StringName] = []

var _balance: int = 0
var _starting_balance: int = 0
var _total_income: int = 0
var _total_operating_expenses: int = 0
var _total_purchases: int = 0

var _history: Array[Dictionary] = []
var _sequence: int = 0
var _seen_references: Dictionary = {}
var _gate_owned: Array[bool] = []


## Builds an economy from [param config]. A default [EconomyConfig] is created
## when none is supplied.
func _init(config: EconomyConfigScript = null) -> void:
	_config = config if config != null else EconomyConfigScript.new()
	_starting_balance = maxi(_config.starting_balance, 0)
	_balance = _starting_balance

	var gates: int = maxi(_config.gate_count, 1)
	_gate_owned.resize(gates)
	for gate_index in gates:
		_gate_owned[gate_index] = gate_index < _config.initial_gate_count


# --- Income ------------------------------------------------------------------


## Adds [param amount] credits and records the transaction.
##
## [param reason] must be non-empty. [param reference] is optional: when given,
## the same reason + reference pair can only be paid once, which is what makes
## repeated calls harmless.
func add_income(amount: int, reason: StringName, reference: StringName = &"") -> int:
	if amount <= 0:
		return _reject(Result.INVALID_AMOUNT, amount, reason)
	if reason == &"":
		return _reject(Result.INVALID_REASON, amount, reason)
	var key: String = _reference_key(reason, reference)
	if key != "" and _seen_references.has(key):
		return _reject(Result.DUPLICATE_TRANSACTION, amount, reason)
	if _balance > MAX_BALANCE - amount:
		return _reject(Result.AMOUNT_TOO_LARGE, amount, reason)

	_remember(key)
	_post_income(amount, reason, reference)
	return Result.OK


## Pays the configured income for a completed flight.
##
## The aircraft type selects the amount ([method EconomyConfig.flight_income_for]);
## an empty or unknown type falls back to the default income. The flight id is
## the idempotency key, so a flight can only ever be paid once.
func award_flight_income(flight_id: StringName, aircraft_type: StringName = &"") -> int:
	if flight_id == &"":
		return _reject(Result.INVALID_REFERENCE, 0, REASON_FLIGHT_INCOME)
	var amount: int = _config.flight_income_for(aircraft_type)
	var reference: StringName = _flight_reference(flight_id)
	return add_income(amount, REASON_FLIGHT_INCOME, reference)


# --- Expenses ----------------------------------------------------------------


## Charges [param amount] credits as an operating expense.
##
## Fails with [constant Result.INSUFFICIENT_FUNDS] and changes nothing when the
## airport cannot pay. [param reference] behaves as in [method add_income].
func charge_expense(amount: int, reason: StringName, reference: StringName = &"") -> int:
	if amount <= 0:
		return _reject(Result.INVALID_AMOUNT, amount, reason)
	if reason == &"":
		return _reject(Result.INVALID_REASON, amount, reason)
	var key: String = _reference_key(reason, reference)
	if key != "" and _seen_references.has(key):
		return _reject(Result.DUPLICATE_TRANSACTION, amount, reason)
	if amount > _balance:
		return _reject(Result.INSUFFICIENT_FUNDS, amount, reason)

	_remember(key)
	_post_expense(amount, reason, reference)
	return Result.OK


## Charges the configured per-flight costs for [param flight_id]: operating,
## staff, servicing and maintenance.
##
## All four are pre-checked together, so a flight is either charged every
## category or none of them: a failure never leaves a partly-paid flight. Each
## charged category is its own history entry, all sharing the flight reference.
func charge_flight_expenses(flight_id: StringName) -> int:
	if flight_id == &"":
		return _reject(Result.INVALID_REFERENCE, 0, REASON_FLIGHT_EXPENSES)
	var reference: StringName = _flight_reference(flight_id)

	var reasons: Array[StringName] = []
	var amounts: Array[int] = []
	_collect_charge(reasons, amounts, REASON_OPERATING, _config.operating_cost)
	_collect_charge(reasons, amounts, REASON_STAFF, _config.staff_cost)
	_collect_charge(reasons, amounts, REASON_SERVICING, _config.servicing_cost)
	_collect_charge(reasons, amounts, REASON_MAINTENANCE, _config.maintenance_cost)

	if reasons.is_empty():
		return Result.OK  # every category configured as zero

	var total: int = 0
	for index in reasons.size():
		if _seen_references.has(_reference_key(reasons[index], reference)):
			return _reject(Result.DUPLICATE_TRANSACTION, amounts[index], reasons[index])
		total += amounts[index]

	if total > _balance:
		return _reject(Result.INSUFFICIENT_FUNDS, total, REASON_FLIGHT_EXPENSES)

	for index in reasons.size():
		_remember(_reference_key(reasons[index], reference))
		_post_expense(amounts[index], reasons[index], reference)
	return Result.OK


# --- Gates -------------------------------------------------------------------


## True when the airport owns [param gate_index].
func is_gate_owned(gate_index: int) -> bool:
	if gate_index < 0 or gate_index >= _gate_owned.size():
		return false
	return _gate_owned[gate_index]


## Number of gates the airport owns.
func owned_gate_count() -> int:
	var owned: int = 0
	for gate_index in _gate_owned.size():
		if _gate_owned[gate_index]:
			owned += 1
	return owned


## Indices of the gates the airport owns, ascending.
func owned_gate_indices() -> Array[int]:
	var owned: Array[int] = []
	for gate_index in _gate_owned.size():
		if _gate_owned[gate_index]:
			owned.append(gate_index)
	return owned


## Total gates the economy knows about.
func gate_count() -> int:
	return _gate_owned.size()


## Price of [param gate_index], or `-1` when the gate is unknown.
func gate_unlock_cost(gate_index: int) -> int:
	if gate_index < 0 or gate_index >= _gate_owned.size():
		return -1
	return _config.gate_unlock_cost(gate_index)


## Buys [param gate_index].
##
## Returns [constant Result.ALREADY_OWNED] for a second purchase of the same
## gate and [constant Result.INSUFFICIENT_FUNDS] (with no change) when the
## airport cannot pay.
func unlock_gate(gate_index: int) -> int:
	if gate_index < 0 or gate_index >= _gate_owned.size():
		return _reject(Result.UNKNOWN_GATE, 0, REASON_GATE_UNLOCK)
	if _gate_owned[gate_index]:
		return _reject(Result.ALREADY_OWNED, 0, REASON_GATE_UNLOCK)

	var cost: int = _config.gate_unlock_cost(gate_index)
	if cost < 0:
		return _reject(Result.UNKNOWN_GATE, 0, REASON_GATE_UNLOCK)

	var key: String = "gate:%d" % gate_index
	if _seen_references.has(key):
		return _reject(Result.DUPLICATE_TRANSACTION, cost, REASON_GATE_UNLOCK)
	if cost > _balance:
		return _reject(Result.INSUFFICIENT_FUNDS, cost, REASON_GATE_UNLOCK)

	_gate_owned[gate_index] = true
	_remember(key)
	_post_purchase(cost, REASON_GATE_UNLOCK, StringName("gate:%d" % gate_index), "gate_unlock")
	gate_unlocked.emit(gate_index, cost, _balance)
	return Result.OK


# --- Upgrades ----------------------------------------------------------------


## Registers an upgrade the player can buy.
##
## Returns [constant Result.INVALID_CONFIG] for an empty id or name, a
## non-positive cost or level count, or an id that already exists.
func register_upgrade(
	upgrade_id: StringName,
	display_name: String,
	base_cost: int,
	max_level: int,
	effect_per_level: float,
	cost_growth: float = 1.5
) -> int:
	if upgrade_id == &"" or display_name == "":
		return _reject(Result.INVALID_CONFIG, 0, REASON_UPGRADE)
	if base_cost <= 0 or max_level <= 0:
		return _reject(Result.INVALID_CONFIG, base_cost, REASON_UPGRADE)
	if _upgrades.has(upgrade_id):
		return _reject(Result.INVALID_CONFIG, base_cost, REASON_UPGRADE)

	var upgrade = EconomyUpgradeScript.new(
		upgrade_id, display_name, base_cost, max_level, effect_per_level, cost_growth
	)
	_upgrades[upgrade_id] = upgrade
	_upgrade_order.append(upgrade_id)
	return Result.OK


## Installs every upgrade described by [member EconomyConfig.default_upgrades].
## Returns how many upgrades were added; entries that already exist are skipped.
func install_default_upgrades() -> int:
	var installed: int = 0
	for id_key in _config.default_upgrades:
		var upgrade_id := StringName(String(id_key))
		if _upgrades.has(upgrade_id):
			continue
		var spec: Dictionary = _config.default_upgrades[id_key]
		var code: int = register_upgrade(
			upgrade_id,
			String(spec.get("name", String(upgrade_id))),
			int(spec.get("base_cost", 0)),
			int(spec.get("max_level", 1)),
			float(spec.get("effect_per_level", 0.0)),
			float(spec.get("cost_growth", 1.5))
		)
		if code == Result.OK:
			installed += 1
	return installed


## True when [param upgrade_id] is registered.
func has_upgrade(upgrade_id: StringName) -> bool:
	return _upgrades.has(upgrade_id)


## Registered upgrade ids, in registration order.
func upgrade_ids() -> Array[StringName]:
	return _upgrade_order.duplicate()


## Current level of [param upgrade_id], or `-1` when it is unknown.
func upgrade_level(upgrade_id: StringName) -> int:
	if not _upgrades.has(upgrade_id):
		return -1
	return int(_upgrades[upgrade_id].level)


## Total effect of [param upgrade_id] at its current level, or `0.0` when unknown.
func upgrade_effect(upgrade_id: StringName) -> float:
	if not _upgrades.has(upgrade_id):
		return 0.0
	return float(_upgrades[upgrade_id].current_effect())


## Highest level of [param upgrade_id], or `-1` when it is unknown.
func upgrade_max_level(upgrade_id: StringName) -> int:
	if not _upgrades.has(upgrade_id):
		return -1
	return int(_upgrades[upgrade_id].max_level)


## Cost of the next level of [param upgrade_id]: `-1` when unknown, `0` when maxed.
func upgrade_next_cost(upgrade_id: StringName) -> int:
	if not _upgrades.has(upgrade_id):
		return -1
	return int(_upgrades[upgrade_id].next_cost())


## True when [param upgrade_id] exists and is at its maximum level.
func upgrade_is_maxed(upgrade_id: StringName) -> bool:
	if not _upgrades.has(upgrade_id):
		return false
	return bool(_upgrades[upgrade_id].is_maxed())


## Display name of [param upgrade_id], or an empty string when unknown.
func upgrade_display_name(upgrade_id: StringName) -> String:
	if not _upgrades.has(upgrade_id):
		return ""
	return String(_upgrades[upgrade_id].display_name)


## Plain-data copy of every upgrade, in registration order.
func upgrade_snapshot() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for upgrade_id in _upgrade_order:
		rows.append(_upgrades[upgrade_id].to_dict())
	return rows


## Buys the next level of [param upgrade_id].
##
## Returns [constant Result.MAX_LEVEL] at the top level and
## [constant Result.INSUFFICIENT_FUNDS] (with no change) when the airport cannot
## pay. Buying the same upgrade repeatedly is the intended way to level it up,
## so no duplicate protection applies here.
func buy_upgrade(upgrade_id: StringName) -> int:
	if not _upgrades.has(upgrade_id):
		return _reject(Result.UNKNOWN_UPGRADE, 0, REASON_UPGRADE)
	var upgrade = _upgrades[upgrade_id]
	if bool(upgrade.is_maxed()):
		return _reject(Result.MAX_LEVEL, 0, REASON_UPGRADE)

	var cost: int = int(upgrade.next_cost())
	if cost > _balance:
		return _reject(Result.INSUFFICIENT_FUNDS, cost, REASON_UPGRADE)

	upgrade.level = int(upgrade.level) + 1
	var label: StringName = StringName("upgrade:" + String(upgrade_id))
	_post_purchase(cost, REASON_UPGRADE, label, "upgrade")
	upgrade_purchased.emit(upgrade_id, int(upgrade.level), cost, _balance)
	return Result.OK


# --- Queries -----------------------------------------------------------------


## Current spendable balance.
func balance() -> int:
	return _balance


## Balance the airport started with.
func starting_balance() -> int:
	return _starting_balance


## Every credit ever earned.
func total_income() -> int:
	return _total_income


## Every credit ever spent, operating expenses plus purchases.
func total_expenses() -> int:
	return _total_operating_expenses + _total_purchases


## Credits spent on operating expenses only.
func total_operating_expenses() -> int:
	return _total_operating_expenses


## Credits spent on gates and upgrades.
func total_purchases() -> int:
	return _total_purchases


## Income minus all spending.
func net() -> int:
	return _total_income - total_expenses()


## True when the airport can pay [param amount] right now.
func can_afford(amount: int) -> bool:
	return amount > 0 and amount <= _balance


## Number of transactions in the history.
func transaction_count() -> int:
	return _history.size()


## Full transaction history, oldest first. The returned dictionaries are copies.
func history() -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	for entry in _history:
		copy.append(entry.duplicate())
	return copy


## The last [param count] transactions, oldest first.
func recent_transactions(count: int) -> Array[Dictionary]:
	var all: Array[Dictionary] = history()
	var recent: Array[Dictionary] = []
	if count <= 0:
		return recent
	var start: int = maxi(all.size() - count, 0)
	for index in range(start, all.size()):
		recent.append(all[index])
	return recent


## True when a transaction with this reason + reference has already been applied.
func has_reference(reason: StringName, reference: StringName) -> bool:
	var key: String = _reference_key(reason, reference)
	return key != "" and _seen_references.has(key)


## Read-only snapshot for debugging and for a future save system.
func snapshot() -> Dictionary:
	var upgrades: Dictionary = {}
	for upgrade_id in _upgrade_order:
		upgrades[String(upgrade_id)] = int(_upgrades[upgrade_id].level)
	return {
		"starting_balance": _starting_balance,
		"balance": _balance,
		"total_income": _total_income,
		"total_operating_expenses": _total_operating_expenses,
		"total_purchases": _total_purchases,
		"gates_owned": _gate_owned.duplicate(),
		"upgrades": upgrades,
		"transactions": _history.size(),
	}


# --- Static helpers ----------------------------------------------------------


## Human-readable name of a [enum Result] code, for logs and debug UI.
static func result_to_string(code: int) -> String:
	return RESULT_NAMES.get(code, "UNKNOWN_RESULT(%d)" % code)




# --- Internals ---------------------------------------------------------------


func _flight_reference(flight_id: StringName) -> StringName:
	return StringName("flight:" + String(flight_id))


func _reference_key(reason: StringName, reference: StringName) -> String:
	if reference == &"":
		return ""
	return "%s|%s" % [String(reason), String(reference)]


func _remember(key: String) -> void:
	if key != "":
		_seen_references[key] = true


func _collect_charge(
	reasons: Array[StringName], amounts: Array[int], reason: StringName, amount: int
) -> void:
	if amount <= 0:
		return
	reasons.append(reason)
	amounts.append(amount)


func _post_income(amount: int, reason: StringName, reference: StringName) -> void:
	var before: int = _balance
	_balance += amount
	_total_income += amount
	_record("income", amount, amount, reason, reference, before, _balance)
	income_received.emit(amount, reason, reference)
	balance_changed.emit(_balance, amount, reason)


func _post_expense(amount: int, reason: StringName, reference: StringName) -> void:
	var before: int = _balance
	_balance -= amount
	_total_operating_expenses += amount
	_record("expense", amount, -amount, reason, reference, before, _balance)
	expense_charged.emit(amount, reason, reference)
	balance_changed.emit(_balance, -amount, reason)


func _post_purchase(
	cost: int, reason: StringName, reference: StringName, entry_type: String
) -> void:
	if cost <= 0:
		return
	var before: int = _balance
	_balance -= cost
	_total_purchases += cost
	_record(entry_type, cost, -cost, reason, reference, before, _balance)
	balance_changed.emit(_balance, -cost, reason)


func _record(
	entry_type: String,
	magnitude: int,
	signed_amount: int,
	reason: StringName,
	reference: StringName,
	before: int,
	after: int
) -> void:
	_sequence += 1
	_history.append(
		{
			"sequence": _sequence,
			"type": entry_type,
			"amount": magnitude,
			"signed_amount": signed_amount,
			"reason": String(reason),
			"reference": String(reference),
			"balance_before": before,
			"balance_after": after,
		}
	)
	var limit: int = _config.max_history_entries
	if limit > 0 and _history.size() > limit:
		_history.pop_front()


func _reject(code: int, amount: int, label: StringName) -> int:
	transaction_rejected.emit(code, amount, label)
	return code
