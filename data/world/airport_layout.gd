extends RefCounted

## Plain data for the sample airport: identity, gates, runways and the land
## parcels around the apron.
##
## This file holds [b]no logic[/b] and no engine objects beyond [Vector2] and
## [Vector3] coordinates. [SampleAirport] turns it into [AirportState] and
## [LandParcel] objects, and reports anything it cannot parse.
##
## Coordinates are placeholders for the visual world: the terminal sits at the
## origin, the four expansion quadrants sit around it, and prices follow the
## visual reference (5,000 / 7,500 / 10,000 / 12,000).
##
## Everything here is a sample. Freebuff's flight simulation and the future
## economy service own the real numbers; replacing this file must not require a
## code change anywhere else.


## Identity and headline numbers for the HUD.
static func airport() -> Dictionary:
	return {
		"id": "apt_main",
		"name": "International Airport",
		"balance": 24500,
		"total_income": 86300,
		"total_expenses": 61800,
		"active_flights": 3,
		"passenger_count": 1480,
		"expansion_level": 2,
	}


## Gate plates along the terminal. Four working gates plus two expansion gates.
static func gates() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	rows.append({"status": "occupied", "flight_id": "FL001", "aircraft_type": "small"})
	rows.append({"status": "occupied", "flight_id": "FL002", "aircraft_type": "medium"})
	rows.append({"status": "free", "flight_id": "", "aircraft_type": ""})
	rows.append({"status": "maintenance", "flight_id": "", "aircraft_type": ""})
	rows.append({"status": "locked", "flight_id": "", "aircraft_type": ""})
	rows.append({"status": "locked", "flight_id": "", "aircraft_type": ""})
	return rows


## Runways. One in service, one under maintenance.
static func runways() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	rows.append({"display_name": "Runway 09/27", "status": "busy", "active_flight_id": "FL003"})
	rows.append({"display_name": "Runway 18/36", "status": "maintenance", "active_flight_id": ""})
	return rows


## Land parcels: the core terminal plus six expansion parcels around it.
##
## `ownership` is `owned`, `available` or `locked`; `development` is one of the
## [enum LandParcel.DevelopmentType] names. Neighbour links must be listed on
## both sides — [method LandRegistry.validate_data] enforces that.
static func parcels() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []

	rows.append(
		{
			"id": "core_terminal",
			"display_name": "International Terminal",
			"description": "The original terminal, apron and control tower.",
			"position": Vector3(0.0, 0.0, 0.0),
			"size": Vector2(220.0, 140.0),
			"price": 0,
			"ownership": "owned",
			"development": "terminal",
			"core": true,
			"neighbours": ["nw_apron", "ne_cargo", "se_parking", "sw_commercial"],
			"min_expansion_level": 1,
			"requires": [],
		}
	)

	rows.append(
		{
			"id": "nw_apron",
			"display_name": "Northwest Apron",
			"description": "Extra hardstanding for wide-body turnarounds.",
			"position": Vector3(-260.0, 0.0, -170.0),
			"size": Vector2(160.0, 120.0),
			"price": 5000,
			"ownership": "owned",
			"development": "apron",
			"core": false,
			"neighbours": ["core_terminal", "west_fuel", "north_strip"],
			"min_expansion_level": 1,
			"requires": [],
		}
	)

	rows.append(
		{
			"id": "ne_cargo",
			"display_name": "Northeast Cargo Yard",
			"description": "Freight apron and warehousing close to the taxiway.",
			"position": Vector3(260.0, 0.0, -170.0),
			"size": Vector2(160.0, 120.0),
			"price": 7500,
			"ownership": "available",
			"development": "cargo",
			"core": false,
			"neighbours": ["core_terminal", "north_strip"],
			"min_expansion_level": 2,
			"requires": [],
		}
	)

	rows.append(
		{
			"id": "se_parking",
			"display_name": "Southeast Parking Fields",
			"description": "Multi-storey car parking and the road network.",
			"position": Vector3(260.0, 0.0, 170.0),
			"size": Vector2(160.0, 120.0),
			"price": 10000,
			"ownership": "locked",
			"development": "parking",
			"core": false,
			"neighbours": ["core_terminal", "sw_commercial"],
			"min_expansion_level": 3,
			"requires": [],
		}
	)

	rows.append(
		{
			"id": "sw_commercial",
			"display_name": "Southwest Commercial Plots",
			"description": "Retail, hotel and office plots along the approach road.",
			"position": Vector3(-260.0, 0.0, 170.0),
			"size": Vector2(160.0, 120.0),
			"price": 12000,
			"ownership": "locked",
			"development": "commercial",
			"core": false,
			"neighbours": ["core_terminal", "se_parking", "west_fuel"],
			"min_expansion_level": 4,
			"requires": [],
		}
	)

	rows.append(
		{
			"id": "west_fuel",
			"display_name": "West Fuel Depot",
			"description": "Fuel farm and bowser access behind the apron.",
			"position": Vector3(-520.0, 0.0, 0.0),
			"size": Vector2(120.0, 90.0),
			"price": 3200,
			"ownership": "available",
			"development": "fuel_depot",
			"core": false,
			"neighbours": ["nw_apron", "sw_commercial"],
			"min_expansion_level": 2,
			"requires": [],
		}
	)

	rows.append(
		{
			"id": "north_strip",
			"display_name": "North Runway Extension",
			"description": "Extends the northern runway for long-haul departures.",
			"position": Vector3(0.0, 0.0, -360.0),
			"size": Vector2(300.0, 80.0),
			"price": 15000,
			"ownership": "available",
			"development": "runway_extension",
			"core": false,
			"neighbours": ["nw_apron", "ne_cargo"],
			"min_expansion_level": 3,
			"requires": ["ne_cargo"],
		}
	)

	return rows
