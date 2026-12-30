extends RefCounted

## Plain data for the build catalogue: what the player can build on the areas
## that owned parcels unlock.
##
## Three kinds only, matching the first milestone: `gate` (an aircraft stand),
## `taxiway` (a link or extension) and `terminal_section` (a hall that adds
## passenger seats). Nothing here builds anything: this is the price list and the
## requirement list a future build mode reads, and it holds no engine objects
## beyond [Vector2]/[Vector3]-free plain values.
##
## Requirements are expressed as data: `min_expansion_level`, the parcels that
## must already be owned (`requires`), and the kind of area the item needs
## (`area_kind`, see [constant ExpansionRules.AREA_KINDS]). Whether the player can
## afford it is not this file's business - the economy service owns money.
##
## [b]PLACEHOLDER VALUES.[/b] Every `price` and every `seats` figure is invented.
## The prices follow the visual reference (5,000 / 7,500 / 10,000 / 12,000) with
## two made-up ones (3,200 / 15,000) to give the demo range; none of it is
## balanced, and the economy service will own the real numbers.

## The catalogue, as a list of entries.
##
## `kind` is `gate`, `taxiway` or `terminal_section`; `area_kind` is the kind of
## unlocked area the item is built in (`gate`, `taxiway` or `terminal`);
## `seats` only applies to terminal sections and is 0 elsewhere.
static func items() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	rows.append(
		{
			"id": "gate_stand_small",
			"display_name": "Small gate stand",
			"description": "One narrow-body stand with a walk-out gate.",
			"kind": "gate",
			"price": 5000,
			"min_expansion_level": 1,
			"requires": [],
			"area_kind": "gate",
			"seats": 0,
		}
	)
	rows.append(
		{
			"id": "gate_stand_wide",
			"display_name": "Wide-body gate stand",
			"description": "A stand with a jet bridge for long-haul aircraft.",
			"kind": "gate",
			"price": 7500,
			"min_expansion_level": 3,
			"requires": ["ne_cargo"],
			"area_kind": "gate",
			"seats": 0,
		}
	)
	rows.append(
		{
			"id": "taxiway_link",
			"display_name": "Taxiway link",
			"description": "Connects the northwest hardstanding to the apron.",
			"kind": "taxiway",
			"price": 3200,
			"min_expansion_level": 2,
			"requires": ["nw_apron"],
			"area_kind": "taxiway",
			"seats": 0,
		}
	)
	rows.append(
		{
			"id": "taxiway_extension",
			"display_name": "Northern taxiway extension",
			"description": "Takes the northern taxiway out to the remote stands.",
			"kind": "taxiway",
			"price": 10000,
			"min_expansion_level": 3,
			"requires": ["north_strip"],
			"area_kind": "taxiway",
			"seats": 0,
		}
	)
	rows.append(
		{
			"id": "terminal_section_basic",
			"display_name": "Terminal section",
			"description": "A glass hall with check-in, security and arrivals.",
			"kind": "terminal_section",
			"price": 12000,
			"min_expansion_level": 1,
			"requires": ["core_terminal"],
			"area_kind": "terminal",
			"seats": 450,
		}
	)
	rows.append(
		{
			"id": "terminal_section_cargo",
			"display_name": "Cargo terminal section",
			"description": "Freight handling and a customs hall for the cargo yard.",
			"kind": "terminal_section",
			"price": 15000,
			"min_expansion_level": 3,
			"requires": ["ne_cargo"],
			"area_kind": "terminal",
			"seats": 300,
		}
	)
	return rows
