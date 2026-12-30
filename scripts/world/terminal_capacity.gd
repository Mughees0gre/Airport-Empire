extends RefCounted
class_name TerminalCapacity

## How many people the terminal can hold, and how many it has to hold.
##
## Capacity is the base seat count of the finished terminal section (a
## placeholder read from `data/world/airport_layout.gd`) plus the seats every
## built terminal section from [BuildCatalogue] adds. Demand is what the
## [FlightSchedule] puts on the ground: every flight brings its passengers into
## the terminal for the whole `arrival` .. `departure` window.
##
## Data only: nothing here builds, charges or moves anyone. It answers the
## question a HUD or a build mode asks - "am I over capacity, and what would one
## more section buy me" - from the numbers the other data modules already hold.
##
## Every number this class touches is a **placeholder**.

const LayoutScript = preload("res://data/world/airport_layout.gd")
const CatalogueScript = preload("res://scripts/world/build_catalogue.gd")

## Seats in the finished terminal section, before any built sections.
var base_seats: int = 0


## Capacity for the sample airport, with the base from the layout data.
static func build_sample() -> Variant:
	var capacity: Variant = TerminalCapacity.new()
	capacity.base_seats = int(LayoutScript.airport().get("terminal_capacity", 0))
	return capacity


## Total seats: base plus every built terminal section in [param built_items].
##
## [param catalogue] is a [BuildCatalogue]; without one only the base counts, so
## the call still works while the catalogue is not loaded yet.
func capacity_for(built_items: Array, catalogue: Variant = null) -> int:
	return maxi(base_seats, 0) + section_seats(built_items, catalogue)


## Seats added by the built items alone (no base), ignoring anything that is not
## a terminal section.
func section_seats(built_items: Array, catalogue: Variant = null) -> int:
	if catalogue == null or not (catalogue is Object):
		return 0
	var seats: int = 0
	for item_id in built_items:
		seats += int(catalogue.seats_of(item_id))
	return seats


## Passengers the schedule puts in the terminal at [param minute].
func demand_at(schedule: Variant, minute: int) -> int:
	if schedule == null or not (schedule is Object):
		return 0
	return int(schedule.passengers_on_ground(minute))


## The busiest minute of the day and its load, as
## `{minute: int, passengers: int}`; `{minute: -1, passengers: 0}` without a
## schedule.
func peak_demand(schedule: Variant) -> Dictionary:
	if schedule == null or not (schedule is Object):
		return {"minute": -1, "passengers": 0}
	return schedule.peak_load()


## True when the busiest minute needs more seats than [param built_items]
## provide.
func is_over_capacity(
	schedule: Variant, built_items: Array, catalogue: Variant = null
) -> bool:
	return peak_demand(schedule)["passengers"] > capacity_for(built_items, catalogue)


## Seats left at the busiest minute; negative means the terminal is over capacity
## by that many people.
func spare_seats(schedule: Variant, built_items: Array, catalogue: Variant = null) -> int:
	return capacity_for(built_items, catalogue) - int(peak_demand(schedule)["passengers"])


## Peak demand divided by capacity, `0.0` when there is no capacity at all. A
## value above `1.0` means over capacity.
func occupancy_ratio(
	schedule: Variant, built_items: Array, catalogue: Variant = null
) -> float:
	var capacity: int = capacity_for(built_items, catalogue)
	if capacity <= 0:
		return 0.0
	return float(peak_demand(schedule)["passengers"]) / float(capacity)


## Checks the capacity data. With [param catalogue] every terminal section must
## carry seats. Returns an empty list when coherent.
func validate(catalogue: Variant = null) -> Array[String]:
	var problems: Array[String] = []
	if base_seats < 0:
		problems.append("terminal: base seats must be zero or more")
	if catalogue == null or not (catalogue is Object):
		return problems
	for item in catalogue.items_of_kind("terminal_section"):
		if int(item["seats"]) <= 0:
			problems.append("item %s: terminal section without seats" % String(item["id"]))
	return problems
