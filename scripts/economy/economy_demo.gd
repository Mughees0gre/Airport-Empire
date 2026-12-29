extends SceneTree

## Small executable demonstration of the M3 economy module.
##
## It needs no scene, no nodes and no flight simulation: it simply drives the
## same public API that Freebuff will call from the flight manager and the HUD.
##
## Run from the project root:
## [codeblock]
## godot --headless --path . --script scripts/economy/economy_demo.gd
## [/codeblock]
##
## The output is a walkthrough: starting balance, a completed flight, a repeated
## payment that is refused, per-flight costs, a gate the airport cannot afford
## yet, a grant that fixes that, the purchase, two upgrade levels, a third level
## the airport cannot afford, and the final transaction history.

const EM = preload("res://scripts/economy/economy_manager.gd")
const CFG = preload("res://scripts/economy/economy_config.gd")


func _init() -> void:
	var config = CFG.new()
	var economy = EM.new(config)
	economy.install_default_upgrades()

	print("=== Airport Empire - M3 economy demo ===")
	print("")
	print("Starting balance .... %d credits" % economy.balance())
	print("Gates owned ......... %s" % str(economy.owned_gate_indices()))
	print(
		"Configured gates .... %d (next gate costs %d)"
		% [economy.gate_count(), economy.gate_unlock_cost(1)]
	)
	print("Upgrades available .. %s" % str(economy.upgrade_ids()))
	print("")

	print("-- A small aircraft completes its service ------------------------")
	_report("award FL001 income", economy.award_flight_income(&"FL001", &"small"), economy)
	_report("award FL001 again  ", economy.award_flight_income(&"FL001", &"small"), economy)
	print("   balance is still %d: the flight reference is paid once." % economy.balance())
	print("")

	print("-- Per-flight operating costs are charged ------------------------")
	_report("charge FL001 costs ", economy.charge_flight_expenses(&"FL001"), economy)
	print("")

	print("-- The player tries to buy gate 1 too early ----------------------")
	_report("unlock gate 1      ", economy.unlock_gate(1), economy)
	print("")

	print("-- A medium flight plus a one-off grant --------------------------")
	_report("award FL002 income ", economy.award_flight_income(&"FL002", &"medium"), economy)
	_report("charter grant      ", economy.add_income(500, &"charter_grant", &"grant_01"), economy)
	print("")

	print("-- Now the gate is affordable ------------------------------------")
	_report("unlock gate 1      ", economy.unlock_gate(1), economy)
	_report("unlock gate 1 again", economy.unlock_gate(1), economy)
	print("   gates owned: %s" % str(economy.owned_gate_indices()))
	print("")

	print("-- Upgrade framework ---------------------------------------------")
	var upgrade_id: StringName = &"crew_training"
	print("   %s: level %d, next level %d credits" % [
		economy.upgrade_display_name(upgrade_id), economy.upgrade_level(upgrade_id),
		economy.upgrade_next_cost(upgrade_id),
	])
	_report("buy crew training  ", economy.buy_upgrade(upgrade_id), economy)
	_report("shop revenue       ", economy.add_income(400, &"shop_revenue", &"shop_01"), economy)
	_report("buy crew training  ", economy.buy_upgrade(upgrade_id), economy)
	print("   %s: level %d, effect %.1f, next level %d credits" % [
		economy.upgrade_display_name(upgrade_id), economy.upgrade_level(upgrade_id),
		economy.upgrade_effect(upgrade_id), economy.upgrade_next_cost(upgrade_id),
	])
	print(
		"   third level costs %d, balance is %d"
		% [economy.upgrade_next_cost(upgrade_id), economy.balance()]
	)
	_report("buy crew training  ", economy.buy_upgrade(upgrade_id), economy)
	print("")

	print("-- Transaction history ------------------------------------------")
	print("   #  type          amount    balance   reason")
	var history: Array[Dictionary] = economy.history()
	for entry in history:
		print("   %d  %s  %d  ->  balance %d  (%s)" % [
			int(entry["sequence"]),
			String(entry["type"]),
			int(entry["signed_amount"]),
			int(entry["balance_after"]),
			String(entry["reason"]),
		])
	print("")

	print("-- Summary -------------------------------------------------------")
	print("   balance .......... %d" % economy.balance())
	print("   total income ..... %d" % economy.total_income())
	print("   operating costs .. %d" % economy.total_operating_expenses())
	print("   purchases ........ %d" % economy.total_purchases())
	print("   net .............. %d" % economy.net())
	print("   transactions ..... %d" % economy.transaction_count())
	print("   upgrades ......... %s" % str(economy.upgrade_snapshot()))
	print("")
	print("Demo complete.")
	quit(0)


func _report(label: String, code: int, economy) -> void:
	print("   %s -> %s (balance %d)" % [label, EM.result_to_string(code), economy.balance()])
