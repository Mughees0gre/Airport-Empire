extends RefCounted
class_name AirportStateStore

## Saves and loads [AirportState] and [FlightSchedule] to `user://` as plain
## data.
##
## [b]This is a snapshot of the mirror, nothing more.[/b] It stores the values
## the HUD shows - money, flight activity, gates, runways, land ids, built
## catalogue items and the expansion level - so a session can be restored without
## an economy service or a flight simulation existing yet. A second file stores
## the [FlightSchedule] rows, so a day's traffic survives a restart. It does not
## save the economy, the parcels or the purchase log: those owners re-push their
## values through the setters in [AirportState] after a load.
##
## [b]Failures never half-apply.[/b] A missing, corrupt, wrong-version or invalid
## file leaves the target [AirportState] exactly as it was and returns a
## [enum Status]. The payload is validated in a scratch state first and only
## copied into the target once every field has been accepted.
##
## The file format is [method @GlobalScope.var_to_str] of one dictionary with a
## `version` field, so integers stay integers and the file is plain text you can
## read in an editor. [constant SAVE_VERSION] is bumped whenever the shape
## changes; an older or newer file is refused instead of being guessed at.

const AirportStateScript = preload("res://scripts/world/airport_state.gd")
const FlightScheduleScript = preload("res://scripts/world/flight_schedule.gd")
const GateStateScript = preload("res://scripts/world/gate_state.gd")
const RunwayStateScript = preload("res://scripts/world/runway_state.gd")

## Version of the payloads written by [method save_state] and
## [method save_schedule]. Version 2 added the built-items list.
const SAVE_VERSION: int = 2
## Where an airport save goes unless the caller passes another `user://` path.
const DEFAULT_PATH: String = "user://airport_state.save"
## Where a flight schedule goes unless the caller passes another path.
const SCHEDULE_PATH: String = "user://flight_schedule.save"
## Refuse absurdly large files instead of reading them into memory.
const MAX_FILE_BYTES: int = 1048576

## Outcome of a save or a load. Every load failure is distinct on purpose: the
## HUD can say "no save" and "save is broken" with different words.
enum Status {
	## The file was written.
	SAVED = 0,
	## The file was read and applied.
	LOADED = 1,
	## No file at that path; nothing was touched.
	MISSING = 2,
	## The file could not be parsed, or its shape is wrong.
	CORRUPT = 3,
	## The file was written by a different [constant SAVE_VERSION].
	VERSION_MISMATCH = 4,
	## The file could not be written.
	WRITE_FAILED = 5,
	## The payload parses but holds impossible values; nothing was touched.
	INVALID_STATE = 6,
}


## Player-facing text for a [enum Status], e.g. for a toast.
static func status_to_string(code: int) -> String:
	return String(
		{
			Status.SAVED: "Saved",
			Status.LOADED: "Loaded",
			Status.MISSING: "No save file",
			Status.CORRUPT: "Save file is damaged",
			Status.VERSION_MISMATCH: "Save file is from another version",
			Status.WRITE_FAILED: "Could not write the save file",
			Status.INVALID_STATE: "Save file holds invalid values",
		}.get(code, "Unknown")
	)


## The path used when a caller passes none.
static func default_path() -> String:
	return DEFAULT_PATH


## True when a save file exists at [param path].
static func has_save(path: String = DEFAULT_PATH) -> bool:
	return FileAccess.file_exists(path)


## Deletes the save file. Returns `false` only when a file exists and could not
## be removed, so callers can treat "already gone" as success.
static func erase(path: String = DEFAULT_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return true
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK


## Plain-data payload for [param state]. Exposed so tests and tools can inspect
## or hand-build a file without going through the disk.
static func to_payload(state: Variant) -> Dictionary:
	var gate_rows: Array = []
	for gate in state.gates:
		gate_rows.append(
			{
				"status": int(gate.status),
				"flight_id": String(gate.flight_id),
				"aircraft_type": String(gate.aircraft_type),
			}
		)
	var runway_rows: Array = []
	for runway in state.runways:
		runway_rows.append(
			{
				"display_name": String(runway.display_name),
				"status": int(runway.status),
				"active_flight_id": String(runway.active_flight_id),
			}
		)
	var owned: Array = []
	for parcel_id in state.owned_land():
		owned.append(String(parcel_id))
	var locked: Array = []
	for parcel_id in state.locked_land():
		locked.append(String(parcel_id))
	var built: Array = []
	for item_id in state.built_items():
		built.append(String(item_id))
	return {
		"version": SAVE_VERSION,
		"airport_id": String(state.airport_id),
		"airport_name": String(state.airport_name),
		"balance": int(state.balance),
		"total_income": int(state.total_income),
		"total_expenses": int(state.total_expenses),
		"active_flights": int(state.active_flights),
		"passenger_count": int(state.passenger_count),
		"expansion_level": int(state.expansion_level),
		"owned_land": owned,
		"locked_land": locked,
		"built_items": built,
		"gates": gate_rows,
		"runways": runway_rows,
	}


## Writes [param state] to [param path].
##
## Returns [constant Status.SAVED] or [constant Status.WRITE_FAILED]; an
## unwritable path is reported, never thrown.
static func save_state(state: Variant, path: String = DEFAULT_PATH) -> int:
	if state == null:
		return Status.WRITE_FAILED
	return _write_payload(to_payload(state), path)


## Reads [param path] into [param state].
##
## Returns [constant Status.LOADED] on success, otherwise the reason and the
## state is untouched: [constant Status.MISSING] when there is no file,
## [constant Status.CORRUPT] when the text does not parse or its shape is wrong,
## [constant Status.VERSION_MISMATCH] when the file was written by another
## [constant SAVE_VERSION], and [constant Status.INVALID_STATE] when the values
## are impossible (negative money, unknown gate status, ...).
static func load_state(state: Variant, path: String = DEFAULT_PATH) -> int:
	if state == null:
		return Status.INVALID_STATE
	if not FileAccess.file_exists(path):
		return Status.MISSING
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return Status.CORRUPT
	if file.get_length() > MAX_FILE_BYTES:
		file.close()
		return Status.CORRUPT
	var text: String = file.get_as_text()
	file.close()
	return load_from_text(state, text)


## Same as [method load_state] but takes the file contents directly, so tools
## and tests can exercise a payload without touching the disk.
static func load_from_text(state: Variant, text: String) -> int:
	if state == null:
		return Status.INVALID_STATE
	var payload: Variant = _parse_saved_text(text)
	if payload == null:
		return Status.CORRUPT
	return _apply_payload(state, payload)


static func _apply_payload(state: Variant, payload: Dictionary) -> int:
	var version_status: int = _check_version(payload)
	if version_status != Status.SAVED:
		return version_status
	var values: Variant = _read_payload(payload)
	if values == null:
		return Status.CORRUPT
	if not bool(values["valid"]):
		return Status.INVALID_STATE
	var scratch: Variant = _build_state(values)
	if scratch == null:
		return Status.INVALID_STATE
	_copy_into(scratch, state)
	return Status.LOADED


## Parses the payload's shape. Returns `null` when the shape is wrong (the file
## is corrupt), otherwise the parsed values plus `valid`, which is `false` when
## the values parse but are impossible.
static func _read_payload(payload: Dictionary) -> Variant:
	for key in [
		"airport_id",
		"airport_name",
		"balance",
		"total_income",
		"total_expenses",
		"active_flights",
		"passenger_count",
		"expansion_level",
		"owned_land",
		"locked_land",
		"built_items",
		"gates",
		"runways",
	]:
		if not payload.has(key):
			return null

	var airport_id: Variant = _as_string(payload["airport_id"])
	var airport_name: Variant = _as_string(payload["airport_name"])
	var balance: Variant = _as_int(payload["balance"])
	var income: Variant = _as_int(payload["total_income"])
	var expenses: Variant = _as_int(payload["total_expenses"])
	var flights: Variant = _as_int(payload["active_flights"])
	var passengers: Variant = _as_int(payload["passenger_count"])
	var level: Variant = _as_int(payload["expansion_level"])
	var owned: Variant = _as_id_list(payload["owned_land"])
	var locked: Variant = _as_id_list(payload["locked_land"])
	var built: Variant = _as_id_list(payload["built_items"])
	var gates: Variant = _as_gates(payload["gates"])
	var runways: Variant = _as_runways(payload["runways"])

	for value in [
		airport_id,
		airport_name,
		balance,
		income,
		expenses,
		flights,
		passengers,
		level,
		owned,
		locked,
		built,
		gates,
		runways,
	]:
		if value == null:
			return null

	var valid: bool = (
		int(balance) >= 0
		and int(income) >= 0
		and int(expenses) >= 0
		and int(flights) >= 0
		and int(passengers) >= 0
		and int(level) >= 1
		and _status_ranges_ok(gates, runways)
	)
	return {
		"valid": valid,
		"airport_id": airport_id,
		"airport_name": airport_name,
		"balance": balance,
		"total_income": income,
		"total_expenses": expenses,
		"active_flights": flights,
		"passenger_count": passengers,
		"expansion_level": level,
		"owned_land": owned,
		"locked_land": locked,
		"built_items": built,
		"gates": gates,
		"runways": runways,
	}


## True when every gate and runway status is inside its enum. Their parsers only
## check the type, so an unknown number survives parsing and is refused here.
static func _status_ranges_ok(gates: Array, runways: Array) -> bool:
	for gate in gates:
		if gate.status < GateStateScript.Status.FREE or gate.status > GateStateScript.Status.LOCKED:
			return false
	for runway in runways:
		if (
			runway.status < RunwayStateScript.Status.OPEN
			or runway.status > RunwayStateScript.Status.MAINTENANCE
		):
			return false
	return true


## Builds a scratch state from parsed values. `null` when a setter refuses, so
## the caller can report [constant Status.INVALID_STATE] and leave the target
## untouched.
static func _build_state(values: Dictionary) -> Variant:
	var scratch = AirportStateScript.new()
	scratch.airport_id = StringName(values["airport_id"])
	scratch.airport_name = String(values["airport_name"])
	var accepted: bool = (
		scratch.set_financials(
			int(values["balance"]), int(values["total_income"]), int(values["total_expenses"])
		)
		and scratch.set_flight_activity(
			int(values["active_flights"]), int(values["passenger_count"])
		)
		and scratch.set_built_items(values["built_items"])
		and scratch.set_gates(values["gates"])
		and scratch.set_runways(values["runways"])
		and scratch.set_land(values["owned_land"], values["locked_land"], int(values["expansion_level"]))
	)
	if not accepted:
		return null
	return scratch


## Copies an already-validated state onto the target.
static func _copy_into(scratch: Variant, state: Variant) -> void:
	state.airport_id = scratch.airport_id
	state.airport_name = scratch.airport_name
	state.set_financials(scratch.balance, scratch.total_income, scratch.total_expenses)
	state.set_flight_activity(scratch.active_flights, scratch.passenger_count)
	state.set_built_items(scratch.built_items())
	state.set_gates(scratch.gates)
	state.set_runways(scratch.runways)
	state.set_land(scratch.owned_land(), scratch.locked_land(), scratch.expansion_level)


# --- Flight schedule ---------------------------------------------------------


## Payload for a [FlightSchedule]. Same version marker as the airport payload.
static func schedule_payload(schedule: Variant) -> Dictionary:
	return {"version": SAVE_VERSION, "flights": schedule.to_rows()}


## Writes [param schedule] to [param path].
static func save_schedule(schedule: Variant, path: String = SCHEDULE_PATH) -> int:
	if schedule == null:
		return Status.WRITE_FAILED
	return _write_payload(schedule_payload(schedule), path)


## Reads a saved schedule into [param schedule], with the same statuses as
## [method load_state]. The target schedule is only replaced when every row
## parses and validates.
static func load_schedule(schedule: Variant, path: String = SCHEDULE_PATH) -> int:
	if schedule == null:
		return Status.INVALID_STATE
	if not FileAccess.file_exists(path):
		return Status.MISSING
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return Status.CORRUPT
	if file.get_length() > MAX_FILE_BYTES:
		file.close()
		return Status.CORRUPT
	var text: String = file.get_as_text()
	file.close()
	return load_schedule_from_text(schedule, text)


## Same as [method load_schedule] but takes the file contents directly.
static func load_schedule_from_text(schedule: Variant, text: String) -> int:
	if schedule == null:
		return Status.INVALID_STATE
	var payload: Variant = _parse_saved_text(text)
	if payload == null:
		return Status.CORRUPT
	var version_status: int = _check_version(payload)
	if version_status != Status.SAVED:
		return version_status
	if not (payload.get("flights") is Array):
		return Status.CORRUPT
	var scratch = FlightScheduleScript.new()
	var problems: Array = []
	var accepted: bool = (
		scratch.parse(payload["flights"], problems) and schedule.parse(scratch.to_rows(), problems)
	)
	if not accepted:
		return Status.INVALID_STATE
	return Status.LOADED


## Parses saved text into a payload dictionary, `null` when it is not one.
static func _parse_saved_text(text: String) -> Variant:
	var parsed: Variant = str_to_var(text)
	if not (parsed is Dictionary):
		return null
	return parsed


## [constant Status.SAVED] when the payload version is the one this build writes,
## otherwise [constant Status.CORRUPT] or [constant Status.VERSION_MISMATCH].
static func _check_version(payload: Dictionary) -> int:
	var version: Variant = _as_int(payload.get("version"))
	if version == null:
		return Status.CORRUPT
	if int(version) != SAVE_VERSION:
		return Status.VERSION_MISMATCH
	return Status.SAVED


## Writes [param payload] to [param path] through a temporary file that is
## renamed over the old save, so a crash mid-write cannot destroy a good file.
static func _write_payload(payload: Dictionary, path: String) -> int:
	var temp_path: String = path + ".tmp"
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return Status.WRITE_FAILED
	file.store_string(var_to_str(payload))
	file.close()
	if not FileAccess.file_exists(temp_path):
		return Status.WRITE_FAILED
	if has_save(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var renamed: int = DirAccess.rename_absolute(
		ProjectSettings.globalize_path(temp_path), ProjectSettings.globalize_path(path)
	)
	if renamed != OK:
		return Status.WRITE_FAILED
	return Status.SAVED


## Integers only: `var_to_str` keeps them, but a hand-edited file may hold a
## float. Anything else (bool, string, null) is a parse failure.
static func _as_int(value: Variant) -> Variant:
	if value is int:
		return value
	if value is float and is_finite(float(value)):
		return int(value)
	return null


static func _as_string(value: Variant) -> Variant:
	if value is String or value is StringName:
		return String(value)
	return null


static func _as_id_list(value: Variant) -> Variant:
	if not (value is Array):
		return null
	var ids: Array = []
	for element in value:
		var text: Variant = _as_string(element)
		if text == null:
			return null
		ids.append(StringName(text))
	return ids


static func _as_gates(value: Variant) -> Variant:
	if not (value is Array):
		return null
	var gates: Array = []
	for row in value:
		if not (row is Dictionary):
			return null
		var status: Variant = _as_int(row.get("status"))
		var flight_id: Variant = _as_string(row.get("flight_id", ""))
		var aircraft_type: Variant = _as_string(row.get("aircraft_type", ""))
		if status == null or flight_id == null or aircraft_type == null:
			return null
		var gate = GateStateScript.new()
		gate.status = int(status)
		gate.flight_id = StringName(flight_id)
		gate.aircraft_type = StringName(aircraft_type)
		gates.append(gate)
	return gates


static func _as_runways(value: Variant) -> Variant:
	if not (value is Array):
		return null
	var runways: Array = []
	for row in value:
		if not (row is Dictionary):
			return null
		var display_name: Variant = _as_string(row.get("display_name", ""))
		var status: Variant = _as_int(row.get("status"))
		var active_flight: Variant = _as_string(row.get("active_flight_id", ""))
		if display_name == null or status == null or active_flight == null:
			return null
		var runway = RunwayStateScript.new()
		runway.display_name = String(display_name)
		runway.status = int(status)
		runway.active_flight_id = StringName(active_flight)
		runways.append(runway)
	return runways
