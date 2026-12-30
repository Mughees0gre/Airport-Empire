extends RefCounted

## Plain data for a day of flights: when each aircraft arrives, what it is, which
## gate it is assigned to and when it leaves.
##
## Times are **minutes after midnight**, so 07:00 is 420 and 23:59 is 1439. A
## flight's gate is the index from `airport_layout.gates()`: the first two
## flights use gates 0 and 1 (the two working gates of the hero slice, and the
## flights already standing there), later flights are assigned to gates 2-5, which
## stay locked until the airport is expanded. That is deliberate: the schedule is
## not filtered by what is unlocked - the interface asks
## [method FlightSchedule.flights_at_gates] with the gates it currently has, and
## [method FlightSchedule.validate] only checks the data itself.
##
## [b]PLACEHOLDER VALUES.[/b] Every flight, airline, time and gate here is
## invented to give the demo a day's traffic. Freebuff's simulation will own the
## real schedule, and the economy service will own money.

## One day of flights, in arrival order.
##
## `aircraft` is one of `small`, `medium` or `wide` (see
## [constant FlightSchedule.AIRCRAFT_TYPES]); `arrival` and `departure` are
## minutes after midnight and `departure` must be later than `arrival`.
## `passengers` is how many people that flight brings into the terminal - a
## PLACEHOLDER count, not a booking system.
static func flights() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	rows.append(
		{
			"flight_id": "FL001",
			"airline": "Northwind Air",
			"aircraft": "small",
			"arrival": 420,
			"departure": 495,
			"gate": 0,
			"passengers": 140,
		}
	)
	rows.append(
		{
			"flight_id": "FL002",
			"airline": "Skyline Express",
			"aircraft": "medium",
			"arrival": 470,
			"departure": 560,
			"gate": 1,
			"passengers": 220,
		}
	)
	rows.append(
		{
			"flight_id": "FL003",
			"airline": "Coastal Air",
			"aircraft": "medium",
			"arrival": 540,
			"departure": 620,
			"gate": 2,
			"passengers": 180,
		}
	)
	rows.append(
		{
			"flight_id": "FL004",
			"airline": "Northwind Air",
			"aircraft": "small",
			"arrival": 610,
			"departure": 680,
			"gate": 0,
			"passengers": 120,
		}
	)
	rows.append(
		{
			"flight_id": "FL005",
			"airline": "Azure Airways",
			"aircraft": "wide",
			"arrival": 700,
			"departure": 800,
			"gate": 3,
			"passengers": 340,
		}
	)
	rows.append(
		{
			"flight_id": "FL006",
			"airline": "Skyline Express",
			"aircraft": "small",
			"arrival": 780,
			"departure": 845,
			"gate": 4,
			"passengers": 90,
		}
	)
	rows.append(
		{
			"flight_id": "FL007",
			"airline": "Coastal Air",
			"aircraft": "medium",
			"arrival": 860,
			"departure": 950,
			"gate": 5,
			"passengers": 200,
		}
	)
	rows.append(
		{
			"flight_id": "FL008",
			"airline": "Azure Airways",
			"aircraft": "wide",
			"arrival": 930,
			"departure": 1030,
			"gate": 3,
			"passengers": 320,
		}
	)
	return rows
