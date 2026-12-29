extends SceneTree

## Headless checks for the management camera rig.
## Run with:
##   godot --headless --path . --script res://tests/test_camera_rig.gd

const RIG_PATH := "res://scenes/camera/CameraRig.tscn"
const PITCH_MIN := 35.0
const PITCH_MAX := 60.0
const FOV_MIN := 35.0
const FOV_MAX := 45.0

var _checks: int = 0
var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		print("FAIL: " + message)


func _camera_pitch_degrees(camera: Camera3D) -> float:
	var forward: Vector3 = -camera.global_transform.basis.z
	return rad_to_deg(atan2(-forward.y, Vector2(forward.x, forward.z).length()))


func _run() -> void:
	var rig: ManagementCamera = (load(RIG_PATH) as PackedScene).instantiate() as ManagementCamera
	root.add_child(rig)
	await process_frame
	var camera: Camera3D = rig.get_camera()

	_check(camera.projection == Camera3D.PROJECTION_PERSPECTIVE, "camera uses perspective projection")
	_check(camera.fov >= FOV_MIN and camera.fov <= FOV_MAX, "FOV is inside 35-45 (got %.1f)" % camera.fov)
	_check(rig.get_pitch_degrees() >= PITCH_MIN and rig.get_pitch_degrees() <= PITCH_MAX, "start pitch is inside 35-60")
	_check(_camera_pitch_degrees(camera) >= PITCH_MIN and _camera_pitch_degrees(camera) <= PITCH_MAX, "camera looks down 35-60 degrees (got %.1f)" % _camera_pitch_degrees(camera))

	# Presets: each one frames a different point and stays inside the limits.
	var seen_focus: Array[Vector3] = []
	for preset in [
		ManagementCamera.Preset.AIRPORT_OVERVIEW,
		ManagementCamera.Preset.TERMINAL_APRON,
		ManagementCamera.Preset.LANDSIDE_ENTRANCE,
		ManagementCamera.Preset.LAND_EXPANSION_OVERVIEW,
	]:
		rig.set_preset(preset, true)
		await process_frame
		var pitch: float = _camera_pitch_degrees(camera)
		_check(pitch >= PITCH_MIN - 0.01 and pitch <= PITCH_MAX + 0.01, "preset %d pitch inside 35-60 (got %.1f)" % [preset, pitch])
		_check(rig.get_yaw_degrees() >= rig.min_yaw_degrees - 0.01 and rig.get_yaw_degrees() <= rig.max_yaw_degrees + 0.01, "preset %d yaw inside limits" % preset)
		_check(rig.get_distance() >= rig.min_distance and rig.get_distance() <= rig.max_distance, "preset %d distance inside limits" % preset)
		seen_focus.append(rig.get_focus())
	var all_different: bool = true
	for i in seen_focus.size():
		for j in range(i + 1, seen_focus.size()):
			if seen_focus[i].distance_to(seen_focus[j]) < 1.0:
				all_different = false
	_check(all_different, "each preset has its own focus point")

	# Zoom is clamped and smooth (one frame does not jump to the target).
	rig.set_preset(ManagementCamera.Preset.AIRPORT_OVERVIEW, true)
	await process_frame
	var before: float = rig.get_distance()
	rig.zoom_by(0.8)
	var target: float = rig.get_target_distance()
	await process_frame
	_check(rig.get_distance() < before, "zoom in moves the distance down")
	_check(rig.get_distance() > target, "zoom eases toward the target instead of jumping")
	rig.zoom_by(0.0001)
	_check(rig.get_target_distance() >= rig.min_distance, "zoom in is limited to min_distance")
	rig.zoom_by(100000.0)
	_check(rig.get_target_distance() <= rig.max_distance, "zoom out is limited to max_distance")

	# Rotation is limited.
	rig.rotate_yaw_by(500.0)
	_check(rig.get_target_yaw_degrees() <= rig.max_yaw_degrees, "yaw is limited on the right")
	rig.rotate_yaw_by(-1000.0)
	_check(rig.get_target_yaw_degrees() >= rig.min_yaw_degrees, "yaw is limited on the left")

	# Pan stays inside the map bounds.
	rig.pan_world(Vector3(1000.0, 0.0, 1000.0))
	var target_focus: Vector3 = rig.get_target_focus()
	_check(target_focus.x <= rig.pan_bounds.position.x + rig.pan_bounds.size.x, "focus x stays inside map bounds")
	_check(target_focus.z <= rig.pan_bounds.position.y + rig.pan_bounds.size.y, "focus z stays inside map bounds")
	rig.pan_world(Vector3(-1000.0, 0.0, -1000.0))
	target_focus = rig.get_target_focus()
	_check(target_focus.x >= rig.pan_bounds.position.x, "focus x stays above the lower bound")
	_check(target_focus.z >= rig.pan_bounds.position.y, "focus z stays above the lower bound")

	print("Camera rig checks: %d, failures: %d" % [_checks, _failures.size()])
	print("CAMERA RIG: %s" % ("ALL PASS" if _failures.is_empty() else "FAIL"))
	rig.queue_free()
	await process_frame
	quit(0 if _failures.is_empty() else 1)
