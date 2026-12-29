extends SceneTree

## Headless checks for the World scene structure and M2 path contracts.
## Run with:
##   godot --headless --path . --script res://tests/test_world_structure.gd

const WORLD_PATH := "res://scenes/world/World.tscn"
const WRAPPER_PATH := "res://scenes/AirportM2.tscn"
const WORLD_CHILDREN: Array[String] = [
	"Terrain", "Airfield", "Terminal", "Landside", "LandParcels", "Traffic", "Simulation", "CameraRig", "UI",
]

var _checks: int = 0
var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		print("FAIL: " + message)


func _check_vec(actual: Vector3, expected: Vector3, message: String) -> void:
	_check(actual.distance_to(expected) < 0.001, "%s (expected %s, got %s)" % [message, str(expected), str(actual)])


func _run() -> void:
	var world: Node3D = (load(WORLD_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(world)
	await process_frame

	_check(world.name == "World", "World root is named World")
	for child_name in WORLD_CHILDREN:
		_check(world.has_node(child_name), "World has child %s" % child_name)
	_check(world.find_child("FlightManager", true, false) != null, "Simulation/FlightManager is present")
	_check(world.find_child("Camera3D", true, false) != null, "CameraRig has a Camera3D")

	# M2 path and coordinate contracts.
	var airfield: Node3D = world.get_node("Airfield") as Node3D
	for path_name in ["Landing", "RunwayExit1", "TaxiIn1", "TaxiOut1", "RunwayExit2", "TaxiIn2", "TaxiOut2", "Takeoff"]:
		_check(airfield.has_node("Paths/" + path_name), "Airfield/Paths has %s" % path_name)
	_check_vec(airfield.get_node("Stand1").position, Vector3(18, 0.7, 12), "Stand1 is at (18, 0.7, 12)")
	_check_vec(airfield.get_node("Stand2").position, Vector3(-18, 0.7, 12), "Stand2 is at (-18, 0.7, 12)")

	var landing: Curve3D = (airfield.get_node("Paths/Landing") as Path3D).curve
	_check_vec(landing.get_point_position(0), Vector3(0, 8, -45), "Landing starts at (0, 8, -45)")
	_check_vec(landing.get_point_position(2), Vector3(0, 0.7, 12), "Landing ends at (0, 0.7, 12)")
	var takeoff: Curve3D = (airfield.get_node("Paths/Takeoff") as Path3D).curve
	_check_vec(takeoff.get_point_position(0), Vector3(0, 0.7, -30), "Takeoff starts at (0, 0.7, -30)")
	_check_vec(takeoff.get_point_position(2), Vector3(0, 10, 50), "Takeoff ends at (0, 10, 50)")
	var taxi_in_1: Curve3D = (airfield.get_node("Paths/TaxiIn1") as Path3D).curve
	_check_vec(taxi_in_1.get_point_position(0), Vector3(8, 0.7, 12), "TaxiIn1 starts at (8, 0.7, 12)")
	_check_vec(taxi_in_1.get_point_position(1), Vector3(18, 0.7, 12), "TaxiIn1 ends at gate 1")
	var taxi_out_2: Curve3D = (airfield.get_node("Paths/TaxiOut2") as Path3D).curve
	_check_vec(taxi_out_2.get_point_position(0), Vector3(-18, 0.7, 12), "TaxiOut2 starts at gate 2")
	_check_vec(taxi_out_2.get_point_position(2), Vector3(0, 0.7, -30), "TaxiOut2 ends at (0, 0.7, -30)")

	# The M2 entry scene wraps the World scene.
	var wrapper: Node3D = (load(WRAPPER_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(wrapper)
	await process_frame
	_check(wrapper.has_node("World/Simulation/FlightManager"), "AirportM2 wrapper holds World/Simulation/FlightManager")

	print("World structure checks: %d, failures: %d" % [_checks, _failures.size()])
	print("WORLD STRUCTURE: %s" % ("ALL PASS" if _failures.is_empty() else "FAIL"))
	world.queue_free()
	wrapper.queue_free()
	await process_frame
	quit(0 if _failures.is_empty() else 1)
