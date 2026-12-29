extends Resource
class_name RunwayState

## Read-only status of one runway, as shown on the HUD.
##
## Same rule as [GateState]: this is placeholder state for the interface layer.
## The flight simulation owns the real runway; this object only mirrors it.

enum Status {
	## Usable and idle.
	OPEN = 0,
	## An aircraft is landing or departing.
	BUSY = 1,
	## Out of service.
	CLOSED = 2,
	## Under repair.
	MAINTENANCE = 3,
}

## Runway number, matching the index used by [AirportState].
@export var runway_index: int = 0
## Player-facing name, e.g. "Runway 09/27".
@export var display_name: String = ""
## Current status.
@export var status: Status = Status.OPEN
## Flight using the runway, empty when none.
@export var active_flight_id: StringName = &""


## True when an aircraft is using the runway right now.
func is_busy() -> bool:
	return status == Status.BUSY


## True when the runway can take traffic (idle or in use).
func is_operational() -> bool:
	return status == Status.OPEN or status == Status.BUSY


## Player-facing status label.
func status_label() -> String:
	return status_to_string(status)


## Plain-data copy for the HUD and for tests.
func to_dictionary() -> Dictionary:
	return {
		"runway_index": runway_index,
		"display_name": display_name,
		"status": status,
		"status_label": status_label(),
		"active_flight_id": String(active_flight_id),
	}


static func status_to_string(value: int) -> String:
	match value:
		Status.OPEN:
			return "Open"
		Status.BUSY:
			return "Busy"
		Status.CLOSED:
			return "Closed"
		Status.MAINTENANCE:
			return "Maintenance"
		_:
			return "Unknown"


## Parses a data-file status name. Returns `-1` when unknown.
static func status_from_string(value: String) -> int:
	match value.strip_edges().to_lower():
		"open":
			return Status.OPEN
		"busy":
			return Status.BUSY
		"closed":
			return Status.CLOSED
		"maintenance":
			return Status.MAINTENANCE
		_:
			return -1
