extends Node3D
class_name AirportFlightManager

## M2 flight manager for the new AirportM2 scene.
##
## It owns the flights and their states, asks the ReservationManager for gates
## and the runway, and tells each Aircraft which path to follow. It does not
## change M1 scripts or the M1 scene.
##
## Rules (from docs/M2_ARCHITECTURE.md):
## - Two gates: index 0 at (18, 0.7, 12), index 1 at (-18, 0.7, 12).
## - One shared runway, held for landing + runway exit, and for taxi out +
##   takeoff. The runway is free while a plane sits at a gate.
## - Waiting runway requests are served in first-come order.
## - The gate is released at the end of TaxiOut, when the plane is on the runway.
## - The runway is released at the end of Takeoff.
## - DEPARTED is set only when Takeoff ends.

enum State {
	REQUESTED,
	GATE_ASSIGNED,
	LANDING,
	TAXIING,
	AT_GATE,
	TURNAROUND,
	READY_TO_DEPART,
	DEPARTED,
}

## Internal visual path step. It is not a flight state.
enum Step {
	NONE,
	LANDING,
	RUNWAY_EXIT,
	TAXI_IN,
	TAXI_OUT,
	TAKEOFF,
}

const GATE_COUNT: int = 2
const SPEED: float = 10.0
const DEFAULT_TURNAROUND_SECONDS: float = 5.0
const SPAWN_POSITION: Vector3 = Vector3(0, 8, -45)
const GATE_POSITIONS: Array[Vector3] = [Vector3(18, 0.7, 12), Vector3(-18, 0.7, 12)]
## Distance between waiting aircraft in the arrival queue.
## The front slot is SPAWN_POSITION, where the Landing path starts.
const HOLD_SPACING: float = 7.0
## Speed at which waiting aircraft move forward in the queue.
const HOLD_SPEED: float = 14.0

@export var spawn_on_start: bool = true
@export var spawn_count: int = 4
@export var aircraft_scene: PackedScene
@export var paths_root: NodePath = ^"../Paths"
@export var aircraft_root: NodePath = ^"../Flights"

var manager: ReservationManager
var turnaround_seconds: float = DEFAULT_TURNAROUND_SECONDS
var speed: float = SPEED
## Every runway request in the order it was made.
var runway_requests: Array[StringName] = []
## Every runway grant in the order it was given.
var runway_grants: Array[StringName] = []

var _paths: Dictionary = {}
var _flights: Dictionary = {}
var _order: Array[StringName] = []
var _runway_queue: Array[StringName] = []
var _aircraft_root: Node3D
var _serving: bool = false
var _complete_printed: bool = false


class Flight:
	var id: StringName = &""
	var state: int = 0
	var step: int = 0
	var gate_index: int = -1
	var aircraft: Aircraft = null
	var turnaround_left: float = 0.0


func _ready() -> void:
	manager = ReservationManager.new(GATE_COUNT)
	manager.gate_released.connect(_on_gate_released)
	manager.runway_released.connect(_on_runway_released)
	_load_paths()
	_aircraft_root = get_node(aircraft_root) as Node3D
	if spawn_on_start:
		for i in spawn_count:
			spawn_flight(StringName("FL%03d" % (i + 1)))


func _load_paths() -> void:
	var root: Node3D = get_node(paths_root) as Node3D
	_paths = {
		"landing": root.get_node("Landing") as Path3D,
		"takeoff": root.get_node("Takeoff") as Path3D,
		"runway_exit": [
			root.get_node("RunwayExit1") as Path3D,
			root.get_node("RunwayExit2") as Path3D,
		],
		"taxi_in": [
			root.get_node("TaxiIn1") as Path3D,
			root.get_node("TaxiIn2") as Path3D,
		],
		"taxi_out": [
			root.get_node("TaxiOut1") as Path3D,
			root.get_node("TaxiOut2") as Path3D,
		],
	}


## Creates one flight in REQUESTED and tries to give it a gate.
## Returns false when the id is empty or already used.
func spawn_flight(flight_id: StringName) -> bool:
	if flight_id == &"" or _flights.has(flight_id):
		return false
	var flight := Flight.new()
	flight.id = flight_id
	flight.state = State.REQUESTED
	flight.step = Step.NONE
	var aircraft: Aircraft = aircraft_scene.instantiate() as Aircraft
	aircraft.name = String(flight_id)
	# Wait behind every aircraft that is already in the arrival queue.
	aircraft.position = _hold_position(_approach_queue_count())
	aircraft.rotation = Vector3(0.0, PI, 0.0)
	aircraft.path_finished.connect(_on_path_finished.bind(flight_id))
	_aircraft_root.add_child(aircraft)
	flight.aircraft = aircraft
	_flights[flight_id] = flight
	_order.append(flight_id)
	_try_assign_gate(flight)
	return true


func flight_ids() -> Array[StringName]:
	return _order.duplicate()


func get_state(flight_id: StringName) -> int:
	if not _flights.has(flight_id):
		return -1
	return (_flights[flight_id] as Flight).state


func get_step(flight_id: StringName) -> int:
	if not _flights.has(flight_id):
		return -1
	return (_flights[flight_id] as Flight).step


func get_gate(flight_id: StringName) -> int:
	return manager.gate_of(flight_id)


func get_aircraft(flight_id: StringName) -> Aircraft:
	if not _flights.has(flight_id):
		return null
	return (_flights[flight_id] as Flight).aircraft


## True when every spawned flight has reached DEPARTED.
func all_departed() -> bool:
	if _order.is_empty():
		return false
	for flight_id in _order:
		if get_state(flight_id) != State.DEPARTED:
			return false
	return true


func _process(delta: float) -> void:
	for flight_id in _order:
		var flight: Flight = _flights[flight_id]
		if flight.state == State.AT_GATE:
			flight.state = State.TURNAROUND
			flight.turnaround_left = turnaround_seconds
		elif flight.state == State.TURNAROUND:
			flight.turnaround_left -= delta
			if flight.turnaround_left <= 0.0:
				flight.turnaround_left = 0.0
				flight.state = State.READY_TO_DEPART
				flight.step = Step.NONE
				_request_runway(flight.id)
	_update_waiting_positions(delta)


## True for flights that hold a place in the arrival queue: flights waiting for
## a gate, flights waiting for the runway, and a flight on the Landing path.
## A flight on the runway-exit step no longer holds a queue place, so the next
## aircraft can move to the front slot before the runway is released.
func _is_in_approach_queue(flight: Flight) -> bool:
	if flight.state == State.REQUESTED or flight.state == State.GATE_ASSIGNED:
		return true
	return flight.state == State.LANDING and flight.step == Step.LANDING


func _approach_queue_count() -> int:
	var count: int = 0
	for flight_id in _order:
		if _is_in_approach_queue(_flights[flight_id] as Flight):
			count += 1
	return count


func _approach_queue_index(target: Flight) -> int:
	var index: int = 0
	for flight_id in _order:
		var flight: Flight = _flights[flight_id]
		if flight == target:
			return index
		if _is_in_approach_queue(flight):
			index += 1
	return index


## Queue slot 0 is the Landing path start. Each later slot is HOLD_SPACING
## further back, so no two waiting aircraft share a position.
func _hold_position(slot: int) -> Vector3:
	return Vector3(SPAWN_POSITION.x, SPAWN_POSITION.y, SPAWN_POSITION.z - HOLD_SPACING * float(slot))


## Waiting aircraft move toward their own queue slot and face the runway.
## They do not call follow_path until they get a runway slot, so is_moving()
## stays false and no simulation state changes here.
func _update_waiting_positions(delta: float) -> void:
	for flight_id in _order:
		var flight: Flight = _flights[flight_id]
		if flight.state != State.REQUESTED and flight.state != State.GATE_ASSIGNED:
			continue
		var aircraft: Aircraft = flight.aircraft
		if aircraft == null:
			continue
		var target: Vector3 = _hold_position(_approach_queue_index(flight))
		var position_now: Vector3 = aircraft.global_position
		if position_now.distance_to(target) > 0.001:
			aircraft.global_position = position_now.move_toward(target, HOLD_SPEED * delta)
		aircraft.look_at(Vector3(target.x, aircraft.global_position.y, target.z + 10.0), Vector3.UP)


func _try_assign_gate(flight: Flight) -> bool:
	var code: int = manager.reserve_gate(flight.id)
	if code != ReservationManager.Result.OK:
		return false
	flight.gate_index = manager.gate_of(flight.id)
	flight.state = State.GATE_ASSIGNED
	_request_runway(flight.id)
	return true


func _request_runway(flight_id: StringName) -> void:
	if not _runway_queue.has(flight_id):
		_runway_queue.append(flight_id)
		runway_requests.append(flight_id)
	_try_serve_runway()


## Serves waiting runway requests in first-come order.
func _try_serve_runway() -> void:
	if _serving:
		return
	_serving = true
	while not _runway_queue.is_empty():
		var flight_id: StringName = _runway_queue[0]
		var flight: Flight = _flights[flight_id]
		var code: int = manager.reserve_runway(flight_id)
		if code != ReservationManager.Result.OK:
			break
		_runway_queue.pop_front()
		runway_grants.append(flight_id)
		_start_after_runway_granted(flight)
	_serving = false


func _start_after_runway_granted(flight: Flight) -> void:
	if flight.state == State.GATE_ASSIGNED and flight.step == Step.NONE:
		flight.state = State.LANDING
		flight.step = Step.LANDING
		flight.aircraft.follow_path(_paths["landing"] as Path3D, speed)
	elif flight.state == State.READY_TO_DEPART and flight.step == Step.NONE:
		flight.step = Step.TAXI_OUT
		flight.aircraft.follow_path(_paths["taxi_out"][flight.gate_index] as Path3D, speed)


func _on_path_finished(flight_id: StringName) -> void:
	if not _flights.has(flight_id):
		return
	var flight: Flight = _flights[flight_id]
	match flight.step:
		Step.LANDING:
			flight.step = Step.RUNWAY_EXIT
			flight.aircraft.follow_path(_paths["runway_exit"][flight.gate_index] as Path3D, speed)
		Step.RUNWAY_EXIT:
			flight.state = State.TAXIING
			flight.step = Step.TAXI_IN
			manager.release_runway(flight.id)
			flight.aircraft.follow_path(_paths["taxi_in"][flight.gate_index] as Path3D, speed)
		Step.TAXI_IN:
			flight.state = State.AT_GATE
			flight.step = Step.NONE
			flight.turnaround_left = 0.0
		Step.TAXI_OUT:
			# The plane is now on the runway: free the gate for a new flight.
			manager.release_gate(flight.id)
			flight.step = Step.TAKEOFF
			flight.aircraft.follow_path(_paths["takeoff"] as Path3D, speed)
		Step.TAKEOFF:
			manager.release_runway(flight.id)
			flight.state = State.DEPARTED
			flight.step = Step.NONE
			flight.aircraft.visible = false
			_check_complete()


func _on_gate_released(_gate_index: int, _aircraft_id: StringName) -> void:
	# Give free gates to waiting REQUESTED flights in spawn order.
	for flight_id in _order:
		var flight: Flight = _flights[flight_id]
		if flight.state == State.REQUESTED:
			_try_assign_gate(flight)


func _on_runway_released(_aircraft_id: StringName) -> void:
	_try_serve_runway()


func _check_complete() -> void:
	if _complete_printed or not spawn_on_start:
		return
	if all_departed():
		_complete_printed = true
		print("M2 complete")
