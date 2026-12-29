extends RefCounted
class_name PlaceholderEconomy

## Stand-in for the economy service, used by the demo and by the tests only.
##
## [b]This is not a second coin system.[/b] It has no balance, no history and no
## prices of its own: it reads the balance already mirrored on [AirportState],
## decides, and then writes the new totals back through
## [method AirportState.set_financials] — exactly the call the real economy
## service will make. Nothing in the world layer stores money.
##
## The real service will validate against the authoritative ledger, may decide
## on its own bookkeeping (purchases as a capital expense, for example) and is
## the only writer of [member AirportState.balance]. Replace this object by
## injecting `economy.validator()` equivalent — see `docs/WORLD_DATA_API.md`.

const LandRegistryScript = preload("res://scripts/world/land_registry.gd")

## The airport mirror this stand-in reads and updates.
var state: Variant
## Every approved purchase, for the demo printout and for tests.
var purchase_log: Array[Dictionary] = []


func _init(p_state: Variant = null) -> void:
	state = p_state


## The [Callable] to hand to [method LandRegistry.set_economy_validator].
func validator() -> Callable:
	return Callable(self, "validate_purchase")


## Validator implementation: `(parcel_id, price) -> Dictionary`.
func validate_purchase(parcel_id: StringName, price: int) -> Dictionary:
	if state == null:
		return _verdict(
			false, LandRegistryScript.PurchaseResult.NO_ECONOMY_SERVICE, "No airport state."
		)
	if price < 0:
		return _verdict(
			false, LandRegistryScript.PurchaseResult.INVALID_REQUEST, "Negative price."
		)

	var balance: int = int(state.balance)
	if price > balance:
		return _verdict(
			false,
			LandRegistryScript.PurchaseResult.INSUFFICIENT_FUNDS,
			"Needs %d credits, %d available." % [price, balance]
		)

	state.set_financials(balance - price, int(state.total_income), int(state.total_expenses) + price)
	purchase_log.append(
		{
			"parcel_id": String(parcel_id),
			"price": price,
			"balance_after": balance - price,
		}
	)
	return _verdict(
		true,
		LandRegistryScript.PurchaseResult.OK,
		"Paid %d credits." % price,
		balance - price
	)


func _verdict(
	approved: bool, code: int, message: String, balance_after: int = -1
) -> Dictionary:
	return {
		"approved": approved,
		"code": code,
		"message": message,
		"balance_after": balance_after,
	}
