extends RefCounted

## Plain data for the sample airport: identity, gates, runways and the land
## parcels around the apron.
##
## This file holds [b]no logic[/b] and no engine objects beyond [Vector2] and
## [Vector3] coordinates. [SampleAirport] turns it into [AirportState] and
## [LandParcel] objects, and reports anything it cannot parse.
##
## [b]World axes[/b] (all agents): 1 unit = 1 metre, terminal near the origin,
## airside is +Z, landside is -Z, and the runway runs along X at about z = +92.
##
## The core parcel therefore has to contain the terminal, the apron and the
## runway: it spans z from -150 to +150, while the landside expansion parcels
## start at z = -230, well clear of the runway. The remaining parcels sit west,
## east and north of the core; no two footprints overlap.
##
## Coordinates are placeholders for the visual world and prices follow the
## visual reference (5,000 / 7,500 / 10,000 / 12,000), all still to be balanced.##
## [b]PLACEHOLDER VALUES.[/b] Every money figure in this file - the balance, the
## income and expense totals, and every parcel price - is an invented number for
## the first balancing pass. The economy service is a later stage and will own
## the real values; nothing here is a design decision.

##
## Everything here is a sample. Freebuff's flight simulation and the future
## economy service own the real numbers; replacing this file must not require a
## code change anywhere else.


##
## `balance`, `total_income` and `total_expenses` are PLACEHOLDER values chosen
## to look plausible on screen; they are not a balance sheet.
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
		# Seats in the finished terminal section. PLACEHOLDER, like every other
		# number here: TerminalCapacity reads it as the base before any terminal
		# section from the build catalogue is added.
		"terminal_capacity": 500,
	}


## Gate plates along the terminal.
##
## The first airport is the hero slice: a finished terminal section with two
## aircraft stands, so exactly two gates are working (both occupied by the two
## aircraft of the slice) and every later gate is locked until the airport is
## expanded. `working` here means "not locked".
static func gates() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	rows.append({"status": "occupied", "flight_id": "FL001", "aircraft_type": "small"})
	rows.append({"status": "occupied", "flight_id": "FL002", "aircraft_type": "medium"})
	rows.append({"status": "locked", "flight_id": "", "aircraft_type": ""})
	rows.append({"status": "locked", "flight_id": "", "aircraft_type": ""})
	rows.append({"status": "locked", "flight_id": "", "aircraft_type": ""})
	rows.append({"status": "locked", "flight_id": "", "aircraft_type": ""})
	return rows


## Runways. One in service, one under maintenance.
static func runways() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	rows.append({"display_name": "Runway 09/27", "status": "busy", "active_flight_id": "FL003"})
	rows.append({"display_name": "Runway 18/36", "status": "maintenance", "active_flight_id": ""})
	return rows


## Fixed structures inside the core parcel, as placeholder footprints.
##
## Arena 2 owns the meshes; this is the data the world containment test and the
## camera framing need. `kind` is `terminal`, `apron` or `runway`.
static func landmarks() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	rows.append(
		{
			"id": "terminal",
			"kind": "terminal",
			"display_name": "Terminal section",
			"position": Vector3(0.0, 0.0, -25.0),
			"size": Vector2(240.0, 80.0),
		}
	)
	rows.append(
		{
			"id": "apron",
			"kind": "apron",
			"display_name": "Apron and two stands",
			"position": Vector3(0.0, 0.0, 43.0),
			"size": Vector2(320.0, 46.0),
		}
	)
	rows.append(
		{
			"id": "runway_09_27",
			"kind": "runway",
			"display_name": "Runway 09/27",
			"position": Vector3(0.0, 0.0, 92.0),
			"size": Vector2(620.0, 44.0),
		}
	)
	return rows


## Land parcels: the core terminal plus six expansion parcels around it.
##
## `ownership` is `owned`, `available` or `locked`; `development` is one of the
## [enum LandParcel.DevelopmentType] names. Neighbour links must be listed on
## both sides — [method LandRegistry.validate_data] enforces that.
##
## Every `price` is a PLACEHOLDER: 5,000 / 7,500 / 10,000 / 12,000 follow the
## visual reference, and the 15,000 runway strip and 3,200 fuel depot are made
## up to give the demo a range of prices. None of them has been balanced.
static func parcels() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []

	rows.append(
		{
			"id": "core_terminal",
			"display_name": "International Terminal",
			"description": "Terminal, apron with two stands and the runway.",
			"position": Vector3(0.0, 0.0, 0.0),
			"size": Vector2(700.0, 300.0),
			"price": 0,
			"ownership": "owned",
			"development": "terminal",
			"core": true,
			"neighbours": ["nw_apron", "ne_cargo", "se_parking", "sw_commercial", "north_strip"],
			"min_expansion_level": 1,
			"requires": [],
		}
	)

	rows.append(
		{
			"id": "nw_apron",
			"display_name": "Northwest Apron",
			"description": "Extra hardstanding for wide-body turnarounds.",
			"position": Vector3(-620.0, 0.0, 60.0),
			"size": Vector2(240.0, 180.0),
			"price": 5000,
			"ownership": "owned",
			"development": "apron",
			"core": false,
			"neighbours": ["core_terminal", "west_fuel"],
			"min_expansion_level": 1,
			"requires": [],
		}
	)

	rows.append(
		{
			"id": "ne_cargo",
			"display_name": "Northeast Cargo Yard",
			"description": "Freight apron and warehousing close to the taxiway.",
			"position": Vector3(620.0, 0.0, 60.0),
			"size": Vector2(240.0, 180.0),
			"price": 7500,
			"ownership": "available",
			"development": "cargo",
			"core": false,
			"neighbours": ["core_terminal"],
			"min_expansion_level": 2,
			"requires": [],
		}
	)

	rows.append(
		{
			"id": "se_parking",
			"display_name": "Southeast Parking Fields",
			"description": "Multi-storey car parking and the road network.",
			"position": Vector3(200.0, 0.0, -330.0),
			"size": Vector2(300.0, 200.0),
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
			"position": Vector3(-200.0, 0.0, -330.0),
			"size": Vector2(300.0, 200.0),
			"price": 12000,
			"ownership": "locked",
			"development": "commercial",
			"core": false,
			"neighbours": ["core_terminal", "se_parking"],
			"min_expansion_level": 4,
			"requires": [],
		}
	)

	rows.append(
		{
			"id": "west_fuel",
			"display_name": "West Fuel Depot",
			"description": "Fuel farm and bowser access behind the apron.",
			"position": Vector3(-620.0, 0.0, -200.0),
			"size": Vector2(240.0, 180.0),
			"price": 3200,
			"ownership": "available",
			"development": "fuel_depot",
			"core": false,
			"neighbours": ["nw_apron"],
			"min_expansion_level": 2,
			"requires": [],
		}
	)

	rows.append(
		{
			"id": "north_strip",
			"display_name": "North Runway Extension",
			"description": "Extends the northern runway for long-haul departures.",
			"position": Vector3(0.0, 0.0, 340.0),
			"size": Vector2(700.0, 160.0),
			"price": 15000,
			"ownership": "available",
			"development": "runway_extension",
			"core": false,
			"neighbours": ["core_terminal"],
			"min_expansion_level": 3,
			"requires": ["ne_cargo"],
		}
	)

	return rows


## What owning a parcel unlocks: building areas and gate numbers.
##
## One rule per parcel. `gates` are the gate indices the parcel makes available
## (each index may appear once, across all rules) and `areas` are the building
## rectangles the parcel opens up. An area must lie fully inside its own parcel -
## [method ExpansionRules.validate] checks that with
## [method LandParcel.contains_point] - and `kind` is one of the area kinds in
## [constant ExpansionRules.AREA_KINDS].
##
## The first airport owns the core terminal and the northwest apron, so exactly
## gates 0 and 1 are unlocked at the start and gates 2-5 stay locked until the
## cargo yard and the northern strip are bought. Prices are not involved here:
## unlocking is ownership, spending belongs to the economy service.
##
## [b]PLACEHOLDER VALUES.[/b] The footprints are invented to fit the sample
## parcels, not surveyed; the catalogue in `data/world/build_catalogue.gd`
## prices what gets built in these areas.
static func expansion() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	rows.append(
		{
			"id": "core_stands",
			"parcel": "core_terminal",
			"gates": [0, 1],
			"areas": [
				{
					"id": "terminal_hall_area",
					"kind": "terminal",
					"label": "Terminal hall",
					"position": Vector3(0.0, 0.0, -25.0),
					"size": Vector2(240.0, 80.0),
				},
				{
					"id": "apron_stands_area",
					"kind": "gate",
					"label": "Apron stands",
					"position": Vector3(0.0, 0.0, 43.0),
					"size": Vector2(320.0, 46.0),
				},
				{
					"id": "runway_strip_area",
					"kind": "runway",
					"label": "Runway 09/27 strip",
					"position": Vector3(0.0, 0.0, 92.0),
					"size": Vector2(620.0, 44.0),
				},
			],
		}
	)
	rows.append(
		{
			"id": "nw_apron_hardstanding",
			"parcel": "nw_apron",
			"gates": [],
			"areas": [
				{
					"id": "nw_hardstanding_area",
					"kind": "support",
					"label": "Wide-body hardstanding",
					"position": Vector3(-620.0, 0.0, 40.0),
					"size": Vector2(200.0, 120.0),
				},
				{
					"id": "nw_taxiway_area",
					"kind": "taxiway",
					"label": "Northwest taxiway link",
					"position": Vector3(-620.0, 0.0, 130.0),
					"size": Vector2(200.0, 20.0),
				},
			],
		}
	)
	rows.append(
		{
			"id": "ne_cargo_apron",
			"parcel": "ne_cargo",
			"gates": [2, 3],
			"areas": [
				{
					"id": "cargo_taxiway_area",
					"kind": "taxiway",
					"label": "Cargo taxiway",
					"position": Vector3(620.0, 0.0, -15.0),
					"size": Vector2(200.0, 20.0),
				},
				{
					"id": "cargo_stands_area",
					"kind": "gate",
					"label": "Cargo stands",
					"position": Vector3(620.0, 0.0, 30.0),
					"size": Vector2(200.0, 50.0),
				},
				{
					"id": "cargo_terminal_area",
					"kind": "terminal",
					"label": "Cargo terminal section",
					"position": Vector3(620.0, 0.0, 110.0),
					"size": Vector2(200.0, 60.0),
				},
			],
		}
	)
	rows.append(
		{
			"id": "north_strip_stands",
			"parcel": "north_strip",
			"gates": [4, 5],
			"areas": [
				{
					"id": "north_taxiway_area",
					"kind": "taxiway",
					"label": "Northern taxiway",
					"position": Vector3(0.0, 0.0, 280.0),
					"size": Vector2(400.0, 20.0),
				},
				{
					"id": "north_stands_area",
					"kind": "gate",
					"label": "Remote stands",
					"position": Vector3(0.0, 0.0, 320.0),
					"size": Vector2(300.0, 50.0),
				},
			],
		}
	)
	rows.append(
		{
			"id": "west_fuel_road",
			"parcel": "west_fuel",
			"gates": [],
			"areas": [
				{
					"id": "fuel_road_area",
					"kind": "taxiway",
					"label": "Fuel farm access road",
					"position": Vector3(-620.0, 0.0, -140.0),
					"size": Vector2(200.0, 20.0),
				},
			],
		}
	)
	rows.append(
		{
			"id": "se_parking_deck",
			"parcel": "se_parking",
			"gates": [],
			"areas": [
				{
					"id": "parking_deck_area",
					"kind": "parking",
					"label": "Parking deck",
					"position": Vector3(200.0, 0.0, -330.0),
					"size": Vector2(280.0, 180.0),
				},
			],
		}
	)
	rows.append(
		{
			"id": "sw_commercial_plots",
			"parcel": "sw_commercial",
			"gates": [],
			"areas": [
				{
					"id": "commercial_plots_area",
					"kind": "commercial",
					"label": "Commercial plots",
					"position": Vector3(-200.0, 0.0, -330.0),
					"size": Vector2(280.0, 180.0),
				},
			],
		}
	)
	return rows
