extends Resource
class_name GateState

## Read-only status of one airport gate, as shown on the HUD.
##
## Placeholder data for the interface layer: when the M2 flight simulation is
## running it is the authority and pushes changes through
## [method AirportState.set_gate_status]; nothing in this class simulates a
## flight or counts a gate down.

enum Status {
	## No aircraft, not assigned.
	FREE = 0,
	## An aircraft is at the gate.
	OCCUPIED = 1,
	## Held for an inbound aircraft.
	RESERVED = 2,
	## Temporarily unusable.
	MAINTENANCE = 3,
	## Not built / not bought yet.
	LOCKED = 4,
}

## Gate number, matching the index used by [AirportState] and the simulation.
@export var gate_index: int = 0
## Current status.
@export var status: Status = Status.LOCKED
## Flight currently at the gate, empty when none.
@export var flight_id: StringName = &""
## Aircraft type of that flight, for the icon on the gate plate.
@export var aircraft_type: StringName = &""


## True when an aircraft is at the gate.
func is_occupied() -> bool:
	return status == Status.OCCUPIED


## True when nothing is using the gate and it is not blocked.
func is_free() -> bool:
	return status == Status.FREE


## True when the gate is not built or not bought yet.
func is_locked() -> bool:
	return status == Status.LOCKED


## True when the gate can physically take an aircraft.
func is_usable() -> bool:
	return status != Status.LOCKED and status != Status.MAINTENANCE


## Player-facing status label.
func status_label() -> String:
	return status_to_string(status)


## Plain-data copy for the HUD and for tests.
func to_dictionary() -> Dictionary:
	return {
		"gate_index": gate_index,
		"status": status,
		"status_label": status_label(),
		"flight_id": String(flight_id),
		"aircraft_type": String(aircraft_type),
	}


static func status_to_string(value: int) -> String:
	match value:
		Status.FREE:
			return "Free"
		Status.OCCUPIED:
			return "Occupied"
		Status.RESERVED:
			return "Reserved"
		Status.MAINTENANCE:
			return "Maintenance"
		Status.LOCKED:
			return "Locked"
		_:
			return "Unknown"


## Parses a data-file status name. Returns `-1` when unknown.
static func status_from_string(value: String) -> int:
	match value.strip_edges().to_lower():
		"free":
			return Status.FREE
		"occupied":
			return Status.OCCUPIED
		"reserved":
			return Status.RESERVED
		"maintenance":
			return Status.MAINTENANCE
		"locked":
			return Status.LOCKED
		_:
			return -1
