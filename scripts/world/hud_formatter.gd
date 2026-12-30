extends RefCounted
class_name HudFormatter

## Read-only formatting for the numbers and counts the HUD shows.
##
## Every function here takes the live objects, reads them through their public
## getters and returns plain [String] values or [Dictionary] rows. Nothing is
## stored, nothing is written and no state changes: the HUD can call these every
## frame, and a test can call them without side effects.
##
## Two layers:
## - primitive formatters ([method format_number], [method format_money],
##   [method format_signed_number], [method format_count]) for individual cells;
## - row builders ([method money_values], [method gate_values],
##   [method flight_values], [method parcel_values]) returning everything one
##   panel needs, already formatted.
##
## [b]Every money figure is a placeholder[/b] - these functions only format what
## the sample data holds; the economy service owns the real numbers.

## Groups whole numbers with commas: `24500` becomes `"24,500"`.
static func format_number(value: int) -> String:
	var text: String = str(value)
	var negative: bool = text.begins_with("-")
	var digits: String = text.substr(1) if negative else text
	var grouped: String = ""
	var counted: int = 0
	for index in range(digits.length() - 1, -1, -1):
		grouped = digits[index] + grouped
		counted += 1
		if counted % 3 == 0 and index > 0:
			grouped = "," + grouped
	if negative:
		return "-" + grouped
	return grouped


## Whole credits with thousands separators, no unit: `24500` becomes `"24,500"`.
static func format_money(amount: int) -> String:
	return format_number(amount)


## Signed number for a change or a balance: `"+1,200"`, `"-800"`, `"0"`.
static func format_signed_number(value: int) -> String:
	if value > 0:
		return "+" + format_number(value)
	return format_number(value)


## `"1 gate"`, `"0 gates"`, `"3 flights"`. [param plural] defaults to
## [param singular] plus an `s`.
static func format_count(value: int, singular: String, plural: String = "") -> String:
	var word: String = plural if not plural.is_empty() else singular + "s"
	if value == 1:
		word = singular
	return "%s %s" % [format_number(value), word]


## Money row: balance, lifetime totals and the net result, all formatted.
##
## Reads [member AirportState.balance], [member AirportState.total_income],
## [member AirportState.total_expenses] and
## [method AirportState.net_income].
static func money_values(state: Variant) -> Dictionary:
	var balance: int = int(state.balance)
	var income: int = int(state.total_income)
	var expenses: int = int(state.total_expenses)
	var net: int = int(state.net_income())
	return {
		"balance": format_money(balance),
		"balance_label": "%s credits" % format_money(balance),
		"total_income": format_money(income),
		"total_income_label": "%s earned" % format_money(income),
		"total_expenses": format_money(expenses),
		"total_expenses_label": "%s spent" % format_money(expenses),
		"net": format_signed_number(net),
		"net_is_negative": net < 0,
	}


## Gate row: counts plus two ready-made labels.
##
## Reads [method AirportState.gate_summary].
static func gate_values(state: Variant) -> Dictionary:
	var summary: Dictionary = state.gate_summary()
	var total: int = int(summary["total"])
	var working: int = int(summary["working"])
	var free: int = int(summary["free"])
	var occupied: int = int(summary["occupied"])
	var locked: int = int(summary["locked"])
	return {
		"total": str(total),
		"working": str(working),
		"free": str(free),
		"occupied": str(occupied),
		"locked": str(locked),
		"label": "%d of %d gates working" % [working, total],
		"detail_label": "%d free, %d occupied, %d locked" % [free, occupied, locked],
	}


## Flight row: how many aircraft are being handled and how many people wait.
##
## Reads [member AirportState.active_flights] and
## [member AirportState.passenger_count].
static func flight_values(state: Variant) -> Dictionary:
	var active: int = int(state.active_flights)
	var passengers: int = int(state.passenger_count)
	return {
		"active": str(active),
		"active_label": "%s active" % format_count(active, "flight"),
		"passengers": format_number(passengers),
		"passenger_label": format_count(passengers, "passenger"),
	}


## Parcel row: how much land is owned, on offer and locked, plus the level.
##
## `owned + available + locked` always equals `total`: the three counts are
## disjoint. Do not read `locked` as `LandRegistry.locked_count()` - that counts
## everything not owned, on offer included.
##
## Reads [method LandRegistry.summary].
static func parcel_values(registry: Variant) -> Dictionary:
	var summary: Dictionary = registry.summary()
	var parcels: int = int(summary["parcels"])
	var owned: int = int(summary["owned"])
	var available: int = int(summary["available"])
	# LandRegistry.locked_ids() means "not owned yet" (available + locked), which
	# would double-count here. The row wants the three disjoint buckets, so the
	# strict count is what is left after owned and available.
	var locked: int = maxi(0, parcels - owned - available)
	var level: int = int(summary["expansion_level"])
	var price: int = int(summary["available_price_total"])
	return {
		"total": str(parcels),
		"owned": str(owned),
		"available": str(available),
		"locked": str(locked),
		"level": str(level),
		"level_label": "Expansion level %d" % level,
		"owned_label": "%d of %d parcels owned" % [owned, parcels],
		"available_value": format_money(price),
		"available_value_label": "%s credits of land on offer" % format_money(price),
	}
