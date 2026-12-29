extends SceneTree

## Headless flight-flow tests for M2 (scenes/AirportM2.tscn).
## Run with:
##   godot --headless --path . --fixed-fps 60 --script res://tests/test_m2_flight_flow.gd

const SCENE_PATH := "res://scenes/AirportM2.tscn"
const FIXED_DELTA := 1.0 / 60.0
const MAX_FRAMES := 30000

var _checks_total: int = 0
var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	_checks_total += 1
	if not condition:
		_failures.append(message)
		print("FAIL: " + message)


func _bump(counter: Dictionary, key: String) -> void:
	counter[key] = int(counter.get(key, 0)) + 1


func _make_scene(spawn_on_start: bool) -> Node3D:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	var scene: Node3D = packed.instantiate() as Node3D
	var fm: AirportFlightManager = scene.get_node("FlightManager") as AirportFlightManager
	fm.spawn_on_start = spawn_on_start
	root.add_child(scene)
	return scene


func _run() -> void:
	print("M2 flight flow tests")
	await _test_full_flow()
	await _test_hidden_until_runway()
	await _test_fleet_flow(4)
	await _test_fleet_flow(8)
	await _test_runway_fcfs()
	await _test_gate_failure_and_retry()
	await _test_departure_timing()
	print("Checks: %d, Failures: %d" % [_checks_total, _failures.size()])
	if _failures.is_empty():
		print("M2 FLIGHT FLOW: ALL PASS")
	else:
		for message in _failures:
			print("  - " + message)
		print("M2 FLIGHT FLOW: FAIL")
	quit(0 if _failures.is_empty() else 1)


# --- Test 1: 4 flights, full flow, runway and gate invariants ----------------

func _test_full_flow() -> void:
	var scene := _make_scene(false)
	var fm: AirportFlightManager = scene.get_node("FlightManager") as AirportFlightManager
	var mgr: ReservationManager = fm.manager

	# Connect counters before spawning so every signal is counted.
	var events: Dictionary = {}
	mgr.gate_reserved.connect(func(_gate_index: int, aircraft_id: StringName) -> void: _bump(events, "gate_reserved:%s" % aircraft_id))
	mgr.gate_released.connect(func(_gate_index: int, aircraft_id: StringName) -> void: _bump(events, "gate_released:%s" % aircraft_id))
	mgr.runway_reserved.connect(func(aircraft_id: StringName) -> void: _bump(events, "runway_reserved:%s" % aircraft_id))
	mgr.runway_released.connect(func(aircraft_id: StringName) -> void: _bump(events, "runway_released:%s" % aircraft_id))

	fm.spawn_on_start = true
	for i in 4:
		fm.spawn_flight(StringName("FL%03d" % (i + 1)))
	var ids: Array[StringName] = fm.flight_ids()
	_check(ids.size() == 4, "full flow: 4 flights spawned (got %d)" % ids.size())

	var gates_used: Dictionary = {}
	var timeline: Dictionary = {}
	var turn_frame_start: Dictionary = {}
	var turnaround_frames: Dictionary = {}
	var seen_landing_while_parked: bool = false
	var seen_waiting_for_runway: bool = false
	var max_aircraft_on_runway: int = 0
	var min_visible_pair_distance: float = INF
	var frames: int = 0
	var frame_problem: String = ""

	while frames < MAX_FRAMES and not fm.all_departed():
		await process_frame
		frames += 1

		# Physical check: at most one aircraft on the runway strip (x -6..6, z -35..35).
		var on_strip: int = 0
		var holder_count: int = 0
		for flight_id in ids:
			var aircraft: Aircraft = fm.get_aircraft(flight_id)
			var pos: Vector3 = aircraft.global_position
			if aircraft.visible and pos.y < 1.5 and absf(pos.x) < 6.5 and pos.z > -36.0 and pos.z < 36.0:
				on_strip += 1
			if mgr.holds_runway(flight_id):
				holder_count += 1
		max_aircraft_on_runway = maxi(max_aircraft_on_runway, on_strip)
		if on_strip > 1 and frame_problem == "":
			frame_problem = "two aircraft on the runway strip at frame %d" % frames
		if holder_count > 1 and frame_problem == "":
			frame_problem = "two runway holders at frame %d" % frames

		# Physical check: no two visible aircraft share a position (no stacking).
		for i in ids.size():
			for j in range(i + 1, ids.size()):
				var first: Aircraft = fm.get_aircraft(ids[i])
				var second: Aircraft = fm.get_aircraft(ids[j])
				if first == null or second == null or not first.visible or not second.visible:
					continue
				var pair_distance: float = first.global_position.distance_to(second.global_position)
				min_visible_pair_distance = minf(min_visible_pair_distance, pair_distance)
				if pair_distance < 6.0 and frame_problem == "":
					frame_problem = "visible aircraft stacked at frame %d: %s and %s %.2f m apart" % [
						frames, ids[i], ids[j], pair_distance]

		# Waiting flights stay hidden until the runway is granted.
		for flight_id in ids:
			var wait_state: int = fm.get_state(flight_id)
			if (wait_state == AirportFlightManager.State.REQUESTED or wait_state == AirportFlightManager.State.GATE_ASSIGNED) and fm.get_aircraft(flight_id).visible:
				if frame_problem == "":
					frame_problem = "waiting flight is visible at frame %d: %s" % [frames, flight_id]
			var must_show: bool = wait_state == AirportFlightManager.State.LANDING or wait_state == AirportFlightManager.State.TAXIING or wait_state == AirportFlightManager.State.AT_GATE or wait_state == AirportFlightManager.State.TURNAROUND or wait_state == AirportFlightManager.State.READY_TO_DEPART
			if must_show and not fm.get_aircraft(flight_id).visible:
				if frame_problem == "":
					frame_problem = "granted flight is hidden at frame %d: %s" % [frames, flight_id]

		var any_holding_runway: bool = not mgr.is_runway_free()
		var any_parked: bool = false
		var any_landing: bool = false
		for flight_id in ids:
			var state: int = fm.get_state(flight_id)
			var step: int = fm.get_step(flight_id)
			var gate: int = mgr.gate_of(flight_id)
			if gate != ReservationManager.NO_GATE:
				gates_used[gate] = true
			var tag: String = "%s(s=%d,st=%d,g=%d)" % [flight_id, state, step, gate]
			if state == AirportFlightManager.State.LANDING or step == AirportFlightManager.Step.LANDING:
				any_landing = true
			if state == AirportFlightManager.State.AT_GATE or state == AirportFlightManager.State.TURNAROUND:
				any_parked = true
			var prev_tag: String = String(timeline.get(flight_id, tag))
			if prev_tag != tag:
				timeline[flight_id] = tag

			# Runway hold per step.
			if step == AirportFlightManager.Step.LANDING or step == AirportFlightManager.Step.RUNWAY_EXIT:
				if frame_problem == "" and not mgr.holds_runway(flight_id):
					frame_problem = "runway not held during arrival step for %s" % tag
			if step == AirportFlightManager.Step.TAXI_IN:
				if frame_problem == "" and (state != AirportFlightManager.State.TAXIING or mgr.holds_runway(flight_id)):
					frame_problem = "bad TaxiIn state/runway for %s" % tag
			if step == AirportFlightManager.Step.TAXI_OUT:
				if frame_problem == "" and not mgr.holds_runway(flight_id):
					frame_problem = "runway not held during TaxiOut for %s" % tag
				if frame_problem == "" and gate == ReservationManager.NO_GATE:
					frame_problem = "gate freed before end of TaxiOut for %s" % tag
				if frame_problem == "" and state == AirportFlightManager.State.DEPARTED:
					frame_problem = "DEPARTED set when TaxiOut started for %s" % tag
			if step == AirportFlightManager.Step.TAKEOFF:
				if frame_problem == "" and not mgr.holds_runway(flight_id):
					frame_problem = "runway not held during Takeoff for %s" % tag
				if frame_problem == "" and gate != ReservationManager.NO_GATE:
					frame_problem = "gate still held during Takeoff for %s" % tag
				if frame_problem == "" and state == AirportFlightManager.State.DEPARTED:
					frame_problem = "DEPARTED set before Takeoff ended for %s" % tag

			if state == AirportFlightManager.State.GATE_ASSIGNED:
				if frame_problem == "" and (mgr.holds_runway(flight_id) or step != AirportFlightManager.Step.NONE):
					frame_problem = "GATE_ASSIGNED must wait for the runway for %s" % tag
			if state == AirportFlightManager.State.AT_GATE or state == AirportFlightManager.State.TURNAROUND:
				if frame_problem == "" and (gate == ReservationManager.NO_GATE or mgr.holds_runway(flight_id)):
					frame_problem = "turnaround must hold the gate and not the runway for %s" % tag
			if state == AirportFlightManager.State.READY_TO_DEPART and step == AirportFlightManager.Step.NONE:
				if frame_problem == "" and mgr.holds_runway(flight_id):
					frame_problem = "READY_TO_DEPART holding runway without moving for %s" % tag
				if gate != ReservationManager.NO_GATE:
					var stand: Vector3 = AirportFlightManager.GATE_POSITIONS[gate]
					var pos_now: Vector3 = fm.get_aircraft(flight_id).global_position
					if frame_problem == "" and pos_now.distance_to(stand) > 0.05:
						frame_problem = "waiting flight left its gate for %s" % tag
				if any_holding_runway:
					seen_waiting_for_runway = true
			if state == AirportFlightManager.State.DEPARTED:
				if frame_problem == "" and (gate != ReservationManager.NO_GATE or mgr.holds_runway(flight_id) or step != AirportFlightManager.Step.NONE):
					frame_problem = "DEPARTED must have no gate, no runway, no step for %s" % tag

			# Turnaround timing.
			if state == AirportFlightManager.State.TURNAROUND and not turn_frame_start.has(flight_id):
				turn_frame_start[flight_id] = frames
			if turn_frame_start.has(flight_id) and state != AirportFlightManager.State.TURNAROUND and not turnaround_frames.has(flight_id):
				turnaround_frames[flight_id] = frames - int(turn_frame_start[flight_id])

		if any_landing and any_parked:
			seen_landing_while_parked = true

	_check(frames < MAX_FRAMES, "full flow: no flight stuck (finished in %d frames)" % frames)
	_check(frame_problem == "", "full flow invariants: %s" % frame_problem)
	_check(max_aircraft_on_runway <= 1, "full flow: no two aircraft on the runway (max %d)" % max_aircraft_on_runway)
	_check(min_visible_pair_distance >= 6.0, "full flow: no stacked aircraft (closest pair %.2f m)" % min_visible_pair_distance)
	_check(fm.all_departed(), "full flow: all 4 flights DEPARTED")
	_check(seen_waiting_for_runway, "full flow: a flight waited for the runway when another held it")
	_check(seen_landing_while_parked, "full flow: a plane landed while another plane was at a gate (runway free during turnaround)")
	_check(gates_used.size() == 2 and gates_used.has(0) and gates_used.has(1), "full flow: both gates were used")

	var turnaround_ok: bool = turnaround_frames.size() == 4
	for flight_id in turnaround_frames:
		var seconds: float = float(turnaround_frames[flight_id]) * FIXED_DELTA
		if absf(seconds - fm.turnaround_seconds) > 0.1:
			turnaround_ok = false
	_check(turnaround_ok, "full flow: turnaround time matches %.1f s (frames %s)" % [fm.turnaround_seconds, str(turnaround_frames)])

	# Wait signals per flight: 1 gate_reserved, 1 gate_released, 2 runway_reserved, 2 runway_released.
	var counts_ok: bool = true
	for flight_id in ids:
		var id_text: String = String(flight_id)
		if int(events.get("gate_reserved:%s" % id_text, 0)) != 1:
			counts_ok = false
		if int(events.get("gate_released:%s" % id_text, 0)) != 1:
			counts_ok = false
		if int(events.get("runway_reserved:%s" % id_text, 0)) != 2:
			counts_ok = false
		if int(events.get("runway_released:%s" % id_text, 0)) != 2:
			counts_ok = false
	_check(counts_ok, "full flow: each flight reserved/released gate once and runway twice (events %s)" % str(events))
	var final_events: Dictionary = events.duplicate()

	_check(fm.runway_requests == fm.runway_grants, "full flow: every runway request granted in first-come order")
	_check(fm.runway_requests.size() == 8, "full flow: 8 runway requests total (got %d)" % fm.runway_requests.size())

	# End state: gates and runway free.
	_check(mgr.free_gate_count() == 2, "full flow: both gates free at the end")
	_check(mgr.is_runway_free(), "full flow: runway free at the end")
	var nobody_holds: bool = true
	for flight_id in ids:
		if mgr.holds_gate(flight_id) or mgr.holds_runway(flight_id) or mgr.gate_of(flight_id) != ReservationManager.NO_GATE:
			nobody_holds = false
	_check(nobody_holds, "full flow: no flight holds anything at the end")

	# Second release must be rejected and must not change state.
	for flight_id in ids:
		_check(mgr.release_runway(flight_id) == ReservationManager.Result.RUNWAY_NOT_RESERVED, "full flow: second runway release rejected for %s" % flight_id)
		_check(mgr.release_gate(flight_id) == ReservationManager.Result.GATE_NOT_RESERVED, "full flow: second gate release rejected for %s" % flight_id)
	_check(events == final_events, "full flow: extra releases did not emit success signals")
	_check(mgr.free_gate_count() == 2 and mgr.is_runway_free(), "full flow: resources still free after extra releases")

	print("Full flow finished in %d frames (%.1f s sim)." % [frames, frames * FIXED_DELTA])
	scene.queue_free()
	await process_frame


# --- Test 1b: planes stay hidden until runway grant; no visible overlap -----

func _test_hidden_until_runway() -> void:
	var scene := _make_scene(false)
	var fm: AirportFlightManager = scene.get_node("FlightManager") as AirportFlightManager
	var mgr: ReservationManager = fm.manager
	# Block the runway so all 4 flights must wait with a gate but no runway.
	_check(mgr.reserve_runway(&"BLOCK") == ReservationManager.Result.OK, "hidden: test blocks the runway")
	for i in 4:
		fm.spawn_flight(StringName("FL%03d" % (i + 1)))
	var ids: Array[StringName] = fm.flight_ids()
	var all_hidden: bool = true
	var all_at_spawn: bool = true
	for flight_id in ids:
		var aircraft: Aircraft = fm.get_aircraft(flight_id)
		if aircraft.visible:
			all_hidden = false
		if aircraft.global_position.distance_to(AirportFlightManager.SPAWN_POSITION) > 0.001:
			all_at_spawn = false
	_check(all_hidden, "hidden: all 4 new flights are hidden while the runway is blocked")
	_check(all_at_spawn, "hidden: all 4 new flights start at the spawn point")
	for i in 10:
		await process_frame
		for flight_id in ids:
			if fm.get_aircraft(flight_id).visible:
				all_hidden = false
	_check(all_hidden, "hidden: all 4 flights stay hidden while they wait for the runway")
	_check(mgr.runway_owner() == &"BLOCK", "hidden: no flight took the blocked runway")
	mgr.release_runway(&"BLOCK")
	var visible_after_grant: int = 0
	var hidden_after_grant: int = 0
	for flight_id in ids:
		if fm.get_aircraft(flight_id).visible:
			visible_after_grant += 1
		else:
			hidden_after_grant += 1
	_check(visible_after_grant == 1 and hidden_after_grant == 3, "hidden: only the first flight becomes visible on the runway grant (%d visible, %d hidden)" % [visible_after_grant, hidden_after_grant])

	var overlap_found: bool = false
	var min_visible_pair: float = INF
	var hidden_while_waiting_broken: bool = false
	var first_visible_on_grant: bool = true
	var frames: int = 0
	while frames < MAX_FRAMES and not fm.all_departed():
		await process_frame
		frames += 1
		for i in ids.size():
			var state: int = fm.get_state(ids[i])
			var aircraft: Aircraft = fm.get_aircraft(ids[i])
			if (state == AirportFlightManager.State.REQUESTED or state == AirportFlightManager.State.GATE_ASSIGNED) and aircraft.visible:
				hidden_while_waiting_broken = true
			if state == AirportFlightManager.State.LANDING and not aircraft.visible:
				first_visible_on_grant = false
			for j in range(i + 1, ids.size()):
				var other: Aircraft = fm.get_aircraft(ids[j])
				if not aircraft.visible or not other.visible:
					continue
				var pair_distance: float = aircraft.global_position.distance_to(other.global_position)
				min_visible_pair = minf(min_visible_pair, pair_distance)
				if pair_distance < 6.0:
					overlap_found = true
	_check(not hidden_while_waiting_broken, "hidden: no waiting flight is visible in REQUESTED or GATE_ASSIGNED")
	_check(first_visible_on_grant, "hidden: a flight is visible as soon as it starts LANDING")
	_check(not overlap_found, "hidden: no two visible aircraft share a position (closest pair %.2f m)" % min_visible_pair)
	_check(min_visible_pair >= 6.0, "hidden: closest visible pair is at least 6 m apart (%.2f m)" % min_visible_pair)
	_check(fm.all_departed(), "hidden: all 4 flights departed (no flight stuck, %d frames)" % frames)
	_check(fm.runway_requests == fm.runway_grants, "hidden: runway granted in first-come order")
	_check(mgr.free_gate_count() == 2 and mgr.is_runway_free(), "hidden: gates and runway free at the end")
	scene.queue_free()
	await process_frame


# --- Test 1c: four and eight flights, no stuck flights, shared gates, runway overlap

func _test_fleet_flow(count: int) -> void:
	var tag: String = "fleet%d" % count
	var scene := _make_scene(false)
	var fm: AirportFlightManager = scene.get_node("FlightManager") as AirportFlightManager
	var mgr: ReservationManager = fm.manager
	for i in count:
		_check(fm.spawn_flight(StringName("FL%03d" % (i + 1))), "%s: flight %d spawned" % [tag, i + 1])
	var ids: Array[StringName] = fm.flight_ids()
	var frames: int = 0
	var problem: String = ""
	var max_on_strip: int = 0
	var max_holders: int = 0
	var max_gate_users: int = 0
	var max_per_gate: int = 0
	var min_visible_pair: float = INF
	var saw_wait_for_gate: bool = false
	var saw_wait_for_runway: bool = false
	while frames < MAX_FRAMES and not fm.all_departed():
		await process_frame
		frames += 1
		var on_strip: int = 0
		var holders: int = 0
		var gate_users: Dictionary = {}
		for flight_id in ids:
			var aircraft: Aircraft = fm.get_aircraft(flight_id)
			var pos: Vector3 = aircraft.global_position
			var state: int = fm.get_state(flight_id)
			var step: int = fm.get_step(flight_id)
			if state == AirportFlightManager.State.REQUESTED:
				saw_wait_for_gate = true
			if state == AirportFlightManager.State.GATE_ASSIGNED and step == AirportFlightManager.Step.NONE:
				saw_wait_for_runway = true
			if aircraft.visible and pos.y < 1.5 and absf(pos.x) < 6.5 and pos.z > -36.0 and pos.z < 36.0:
				on_strip += 1
			if mgr.holds_runway(flight_id):
				holders += 1
			var gate: int = mgr.gate_of(flight_id)
			if gate != ReservationManager.NO_GATE:
				gate_users[gate] = int(gate_users.get(gate, 0)) + 1
			if state == AirportFlightManager.State.AT_GATE or state == AirportFlightManager.State.TURNAROUND or (state == AirportFlightManager.State.READY_TO_DEPART and step == AirportFlightManager.Step.NONE):
				# Parked flights must sit at their own stand.
				if gate != ReservationManager.NO_GATE and pos.distance_to(AirportFlightManager.GATE_POSITIONS[gate]) > 0.05 and problem == "":
					problem = "parked flight %s is not at its gate %d at frame %d" % [flight_id, gate, frames]
			if aircraft.visible and (state == AirportFlightManager.State.REQUESTED or state == AirportFlightManager.State.GATE_ASSIGNED) and problem == "":
				problem = "flight %s is visible while waiting at frame %d" % [flight_id, frames]
		for gate in gate_users:
			max_gate_users = maxi(max_gate_users, int(gate_users[gate]))
			max_per_gate = maxi(max_per_gate, int(gate_users[gate]))
			if int(gate_users[gate]) > 1 and problem == "":
				problem = "gate %d is held by %d flights at frame %d" % [gate, int(gate_users[gate]), frames]
		if holders > 1 and problem == "":
			problem = "%d flights hold the runway at frame %d" % [holders, frames]
		if on_strip > 1 and problem == "":
			problem = "%d aircraft on the runway strip at frame %d" % [on_strip, frames]
		max_on_strip = maxi(max_on_strip, on_strip)
		max_holders = maxi(max_holders, holders)
		for i in ids.size():
			for j in range(i + 1, ids.size()):
				var first: Aircraft = fm.get_aircraft(ids[i])
				var second: Aircraft = fm.get_aircraft(ids[j])
				if not first.visible or not second.visible:
					continue
				var d: float = first.global_position.distance_to(second.global_position)
				min_visible_pair = minf(min_visible_pair, d)
				if d < 6.0 and problem == "":
					problem = "visible aircraft stacked at frame %d: %s and %s %.2f m apart" % [frames, ids[i], ids[j], d]
	_check(frames < MAX_FRAMES, "%s: no flight stuck (finished in %d frames)" % [tag, frames])
	_check(problem == "", "%s: invariants: %s" % [tag, problem])
	_check(fm.all_departed(), "%s: all %d flights DEPARTED" % [tag, count])
	_check(max_per_gate <= 1, "%s: no shared gate (max %d holders on one gate)" % [tag, max_per_gate])
	_check(max_holders <= 1, "%s: at most one runway holder (max %d)" % [tag, max_holders])
	_check(max_on_strip <= 1, "%s: no two aircraft on the runway (max %d)" % [tag, max_on_strip])
	_check(min_visible_pair >= 6.0 or count == 1, "%s: no stacked visible aircraft (closest pair %.2f m)" % [tag, min_visible_pair])
	_check(fm.runway_requests == fm.runway_grants, "%s: every runway grant follows request order" % tag)
	_check(fm.runway_requests.size() == count * 2, "%s: %d runway requests total (got %d)" % [tag, count * 2, fm.runway_requests.size()])
	_check(saw_wait_for_gate, "%s: at least one flight waited in REQUESTED for a gate" % tag)
	_check(saw_wait_for_runway, "%s: at least one flight waited in GATE_ASSIGNED for the runway" % tag)
	_check(mgr.free_gate_count() == 2 and mgr.is_runway_free(), "%s: gates and runway free at the end" % tag)
	var nobody_holds: bool = true
	for flight_id in ids:
		if mgr.holds_gate(flight_id) or mgr.holds_runway(flight_id) or mgr.gate_of(flight_id) != ReservationManager.NO_GATE:
			nobody_holds = false
		if fm.get_aircraft(flight_id).visible:
			nobody_holds = false
	_check(nobody_holds, "%s: no flight holds a gate or the runway at the end, all hidden" % tag)
	print("%s finished in %d frames (%.1f s sim)." % [tag, frames, frames * FIXED_DELTA])
	scene.queue_free()
	await process_frame


# --- Test 2: first-come runway order -----------------------------------------

func _test_runway_fcfs() -> void:
	var scene := _make_scene(false)
	var fm: AirportFlightManager = scene.get_node("FlightManager") as AirportFlightManager
	var mgr: ReservationManager = fm.manager
	_check(mgr.reserve_runway(&"BLOCK") == ReservationManager.Result.OK, "fcfs: test blocks the runway")
	fm.spawn_flight(&"FL002")
	fm.spawn_flight(&"FL001")
	_check(fm.get_state(&"FL002") == AirportFlightManager.State.GATE_ASSIGNED, "fcfs: first flight waits in GATE_ASSIGNED")
	_check(fm.get_state(&"FL001") == AirportFlightManager.State.GATE_ASSIGNED, "fcfs: second flight waits in GATE_ASSIGNED")
	_check(not fm.get_aircraft(&"FL002").visible and not fm.get_aircraft(&"FL001").visible, "fcfs: waiting flights are hidden")
	_check(fm.get_step(&"FL002") == AirportFlightManager.Step.NONE and fm.get_step(&"FL001") == AirportFlightManager.Step.NONE, "fcfs: no flight moves while the runway is blocked")
	for i in 30:
		await process_frame
	_check(fm.get_step(&"FL002") == AirportFlightManager.Step.NONE, "fcfs: first flight still static while runway blocked")
	_check(mgr.runway_owner() == &"BLOCK", "fcfs: runway still owned by the block")
	_check(fm.runway_requests == [&"FL002", &"FL001"], "fcfs: requests recorded in arrival order %s" % str(fm.runway_requests))

	mgr.release_runway(&"BLOCK")
	_check(fm.get_state(&"FL002") == AirportFlightManager.State.LANDING, "fcfs: first request gets the runway first")
	_check(fm.get_aircraft(&"FL002").visible, "fcfs: granted flight is now visible")
	_check(fm.get_state(&"FL001") == AirportFlightManager.State.GATE_ASSIGNED, "fcfs: second request keeps waiting")
	_check(not fm.get_aircraft(&"FL001").visible, "fcfs: waiting flight stays hidden")
	_check(mgr.holds_runway(&"FL002"), "fcfs: runway owner is the first request")

	var frames: int = 0
	while frames < MAX_FRAMES and not fm.all_departed():
		await process_frame
		frames += 1
	_check(fm.all_departed(), "fcfs: both flights departed")
	_check(fm.runway_requests == fm.runway_grants, "fcfs: grants follow request order %s / %s" % [str(fm.runway_requests), str(fm.runway_grants)])
	_check(mgr.free_gate_count() == 2 and mgr.is_runway_free(), "fcfs: gates and runway free at the end")
	scene.queue_free()
	await process_frame


# --- Test 3: no free gate leaves the flight waiting, and it retries ----------

func _test_gate_failure_and_retry() -> void:
	var scene := _make_scene(false)
	var fm: AirportFlightManager = scene.get_node("FlightManager") as AirportFlightManager
	var mgr: ReservationManager = fm.manager
	_check(mgr.reserve_gate(&"BLOCK1") == ReservationManager.Result.OK, "retry: block gate 0")
	_check(mgr.reserve_gate(&"BLOCK2") == ReservationManager.Result.OK, "retry: block gate 1")
	fm.spawn_flight(&"FL001")
	_check(fm.get_state(&"FL001") == AirportFlightManager.State.REQUESTED, "retry: flight starts in REQUESTED when no gate is free")
	_check(fm.get_gate(&"FL001") == ReservationManager.NO_GATE, "retry: flight holds no gate")
	_check(not mgr.holds_runway(&"FL001"), "retry: flight holds no runway")
	for i in 30:
		await process_frame
	_check(fm.get_state(&"FL001") == AirportFlightManager.State.REQUESTED, "retry: flight stays REQUESTED with no gate")
	_check(fm.get_step(&"FL001") == AirportFlightManager.Step.NONE, "retry: flight does not move without a gate")
	_check(not fm.get_aircraft(&"FL001").is_moving(), "retry: aircraft is not moving")
	_check(fm.get_aircraft(&"FL001").global_position.distance_to(AirportFlightManager.SPAWN_POSITION) < 0.01, "retry: aircraft stays at the spawn point")
	_check(not fm.get_aircraft(&"FL001").visible, "retry: aircraft stays hidden while it waits for a gate")

	_check(mgr.release_gate(&"BLOCK1") == ReservationManager.Result.OK, "retry: free gate 0")
	_check(fm.get_state(&"FL001") == AirportFlightManager.State.LANDING, "retry: flight gets the free gate and starts landing")
	_check(fm.get_aircraft(&"FL001").visible, "retry: granted aircraft becomes visible")
	_check(fm.get_gate(&"FL001") == 0, "retry: flight took gate 0")
	_check(mgr.holds_runway(&"FL001"), "retry: flight got the runway")
	scene.queue_free()
	await process_frame


# --- Test 4: DEPARTED only after Takeoff ends; gate freed after TaxiOut ------

func _test_departure_timing() -> void:
	var scene := _make_scene(false)
	var fm: AirportFlightManager = scene.get_node("FlightManager") as AirportFlightManager
	var mgr: ReservationManager = fm.manager
	fm.spawn_flight(&"FL001")
	var saw_taxi_out_with_gate: bool = false
	var saw_takeoff_without_gate: bool = false
	var saw_takeoff_with_runway: bool = false
	var saw_departed: bool = false
	var departed_before_takeoff: bool = false
	var saw_takeoff: bool = false
	var frames: int = 0
	while frames < MAX_FRAMES and not fm.all_departed():
		await process_frame
		frames += 1
		var state: int = fm.get_state(&"FL001")
		var step: int = fm.get_step(&"FL001")
		var gate_held: bool = mgr.holds_gate(&"FL001")
		var runway_held: bool = mgr.holds_runway(&"FL001")
		if step == AirportFlightManager.Step.TAXI_OUT:
			if gate_held and state != AirportFlightManager.State.DEPARTED:
				saw_taxi_out_with_gate = true
		if step == AirportFlightManager.Step.TAKEOFF:
			saw_takeoff = true
			if not gate_held:
				saw_takeoff_without_gate = true
			if runway_held:
				saw_takeoff_with_runway = true
			if state == AirportFlightManager.State.DEPARTED:
				departed_before_takeoff = true
		if state == AirportFlightManager.State.DEPARTED:
			saw_departed = true
			_check(not saw_takeoff or step == AirportFlightManager.Step.NONE, "departure: DEPARTED only after Takeoff step ends")
			_check(mgr.is_runway_free(), "departure: runway free when DEPARTED")
			_check(not gate_held, "departure: gate free when DEPARTED")
	_check(saw_taxi_out_with_gate, "departure: gate still held during TaxiOut")
	_check(saw_takeoff_without_gate, "departure: gate freed when TaxiOut ends (start of Takeoff)")
	_check(saw_takeoff_with_runway, "departure: runway held during Takeoff")
	_check(saw_takeoff, "departure: Takeoff step was reached")
	_check(not departed_before_takeoff, "departure: DEPARTED was never set during Takeoff")
	_check(saw_departed, "departure: flight reached DEPARTED")
	_check(fm.all_departed(), "departure: no flight stuck (finished in %d frames)" % frames)
	_check(mgr.free_gate_count() == 2 and mgr.is_runway_free(), "departure: gates and runway free at the end")
	scene.queue_free()
	await process_frame
