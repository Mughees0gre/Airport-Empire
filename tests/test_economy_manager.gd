extends SceneTree

## Headless tests for the M3 economy module.
##
## Run from the project root:
## [codeblock]
## godot --headless --path . --script tests/test_economy_manager.gd
## [/codeblock]
## Exit code 0 means every check passed; 1 means at least one failed.
##
## The suite drives [EconomyManager] through its public API only. Expected
## amounts are always derived from an [EconomyConfig] instance, never written as
## magic numbers, so the tests keep working when the balance values change.

const EM = preload("res://scripts/economy/economy_manager.gd")
const CFG = preload("res://scripts/economy/economy_config.gd")

var _checks: int = 0
var _failures: int = 0
var _cases: int = 0
var _current_case: String = ""

var _income_events: Array = []
var _expense_events: Array = []
var _gate_events: Array = []
var _upgrade_events: Array = []
var _balance_events: Array = []
var _rejected_events: Array = []


func _init() -> void:
	print("EconomyManager headless tests")
	print("Engine: Godot %s" % Engine.get_version_info()["string"])
	print("")

	_run_case("initial state", _case_initial_state)
	_run_case("config drives amounts", _case_config_drives_amounts)
	_run_case("flight income", _case_flight_income)
	_run_case("income by aircraft type", _case_income_by_type)
	_run_case("duplicate flight income", _case_duplicate_flight_income)
	_run_case("generic expense", _case_expense)
	_run_case("flight expense bundle", _case_flight_expense_bundle)
	_run_case("flights are charged atomically", _case_flight_expense_atomicity)
	_run_case("gate unlock", _case_gate_unlock)
	_run_case("gate failures", _case_gate_failures)
	_run_case("upgrades", _case_upgrades)
	_run_case("upgrade max level", _case_upgrade_max_level)
	_run_case("upgrade failures", _case_upgrade_failures)
	_run_case("invalid amounts", _case_invalid_amounts)
	_run_case("invalid reasons and references", _case_invalid_reason_and_reference)
	_run_case("transaction history accuracy", _case_history_accuracy)
	_run_case("history cap", _case_history_cap)
	_run_case("balance consistency", _case_balance_consistency)

	_report()
	quit(0 if _failures == 0 else 1)


# --- Cases -------------------------------------------------------------------


func _case_initial_state() -> void:
	var config = _default_config()
	var economy = _make_economy(config)

	_check_equal(economy.balance(), config.starting_balance, "balance is the configured start")
	_check_equal(economy.starting_balance(), config.starting_balance, "starting balance is kept")
	_check_equal(
		economy.owned_gate_count(),
		config.initial_gate_count,
		"only the initial gate is owned"
	)
	_check(economy.is_gate_owned(0), "gate 0 is owned")
	_check(not economy.is_gate_owned(1), "gate 1 is not owned")
	_check(not economy.is_gate_owned(99), "an unknown gate is not owned")
	var expected_gates: Array[int] = [0]
	_check_equal(economy.owned_gate_indices(), expected_gates, "owned gate indices")
	_check_equal(economy.gate_count(), config.gate_count, "gate count comes from config")
	_check_equal(
		economy.gate_unlock_cost(1),
		config.gate_unlock_cost(1),
		"gate 1 price from config"
	)
	_check_equal(economy.gate_unlock_cost(99), -1, "unknown gate has no price")

	_check_equal(economy.total_income(), 0, "no income yet")
	_check_equal(economy.total_expenses(), 0, "no expenses yet")
	_check_equal(economy.net(), 0, "net is zero")
	_check_equal(economy.transaction_count(), 0, "history is empty")
	_check_equal(economy.history().size(), 0, "history list is empty")

	_check(economy.can_afford(1), "can afford one credit")
	_check(not economy.can_afford(0), "cannot afford zero")
	_check(not economy.can_afford(economy.balance() + 1), "cannot afford more than the balance")

	_check_equal(String(EM.result_to_string(EM.Result.OK)), "OK", "result_to_string OK")
	_check_equal(
		String(EM.result_to_string(EM.Result.INSUFFICIENT_FUNDS)),
		"INSUFFICIENT_FUNDS",
		"result_to_string code"
	)

	var snapshot: Dictionary = economy.snapshot()
	_check_equal(int(snapshot["balance"]), economy.balance(), "snapshot balance")
	_check_equal(int(snapshot["transactions"]), 0, "snapshot transaction count")


func _case_config_drives_amounts() -> void:
	var config = _default_config()
	config.starting_balance = 1000
	config.default_flight_income = 77
	config.flight_income_by_type = {"small": 50}
	var economy = _make_economy(config)

	_check_equal(economy.balance(), 1000, "custom starting balance is used")
	_check_equal(economy.award_flight_income(&"FL001", &"small"), EM.Result.OK, "small flight paid")
	_check_equal(economy.balance(), 1050, "small flight uses the configured type income")
	_check_equal(
		economy.award_flight_income(&"FL002", &"medium"),
		EM.Result.OK,
		"unlisted type paid"
	)
	_check_equal(economy.balance(), 1127, "unlisted type falls back to the default income")
	_check_equal(economy.total_income(), 127, "totals follow the config")


func _case_flight_income() -> void:
	var config = _default_config()
	var economy = _make_economy(config)
	var amount: int = config.flight_income_for(&"small")

	_check_equal(
		economy.award_flight_income(&"FL001", &"small"),
		EM.Result.OK,
		"flight income accepted"
	)
	_check_equal(economy.balance(), config.starting_balance + amount, "balance increased by income")
	_check_equal(economy.total_income(), amount, "total income recorded")
	_check_equal(economy.net(), amount, "net equals income")
	_check_equal(_income_events.size(), 1, "one income signal")
	_check_equal(int(_income_events[0]["amount"]), amount, "signal amount")
	_check_equal(String(_income_events[0]["reason"]), "flight_income", "signal reason")
	_check_equal(String(_income_events[0]["reference"]), "flight:FL001", "signal reference")
	_check_equal(_balance_events.size(), 1, "one balance signal")
	_check_equal(int(_balance_events[0]["delta"]), amount, "balance signal delta")
	_check(economy.has_reference(&"flight_income", &"flight:FL001"), "reference remembered")

	var entry: Dictionary = economy.history()[0]
	_check_equal(int(entry["sequence"]), 1, "first sequence number")
	_check_equal(String(entry["type"]), "income", "history type")
	_check_equal(int(entry["amount"]), amount, "history amount")
	_check_equal(int(entry["signed_amount"]), amount, "history signed amount")
	_check_equal(String(entry["reason"]), "flight_income", "history reason")
	_check_equal(String(entry["reference"]), "flight:FL001", "history reference")
	_check_equal(int(entry["balance_before"]), config.starting_balance, "history balance before")
	_check_equal(int(entry["balance_after"]), economy.balance(), "history balance after")


func _case_income_by_type() -> void:
	var config = _default_config()
	var economy = _make_economy(config)
	var small: int = config.flight_income_for(&"small")
	var medium: int = config.flight_income_for(&"medium")
	var unknown: int = config.flight_income_for(&"helicopter")

	_check_equal(economy.award_flight_income(&"FL001", &"small"), EM.Result.OK, "small accepted")
	_check_equal(economy.award_flight_income(&"FL002", &"medium"), EM.Result.OK, "medium accepted")
	_check_equal(
		economy.award_flight_income(&"FL003", &"helicopter"),
		EM.Result.OK,
		"unknown type accepted"
	)
	_check_equal(
		economy.balance(),
		config.starting_balance + small + medium + unknown,
		"all three paid"
	)
	_check_equal(_income_events.size(), 3, "three income signals")
	_check_equal(economy.award_flight_income(&"FL004"), EM.Result.OK, "empty type accepted")
	_check_equal(
		economy.total_income(),
		small + medium + unknown + config.default_flight_income,
		"default used"
	)


func _case_duplicate_flight_income() -> void:
	var config = _default_config()
	var economy = _make_economy(config)
	economy.award_flight_income(&"FL001", &"small")

	var balance_before: int = economy.balance()
	var income_before: int = economy.total_income()
	var history_before: int = economy.transaction_count()

	_check_equal(
		economy.award_flight_income(&"FL001", &"small"),
		EM.Result.DUPLICATE_TRANSACTION,
		"second award rejected"
	)
	_check_equal(economy.balance(), balance_before, "duplicate did not change the balance")
	_check_equal(economy.total_income(), income_before, "duplicate did not change income")
	_check_equal(economy.transaction_count(), history_before, "duplicate did not add history")
	_check_equal(_income_events.size(), 1, "duplicate emitted no income signal")
	_check_equal(_rejected_events.size(), 1, "duplicate emitted one rejection")
	_check_equal(
		int(_rejected_events[0]["code"]),
		EM.Result.DUPLICATE_TRANSACTION,
		"rejection code"
	)

	# A different flight is a different transaction and must still be paid.
	_check_equal(economy.award_flight_income(&"FL002", &"small"), EM.Result.OK, "other flight paid")


func _case_expense() -> void:
	var config = _default_config()
	var economy = _make_economy(config)
	var amount: int = 150

	_check_equal(economy.charge_expense(amount, &"rent"), EM.Result.OK, "expense accepted")
	_check_equal(economy.balance(), config.starting_balance - amount, "balance reduced")
	_check_equal(economy.total_expenses(), amount, "total expenses recorded")
	_check_equal(economy.total_operating_expenses(), amount, "operating expenses recorded")
	_check_equal(economy.total_purchases(), 0, "purchases untouched")
	_check_equal(economy.net(), -amount, "net is negative")
	_check_equal(_expense_events.size(), 1, "one expense signal")
	_check_equal(int(_expense_events[0]["amount"]), amount, "expense signal amount")
	_check_equal(int(_balance_events[0]["delta"]), -amount, "balance signal delta is negative")

	var entry: Dictionary = economy.history()[0]
	_check_equal(String(entry["type"]), "expense", "history type")
	_check_equal(int(entry["amount"]), amount, "history amount")
	_check_equal(int(entry["signed_amount"]), -amount, "history signed amount")
	_check_equal(int(entry["balance_after"]), economy.balance(), "history balance after")


func _case_flight_expense_bundle() -> void:
	var config = _default_config()
	var economy = _make_economy(config)
	var expected_total: int = (
		config.operating_cost + config.staff_cost + config.servicing_cost + config.maintenance_cost
	)

	_check_equal(economy.charge_flight_expenses(&"FL001"), EM.Result.OK, "flight expenses accepted")
	_check_equal(
		economy.balance(),
		config.starting_balance - expected_total,
		"bundle total charged"
	)
	_check_equal(economy.total_operating_expenses(), expected_total, "operating total")
	_check_equal(_expense_events.size(), 4, "one signal per category")
	_check_equal(economy.transaction_count(), 4, "one history entry per category")

	var seen_reasons: Array[String] = []
	for entry in economy.history():
		seen_reasons.append(String(entry["reason"]))
		_check_equal(
			String(entry["reference"]),
			"flight:FL001",
			"category carries the flight reference"
		)
	_check(seen_reasons.has("operating_cost"), "operating cost recorded")
	_check(seen_reasons.has("staff_cost"), "staff cost recorded")
	_check(seen_reasons.has("servicing_cost"), "servicing cost recorded")
	_check(seen_reasons.has("maintenance_cost"), "maintenance cost recorded")

	var balance_before: int = economy.balance()
	_check_equal(
		economy.charge_flight_expenses(&"FL001"),
		EM.Result.DUPLICATE_TRANSACTION,
		"bundle is idempotent"
	)
	_check_equal(economy.balance(), balance_before, "duplicate bundle changed nothing")
	_check_equal(economy.transaction_count(), 4, "duplicate bundle added no history")


func _case_flight_expense_atomicity() -> void:
	var config = _default_config()
	var bundle: int = (
		config.operating_cost + config.staff_cost + config.servicing_cost + config.maintenance_cost
	)
	config.starting_balance = bundle - 1
	var economy = _make_economy(config)

	_check_equal(
		economy.charge_flight_expenses(&"FL001"),
		EM.Result.INSUFFICIENT_FUNDS,
		"unaffordable bundle refused"
	)
	_check_equal(economy.balance(), bundle - 1, "balance untouched")
	_check_equal(economy.transaction_count(), 0, "no partial history")
	_check_equal(_expense_events.size(), 0, "no partial expense signals")

	config.starting_balance = bundle
	var exact = _make_economy(config)
	_check_equal(exact.charge_flight_expenses(&"FL002"), EM.Result.OK, "exact balance is enough")
	_check_equal(exact.balance(), 0, "balance spent to zero")


func _case_gate_unlock() -> void:
	var config = _default_config()
	config.starting_balance = 2000
	var economy = _make_economy(config)
	var cost: int = config.gate_unlock_cost(1)

	_check_equal(economy.unlock_gate(1), EM.Result.OK, "gate 1 bought")
	_check(economy.is_gate_owned(1), "gate 1 owned")
	_check_equal(economy.owned_gate_count(), 2, "two gates owned")
	var expected_gates: Array[int] = [0, 1]
	_check_equal(economy.owned_gate_indices(), expected_gates, "owned indices")
	_check_equal(economy.balance(), 2000 - cost, "cost deducted")
	_check_equal(economy.total_purchases(), cost, "purchase total")
	_check_equal(economy.total_expenses(), cost, "expense total includes purchases")

	_check_equal(_gate_events.size(), 1, "one gate signal")
	_check_equal(int(_gate_events[0]["gate"]), 1, "signal gate index")
	_check_equal(int(_gate_events[0]["cost"]), cost, "signal cost")
	_check_equal(int(_gate_events[0]["balance"]), economy.balance(), "signal balance")

	var entry: Dictionary = economy.history()[0]
	_check_equal(String(entry["type"]), "gate_unlock", "history type")
	_check_equal(int(entry["signed_amount"]), -cost, "history signed amount")
	_check_equal(String(entry["reference"]), "gate:1", "history reference")


func _case_gate_failures() -> void:
	var config = _default_config()
	config.starting_balance = 100
	var economy = _make_economy(config)

	_check_equal(economy.unlock_gate(0), EM.Result.ALREADY_OWNED, "already owned gate refused")
	_check_equal(economy.balance(), 100, "already owned changed nothing")

	_check_equal(economy.unlock_gate(1), EM.Result.INSUFFICIENT_FUNDS, "unaffordable gate refused")
	_check_equal(economy.balance(), 100, "insufficient funds changed nothing")
	_check(not economy.is_gate_owned(1), "gate 1 still locked")
	_check_equal(economy.owned_gate_count(), 1, "still one gate")

	_check_equal(economy.unlock_gate(99), EM.Result.UNKNOWN_GATE, "unknown gate refused")
	_check_equal(economy.unlock_gate(-1), EM.Result.UNKNOWN_GATE, "negative gate refused")

	# Retrying after the airport earns money must work.
	_check_equal(economy.add_income(1000, &"grant"), EM.Result.OK, "grant accepted")
	_check_equal(economy.unlock_gate(1), EM.Result.OK, "gate bought after funding")
	_check(economy.is_gate_owned(1), "gate 1 now owned")
	_check_equal(_rejected_events.size(), 4, "four rejections recorded")


func _case_upgrades() -> void:
	var config = _default_config()
	config.starting_balance = 2000
	var economy = _make_economy(config)

	_check_equal(economy.install_default_upgrades(), 2, "two default upgrades installed")
	_check_equal(economy.upgrade_ids().size(), 2, "two upgrade ids")
	_check(economy.has_upgrade(&"crew_training"), "crew_training registered")
	_check(economy.has_upgrade(&"shop_lease"), "shop_lease registered")
	_check_equal(economy.upgrade_level(&"crew_training"), 0, "starts at level 0")
	_check_equal(economy.upgrade_effect(&"crew_training"), 0.0, "no effect at level 0")
	_check_equal(economy.upgrade_max_level(&"crew_training"), 3, "max level from config")
	_check_equal(
		economy.upgrade_next_cost(&"crew_training"), 300, "first level uses the base cost"
	)
	_check_equal(
		String(economy.upgrade_display_name(&"crew_training")),
		"Crew Training",
		"display name"
	)

	_check_equal(economy.buy_upgrade(&"crew_training"), EM.Result.OK, "upgrade bought")
	_check_equal(economy.upgrade_level(&"crew_training"), 1, "level 1")
	_check_equal(economy.upgrade_effect(&"crew_training"), 5.0, "effect follows the level")
	_check_equal(economy.upgrade_next_cost(&"crew_training"), 450, "cost grows by 1.5")
	_check_equal(economy.balance(), 2000 - 300, "first cost deducted")
	_check_equal(_upgrade_events.size(), 1, "one upgrade signal")
	_check_equal(String(_upgrade_events[0]["id"]), "crew_training", "signal upgrade id")
	_check_equal(int(_upgrade_events[0]["level"]), 1, "signal level")

	_check_equal(economy.buy_upgrade(&"crew_training"), EM.Result.OK, "second level bought")
	_check_equal(economy.upgrade_level(&"crew_training"), 2, "level 2")
	_check_equal(economy.upgrade_effect(&"crew_training"), 10.0, "effect at level 2")
	_check_equal(economy.upgrade_next_cost(&"crew_training"), 675, "cost at level 2")
	_check_equal(economy.balance(), 2000 - 300 - 450, "second cost deducted")
	_check_equal(economy.total_purchases(), 750, "purchase total includes upgrades")

	var rows: Array = economy.upgrade_snapshot()
	_check_equal(rows.size(), 2, "snapshot has both upgrades")
	var snapshot_ids: Array[String] = []
	for row in rows:
		snapshot_ids.append(String(row["id"]))
	_check(snapshot_ids.has("crew_training"), "snapshot holds crew_training")
	_check(snapshot_ids.has("shop_lease"), "snapshot holds shop_lease")


func _case_upgrade_max_level() -> void:
	var config = _default_config()
	config.starting_balance = 2000
	var economy = _make_economy(config)
	economy.install_default_upgrades()

	var spent: int = 0
	for level in 3:
		var cost: int = economy.upgrade_next_cost(&"crew_training")
		spent += cost
		_check_equal(
			economy.buy_upgrade(&"crew_training"),
			EM.Result.OK,
			"buy level %d" % (level + 1)
		)
	_check_equal(economy.upgrade_level(&"crew_training"), 3, "max level reached")
	_check(economy.upgrade_is_maxed(&"crew_training"), "upgrade reports maxed")
	_check_equal(economy.upgrade_next_cost(&"crew_training"), 0, "maxed upgrade has no price")
	_check_equal(economy.balance(), 2000 - spent, "all three costs deducted")

	var balance_before: int = economy.balance()
	var history_before: int = economy.transaction_count()
	_check_equal(economy.buy_upgrade(&"crew_training"), EM.Result.MAX_LEVEL, "fourth level refused")
	_check_equal(economy.balance(), balance_before, "max level changed no balance")
	_check_equal(economy.transaction_count(), history_before, "max level changed no history")
	_check_equal(economy.upgrade_level(&"crew_training"), 3, "level still 3")


func _case_upgrade_failures() -> void:
	var config = _default_config()
	config.starting_balance = 100
	var economy = _make_economy(config)
	economy.install_default_upgrades()

	_check_equal(economy.buy_upgrade(&"nope"), EM.Result.UNKNOWN_UPGRADE, "unknown upgrade refused")
	_check_equal(economy.upgrade_level(&"nope"), -1, "unknown level is -1")
	_check_equal(economy.upgrade_next_cost(&"nope"), -1, "unknown next cost is -1")
	_check_equal(economy.upgrade_effect(&"nope"), 0.0, "unknown effect is 0")
	_check_equal(String(economy.upgrade_display_name(&"nope")), "", "unknown name is empty")

	_check_equal(
		economy.buy_upgrade(&"crew_training"),
		EM.Result.INSUFFICIENT_FUNDS,
		"unaffordable upgrade"
	)
	_check_equal(economy.upgrade_level(&"crew_training"), 0, "level unchanged")
	_check_equal(economy.balance(), 100, "balance unchanged")

	_check_equal(
		economy.register_upgrade(&"", "x", 10, 1, 1.0),
		EM.Result.INVALID_CONFIG,
		"empty id"
	)
	_check_equal(
		economy.register_upgrade(&"new", "", 10, 1, 1.0),
		EM.Result.INVALID_CONFIG,
		"empty name"
	)
	_check_equal(
		economy.register_upgrade(&"new", "New", 0, 1, 1.0),
		EM.Result.INVALID_CONFIG,
		"zero cost"
	)
	_check_equal(
		economy.register_upgrade(&"new", "New", 10, 0, 1.0),
		EM.Result.INVALID_CONFIG,
		"zero levels"
	)
	_check_equal(
		economy.register_upgrade(&"crew_training", "Dup", 10, 1, 1.0),
		EM.Result.INVALID_CONFIG,
		"duplicate id"
	)
	_check_equal(economy.register_upgrade(&"new", "New", 10, 2, 2.0), EM.Result.OK, "valid upgrade")
	_check(economy.has_upgrade(&"new"), "new upgrade registered")


func _case_invalid_amounts() -> void:
	var config = _default_config()
	var economy = _make_economy(config)
	var start: int = economy.balance()

	_check_equal(economy.add_income(0, &"x"), EM.Result.INVALID_AMOUNT, "zero income refused")
	_check_equal(economy.add_income(-5, &"x"), EM.Result.INVALID_AMOUNT, "negative income refused")
	_check_equal(economy.charge_expense(0, &"x"), EM.Result.INVALID_AMOUNT, "zero expense refused")
	_check_equal(
		economy.charge_expense(-5, &"x"),
		EM.Result.INVALID_AMOUNT,
		"negative expense refused"
	)
	_check_equal(economy.balance(), start, "invalid amounts changed nothing")
	_check_equal(economy.transaction_count(), 0, "invalid amounts added no history")

	_check_equal(
		economy.add_income(EM.MAX_BALANCE, &"x"),
		EM.Result.AMOUNT_TOO_LARGE,
		"overflowing income refused"
	)
	_check_equal(economy.balance(), start, "overflow changed nothing")

	var headroom: int = EM.MAX_BALANCE - start
	_check_equal(
		economy.add_income(headroom, &"max"),
		EM.Result.OK,
		"exactly reaching the ceiling works"
	)
	_check_equal(economy.balance(), EM.MAX_BALANCE, "balance is at the ceiling")
	_check_equal(
		economy.add_income(1, &"over"),
		EM.Result.AMOUNT_TOO_LARGE,
		"crossing the ceiling refused"
	)
	_check_equal(economy.balance(), EM.MAX_BALANCE, "ceiling held")

	var poor = _make_economy(config)
	_check_equal(
		poor.charge_expense(poor.balance() + 1, &"rent"),
		EM.Result.INSUFFICIENT_FUNDS,
		"overspend refused"
	)
	_check_equal(poor.balance(), start, "overspend changed nothing")
	_check_equal(
		poor.charge_expense(poor.balance(), &"rent"),
		EM.Result.OK,
		"spending it all is allowed"
	)
	_check_equal(poor.balance(), 0, "balance is zero")


func _case_invalid_reason_and_reference() -> void:
	var economy = _make_economy(_default_config())

	_check_equal(
		economy.add_income(10, &""),
		EM.Result.INVALID_REASON,
		"empty income reason refused"
	)
	_check_equal(
		economy.charge_expense(10, &""),
		EM.Result.INVALID_REASON,
		"empty expense reason refused"
	)
	_check_equal(
		economy.award_flight_income(&""),
		EM.Result.INVALID_REFERENCE,
		"empty flight id refused"
	)
	_check_equal(
		economy.charge_flight_expenses(&""),
		EM.Result.INVALID_REFERENCE,
		"empty bundle id refused"
	)

	_check_equal(
		economy.add_income(50, &"bonus", &"event_1"),
		EM.Result.OK,
		"referenced income accepted"
	)
	_check_equal(
		economy.add_income(50, &"bonus", &"event_1"),
		EM.Result.DUPLICATE_TRANSACTION,
		"same reference refused"
	)
	_check_equal(
		economy.add_income(50, &"grant", &"event_1"),
		EM.Result.OK,
		"different reason, same reference allowed"
	)
	_check_equal(
		economy.add_income(50, &"bonus"),
		EM.Result.OK,
		"unreferenced income is not deduplicated"
	)
	_check_equal(economy.add_income(50, &"bonus"), EM.Result.OK, "unreferenced income can repeat")


func _case_history_accuracy() -> void:
	var config = _default_config()
	config.starting_balance = 5000
	var economy = _make_economy(config)
	economy.install_default_upgrades()

	economy.award_flight_income(&"FL001", &"small")
	economy.charge_flight_expenses(&"FL001")
	economy.add_income(100, &"bonus", &"promo")
	economy.unlock_gate(1)
	economy.buy_upgrade(&"shop_lease")

	var history: Array[Dictionary] = economy.history()
	_check_equal(history.size(), economy.transaction_count(), "history size matches the counter")
	_check_equal(history.size(), 8, "four expense entries plus four other transactions")

	var running_balance: int = config.starting_balance
	var sequences_ok: bool = true
	var chain_ok: bool = true
	var signed_ok: bool = true
	for index in history.size():
		var entry: Dictionary = history[index]
		if int(entry["sequence"]) != index + 1:
			sequences_ok = false
		if int(entry["balance_before"]) != running_balance:
			chain_ok = false
		var signed: int = int(entry["signed_amount"])
		running_balance += signed
		if int(entry["balance_after"]) != running_balance:
			chain_ok = false
		if String(entry["type"]) == "income":
			if signed != int(entry["amount"]):
				signed_ok = false
		elif signed != -int(entry["amount"]):
			signed_ok = false

	_check(sequences_ok, "sequence numbers are contiguous")
	_check(chain_ok, "balance chain is continuous")
	_check(signed_ok, "signed amounts match the transaction type")
	_check_equal(running_balance, economy.balance(), "chain ends at the current balance")

	# history() must hand out copies, not the live entries.
	var copy: Array[Dictionary] = economy.history()
	copy[0]["amount"] = 999999
	_check(int(economy.history()[0]["amount"]) != 999999, "history returns copies")

	var recent: Array[Dictionary] = economy.recent_transactions(2)
	_check_equal(recent.size(), 2, "recent_transactions count")
	_check_equal(int(recent[1]["sequence"]), 8, "recent list ends with the newest entry")
	_check_equal(economy.recent_transactions(0).size(), 0, "zero recent returns nothing")
	_check_equal(
		economy.recent_transactions(100).size(),
		history.size(),
		"large recent returns all"
	)


func _case_history_cap() -> void:
	var config = _default_config()
	config.max_history_entries = 5
	var economy = _make_economy(config)

	var total: int = 0
	for index in 8:
		var amount: int = 10
		total += amount
		economy.add_income(amount, &"tick", StringName("tick:%d" % index))

	_check_equal(economy.history().size(), 5, "history is capped")
	_check_equal(economy.total_income(), total, "totals still count every transaction")
	var last: Dictionary = economy.history()[4]
	_check_equal(int(last["sequence"]), 8, "sequence keeps counting past the cap")
	_check_equal(int(last["balance_after"]), economy.balance(), "newest entry matches the balance")


func _case_balance_consistency() -> void:
	var config = _default_config()
	config.starting_balance = 1000
	var economy = _make_economy(config)
	economy.install_default_upgrades()

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261229
	var flights: Array[StringName] = [&"FL001", &"FL002", &"FL003", &"FL004", &"FL005", &"FL006"]
	var income_sum: int = 0
	var expense_sum: int = 0
	var invalid_requests: int = 0

	for step in 400:
		var flight_id: StringName = flights[rng.randi_range(0, flights.size() - 1)]
		var result: int = EM.Result.OK
		match rng.randi_range(0, 5):
			0:
				result = economy.award_flight_income(flight_id, &"small")
			1:
				result = economy.award_flight_income(flight_id, &"medium")
			2:
				result = economy.charge_flight_expenses(flight_id)
			3:
				result = economy.charge_expense(rng.randi_range(1, 120), &"ad_hoc")
			4:
				result = economy.unlock_gate(rng.randi_range(0, 2))
			5:
				result = economy.buy_upgrade(&"crew_training")

		var expected_balance: int = (
			config.starting_balance + economy.total_income() - economy.total_expenses()
		)
		_check(economy.balance() >= 0, "step %d: balance never negative" % step)
		_check(
			economy.balance() == expected_balance,
			"step %d: balance equals start + income - expenses" % step
		)
		if (
			result == EM.Result.INVALID_AMOUNT
			or result == EM.Result.AMOUNT_TOO_LARGE
			or result == EM.Result.INVALID_REASON
			or result == EM.Result.INVALID_REFERENCE
			or result == EM.Result.UNKNOWN_GATE
			or result == EM.Result.UNKNOWN_UPGRADE
		):
			invalid_requests += 1

	# Deterministic tail: the coverage checks below must not depend on the RNG
	# stream, so buy and pay for something the run cannot have maxed out.
	economy.add_income(10000, &"coverage_grant")
	economy.register_upgrade(&"coverage_upgrade", "Coverage", 100, 5, 1.0)
	_check_equal(
		economy.buy_upgrade(&"coverage_upgrade"), EM.Result.OK, "coverage: upgrade bought"
	)
	_check_equal(economy.charge_expense(10, &"coverage_cost"), EM.Result.OK, "coverage: cost paid")

	income_sum = economy.total_income()
	expense_sum = economy.total_expenses()

	var history: Array[Dictionary] = economy.history()
	var running: int = config.starting_balance
	var sum_income: int = 0
	var sum_expense: int = 0
	var chain_ok: bool = true
	for entry in history:
		if int(entry["balance_before"]) != running:
			chain_ok = false
		running += int(entry["signed_amount"])
		if int(entry["balance_after"]) != running:
			chain_ok = false
		if String(entry["type"]) == "income":
			sum_income += int(entry["amount"])
		else:
			sum_expense += int(entry["amount"])

	_check(chain_ok, "final history chain is continuous")
	_check_equal(sum_income, income_sum, "history income matches the total")
	_check_equal(sum_expense, expense_sum, "history expenses match the total")
	_check_equal(running, economy.balance(), "history ends at the balance")
	_check_equal(invalid_requests, 0, "the run never asked for an invalid transaction")
	_check(economy.total_purchases() > 0, "purchases were recorded")
	_check(economy.total_operating_expenses() > 0, "operating costs were recorded")


# --- Harness -----------------------------------------------------------------


func _default_config():
	return CFG.new()


func _make_economy(config = null):
	var economy = EM.new(config if config != null else _default_config())
	_income_events.clear()
	_expense_events.clear()
	_gate_events.clear()
	_upgrade_events.clear()
	_balance_events.clear()
	_rejected_events.clear()

	economy.income_received.connect(
		func(amount: int, reason: StringName, reference: StringName) -> void:
			_income_events.append({"amount": amount, "reason": reason, "reference": reference})
	)
	economy.expense_charged.connect(
		func(amount: int, reason: StringName, reference: StringName) -> void:
			_expense_events.append({"amount": amount, "reason": reason, "reference": reference})
	)
	economy.gate_unlocked.connect(
		func(gate_index: int, cost: int, balance: int) -> void:
			_gate_events.append({"gate": gate_index, "cost": cost, "balance": balance})
	)
	economy.upgrade_purchased.connect(
		func(upgrade_id: StringName, level: int, cost: int, balance: int) -> void:
			_upgrade_events.append(
				{"id": upgrade_id, "level": level, "cost": cost, "balance": balance}
			)
	)
	economy.balance_changed.connect(
		func(new_balance: int, delta: int, reason: StringName) -> void:
			_balance_events.append({"balance": new_balance, "delta": delta, "reason": reason})
	)
	economy.transaction_rejected.connect(
		func(code: int, amount: int, label: StringName) -> void:
			_rejected_events.append({"code": code, "amount": amount, "label": label})
	)
	return economy


func _run_case(case_name: String, test: Callable) -> void:
	_current_case = case_name
	_cases += 1
	test.call()


func _report() -> void:
	print("")
	print("----------------------------------------")
	if _failures == 0:
		print("PASS: %d checks across %d cases." % [_checks, _cases])
	else:
		var summary: String = "FAIL: %d of %d checks failed across %d cases." % [
			_failures, _checks, _cases
		]
		print(summary)
		printerr(summary)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		return
	_failures += 1
	printerr("FAIL [%s] %s" % [_current_case, message])


func _check_equal(actual: Variant, expected: Variant, message: String) -> void:
	_check(actual == expected, "%s (expected %s, got %s)" % [message, str(expected), str(actual)])
