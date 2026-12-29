extends Node3D
class_name ManagementCamera

## Management-game camera rig for the world scene.
##
## It keeps the Camera3D child in perspective at a 35-45 degree field of view.
## The rig looks at a point on the ground (the focus) from a limited pitch
## (35-60 degrees), a limited yaw (+/-45 degrees) and a limited distance.
## All moves are smooth: input changes a target value, and _process eases the
## current value toward it.
##
## Controls:
## - Pan: W/A/S/D or arrow keys, middle or right mouse drag, one-finger drag.
## - Zoom: mouse wheel, two-finger pinch.
## - Rotate: Q/E, or two-finger twist. Yaw is limited.
## - Presets: keys 1-4, or call set_preset().

enum Preset {
	AIRPORT_OVERVIEW,
	TERMINAL_APRON,
	LANDSIDE_ENTRANCE,
	LAND_EXPANSION_OVERVIEW,
}

## Focus point on the ground, yaw and pitch in degrees, distance in metres.
const PRESETS: Dictionary = {
	Preset.AIRPORT_OVERVIEW: {"focus": Vector3(0.0, 0.0, 2.0), "yaw": 0.0, "pitch": 52.0, "distance": 96.0},
	Preset.TERMINAL_APRON: {"focus": Vector3(10.0, 0.0, 9.0), "yaw": -20.0, "pitch": 46.0, "distance": 55.0},
	Preset.LANDSIDE_ENTRANCE: {"focus": Vector3(0.0, 0.0, 26.0), "yaw": 0.0, "pitch": 45.0, "distance": 62.0},
	Preset.LAND_EXPANSION_OVERVIEW: {"focus": Vector3(0.0, 0.0, -4.0), "yaw": 28.0, "pitch": 58.0, "distance": 150.0},
}

@export var camera_path: NodePath = ^"Camera3D"
@export var start_preset: Preset = Preset.AIRPORT_OVERVIEW
@export_range(35.0, 45.0, 0.5) var field_of_view: float = 40.0
@export var min_pitch_degrees: float = 35.0
@export var max_pitch_degrees: float = 60.0
@export var min_yaw_degrees: float = -45.0
@export var max_yaw_degrees: float = 45.0
@export var min_distance: float = 30.0
@export var max_distance: float = 190.0
## Fraction of the current distance removed by one zoom step.
@export var zoom_step: float = 0.12
## Keyboard pan speed as a fraction of the current distance per second.
@export var key_pan_speed: float = 0.35
@export var rotate_speed_degrees: float = 50.0
@export var smooth_speed: float = 9.0
## World limits on the ground focus point (x, z), keeping the camera on the map.
@export var pan_bounds: Rect2 = Rect2(-170.0, -170.0, 340.0, 340.0)

var _camera: Camera3D
var _focus := Vector3.ZERO
var _target_focus := Vector3.ZERO
var _yaw := 0.0
var _target_yaw := 0.0
var _pitch := 50.0
var _target_pitch := 50.0
var _distance := 90.0
var _target_distance := 90.0
var _touches: Dictionary = {}
var _previous_two_touch_distance := 0.0
var _previous_two_touch_angle := 0.0


func _ready() -> void:
	_camera = get_node_or_null(camera_path) as Camera3D
	if _camera == null:
		push_error("ManagementCamera: Camera3D not found at %s" % camera_path)
		set_process(false)
		set_process_unhandled_input(false)
		return
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = field_of_view
	set_preset(start_preset, true)


func _process(delta: float) -> void:
	if _camera == null:
		return
	_handle_keyboard(delta)
	var weight: float = 1.0 - exp(-smooth_speed * delta)
	_focus = _focus.lerp(_target_focus, weight)
	_yaw = lerpf(_yaw, _target_yaw, weight)
	_pitch = lerpf(_pitch, _target_pitch, weight)
	_distance = lerpf(_distance, _target_distance, weight)
	_apply_camera()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1:
				set_preset(Preset.AIRPORT_OVERVIEW)
			KEY_2:
				set_preset(Preset.TERMINAL_APRON)
			KEY_3:
				set_preset(Preset.LANDSIDE_ENTRANCE)
			KEY_4:
				set_preset(Preset.LAND_EXPANSION_OVERVIEW)
	elif event is InputEventMouseMotion:
		if event.button_mask & (MOUSE_BUTTON_MASK_MIDDLE | MOUSE_BUTTON_MASK_RIGHT):
			pan_screen(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(1.0 - zoom_step)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.0 + zoom_step)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
		_reset_two_touch_reference()
	elif event is InputEventScreenDrag:
		_touches[event.index] = event.position
		if _touches.size() == 1:
			pan_screen(event.relative)
		elif _touches.size() >= 2:
			_handle_two_finger_gesture()


# --- Public controls ---------------------------------------------------------


## Moves the camera to a named preset. With instant = true it does not ease.
func set_preset(preset: Preset, instant: bool = false) -> void:
	if not PRESETS.has(preset):
		return
	var data: Dictionary = PRESETS[preset]
	_target_focus = data["focus"]
	_target_yaw = clampf(float(data["yaw"]), min_yaw_degrees, max_yaw_degrees)
	_target_pitch = clampf(float(data["pitch"]), min_pitch_degrees, max_pitch_degrees)
	_target_distance = clampf(float(data["distance"]), min_distance, max_distance)
	_clamp_focus()
	if instant:
		_focus = _target_focus
		_yaw = _target_yaw
		_pitch = _target_pitch
		_distance = _target_distance
		_apply_camera()


## Multiplies the zoom distance. A factor below 1 zooms in, above 1 zooms out.
func zoom_by(factor: float) -> void:
	if factor <= 0.0:
		return
	_target_distance = clampf(_target_distance * factor, min_distance, max_distance)


## Pans the focus point on the ground (y is ignored) and keeps it on the map.
func pan_world(offset: Vector3) -> void:
	_target_focus += Vector3(offset.x, 0.0, offset.z)
	_clamp_focus()


## Rotates the view around the focus. Yaw is limited to the allowed range.
func rotate_yaw_by(degrees: float) -> void:
	_target_yaw = clampf(_target_yaw + degrees, min_yaw_degrees, max_yaw_degrees)


## Pans by a screen-space drag delta in pixels, for mouse drag and touch drag.
func pan_screen(relative: Vector2) -> void:
	if _camera == null:
		return
	var yaw_rad: float = deg_to_rad(_yaw)
	var forward := Vector3(-sin(yaw_rad), 0.0, -cos(yaw_rad))
	var right := Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad))
	var viewport_height: float = maxf(float(get_viewport().get_visible_rect().size.y), 1.0)
	var world_per_pixel: float = 2.0 * _distance * tan(deg_to_rad(field_of_view) * 0.5) / viewport_height
	var offset: Vector3 = (-right * relative.x + forward * relative.y) * world_per_pixel
	pan_world(offset)


func get_camera() -> Camera3D:
	return _camera


func get_focus() -> Vector3:
	return _focus


func get_target_focus() -> Vector3:
	return _target_focus


func get_yaw_degrees() -> float:
	return _yaw


func get_target_yaw_degrees() -> float:
	return _target_yaw


func get_pitch_degrees() -> float:
	return _pitch


func get_target_pitch_degrees() -> float:
	return _target_pitch


func get_distance() -> float:
	return _distance


func get_target_distance() -> float:
	return _target_distance


# --- Input helpers -----------------------------------------------------------


func _handle_keyboard(delta: float) -> void:
	var pan_forward: float = 0.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		pan_forward += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		pan_forward -= 1.0
	var pan_right: float = 0.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		pan_right += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		pan_right -= 1.0
	if pan_forward != 0.0 or pan_right != 0.0:
		var yaw_rad: float = deg_to_rad(_target_yaw)
		var forward := Vector3(-sin(yaw_rad), 0.0, -cos(yaw_rad))
		var right := Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad))
		var move: Vector3 = (forward * pan_forward + right * pan_right) * _target_distance * key_pan_speed * delta
		pan_world(move)
	var rotate_direction: float = 0.0
	if Input.is_key_pressed(KEY_E):
		rotate_direction += 1.0
	if Input.is_key_pressed(KEY_Q):
		rotate_direction -= 1.0
	if rotate_direction != 0.0:
		rotate_yaw_by(rotate_direction * rotate_speed_degrees * delta)


func _handle_two_finger_gesture() -> void:
	var keys: Array = _touches.keys()
	keys.sort()
	var first: Vector2 = _touches[keys[0]]
	var second: Vector2 = _touches[keys[1]]
	var vector: Vector2 = second - first
	var current_distance: float = vector.length()
	var current_angle: float = vector.angle()
	if _previous_two_touch_distance > 0.0 and current_distance > 0.01:
		zoom_by(_previous_two_touch_distance / current_distance)
		var angle_delta: float = wrapf(current_angle - _previous_two_touch_angle, -PI, PI)
		rotate_yaw_by(rad_to_deg(angle_delta))
	_previous_two_touch_distance = current_distance
	_previous_two_touch_angle = current_angle


func _reset_two_touch_reference() -> void:
	_previous_two_touch_distance = 0.0
	_previous_two_touch_angle = 0.0


# --- Internals ---------------------------------------------------------------


func _clamp_focus() -> void:
	_target_focus.y = 0.0
	_target_focus.x = clampf(
		_target_focus.x, pan_bounds.position.x, pan_bounds.position.x + pan_bounds.size.x
	)
	_target_focus.z = clampf(
		_target_focus.z, pan_bounds.position.y, pan_bounds.position.y + pan_bounds.size.y
	)


func _apply_camera() -> void:
	if _camera == null:
		return
	var yaw_rad: float = deg_to_rad(_yaw)
	var pitch_rad: float = deg_to_rad(_pitch)
	var horizontal: float = cos(pitch_rad) * _distance
	var offset := Vector3(
		sin(yaw_rad) * horizontal,
		sin(pitch_rad) * _distance,
		cos(yaw_rad) * horizontal
	)
	_camera.global_position = _focus + offset
	_camera.look_at(_focus, Vector3.UP)
