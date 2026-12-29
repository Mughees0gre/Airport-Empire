class_name AirportNpcAgent
extends CharacterBody3D
## Modular, lightweight airport NPC.
##
## The agent follows an authored AirportNpcRouteGraph, direct Vector3
## destinations, or another agent (for tidy groups). It implements idle,
## walking, waiting and turning states, local separation, obstacle-circle
## avoidance and distance-based activity reduction. CharacterBody3D gives
## the host scene an optional collision body while the authored routes keep
## people out of buildings in normal use.

enum Role {
    PASSENGER,
    VISITOR,
    GROUND_CREW,
    SECURITY,
    MAINTENANCE,
    CLEANING,
}

enum BehaviorState {
    IDLE,
    WALKING,
    WAITING,
    TURNING,
    FOLLOWING,
}

enum ActivityMode {
    FULL,
    REDUCED,
    FROZEN,
}

signal state_changed(new_state: BehaviorState)
signal destination_reached(point_id: StringName)

@export_group("Identity and appearance")
@export var profile: AirportNpcProfile
@export var role: Role = Role.PASSENGER
@export var skin_color: Color = Color(0.76, 0.56, 0.42)
@export var hair_color: Color = Color(0.16, 0.11, 0.08)
@export var shirt_color: Color = Color(0.22, 0.38, 0.62)
@export var pants_color: Color = Color(0.18, 0.20, 0.26)
@export var shoe_color: Color = Color(0.10, 0.10, 0.11)
@export var vest_color: Color = Color(0.85, 0.72, 0.08)
@export var cap_color: Color = Color(0.12, 0.16, 0.30)
@export var luggage_color: Color = Color(0.55, 0.16, 0.14)
@export var height_scale: float = 1.0
@export var hair_style: int = 0
@export var cap_enabled: bool = false
@export var hivis_enabled: bool = false
@export var badge_enabled: bool = false
@export var backpack_enabled: bool = false
@export var has_luggage: bool = false

@export_group("Movement")
@export var walk_speed: float = 1.25
@export var turn_speed_degrees: float = 210.0
@export var idle_min_seconds: float = 1.2
@export var idle_max_seconds: float = 3.2
@export var arrival_radius: float = 0.38
@export var separation_radius: float = 0.78
@export var separation_strength: float = 1.35
@export var obstacle_avoidance_enabled: bool = true

@export_group("Route behaviour")
@export var route_graph_path: NodePath
@export var start_point_id: StringName = &""
@export var current_point_id: StringName = &""
@export var destination_point_ids: Array[StringName] = []
@export var sequential_destinations: bool = true
@export var loop_destinations: bool = true
@export var follow_target_path: NodePath
@export var follow_offset: Vector3 = Vector3.ZERO
@export var follow_distance: float = 0.45

@export_group("Performance")
@export var activity_mode: ActivityMode = ActivityMode.FULL
@export var auto_activity_management: bool = true
@export var full_activity_distance: float = 55.0
@export var reduced_activity_distance: float = 95.0
@export var random_seed_value: int = 0

@onready var _visual_root: Node3D = $VisualRoot
@onready var _body_root: Node3D = $VisualRoot/BodyRoot
@onready var _head_pivot: Node3D = $VisualRoot/BodyRoot/HeadPivot
@onready var _shoulder_l: Node3D = $VisualRoot/BodyRoot/ShoulderL
@onready var _shoulder_r: Node3D = $VisualRoot/BodyRoot/ShoulderR
@onready var _elbow_l: Node3D = $VisualRoot/BodyRoot/ShoulderL/ElbowL
@onready var _elbow_r: Node3D = $VisualRoot/BodyRoot/ShoulderR/ElbowR
@onready var _hip_l: Node3D = $VisualRoot/BodyRoot/HipL
@onready var _hip_r: Node3D = $VisualRoot/BodyRoot/HipR
@onready var _knee_l: Node3D = $VisualRoot/BodyRoot/HipL/KneeL
@onready var _knee_r: Node3D = $VisualRoot/BodyRoot/HipR/KneeR
@onready var _luggage_root: Node3D = $VisualRoot/LuggageRoot

var _rng := RandomNumberGenerator.new()
var _state: BehaviorState = BehaviorState.IDLE
var _state_time: float = 0.0
var _state_duration: float = 1.0
var _after_turn_state: BehaviorState = BehaviorState.WALKING
var _turn_target_yaw: float = 0.0
var _turn_duration: float = 0.35
var _current_yaw: float = 0.0
var _current_speed: float = 1.25
var _speed_blend: float = 0.0
var _phase_offset: float = 0.0
var _anim_phase: float = 0.0
var _elapsed: float = 0.0
var _physics_frame: int = 0

var _route_graph: Node3D
var _route: Array[StringName] = []
var _route_index: int = 0
var _current_destination: StringName = &""
var _destination_index: int = 0
var _direct_targets: Array[Vector3] = []
var _direct_index: int = 0
var _current_direct_target: Vector3 = Vector3.ZERO
var _has_direct_target: bool = false
var _fallback_target: Vector3 = Vector3.ZERO
var _has_fallback_target: bool = false
var _follow_target: Node3D
var _peers: Array[Node3D] = []
var _obstacles: Array[Node3D] = []
var _peer_refresh_timer: float = 0.0
var _obstacle_refresh_timer: float = 0.0
var _standalone_activity_timer: float = 0.0
var _manager_controlled: bool = false
var _deferred_start_done: bool = false


func _ready() -> void:
    add_to_group("npc_agents")
    _rng.seed = random_seed_value if random_seed_value != 0 else int(hash(name))
    _phase_offset = _rng.randf_range(0.0, TAU)
    _anim_phase = _phase_offset
    _current_yaw = rotation.y
    if profile != null:
        _apply_profile(profile)
    _apply_role_defaults()
    apply_appearance()
    _find_route_graph()
    _find_follow_target()
    _refresh_obstacles()
    if _follow_target != null:
        _set_state(BehaviorState.FOLLOWING)
    call_deferred("_start_behavior_deferred")


func _process(delta: float) -> void:
    if _manager_controlled or not auto_activity_management:
        return
    _standalone_activity_timer -= delta
    if _standalone_activity_timer > 0.0:
        return
    _standalone_activity_timer = 0.5
    _update_standalone_activity()


# --------------------------------------------------------------------------
# Public setup API (used by AirportNpcPopulationManager and by host scenes)
# --------------------------------------------------------------------------

func set_route_graph(graph: Node3D) -> void:
    _route_graph = graph
    if is_inside_tree() and not destination_point_ids.is_empty():
        if current_point_id == &"":
            current_point_id = _get_nearest_graph_point_id()
        _start_behavior()


func set_destination_points(points: Array[StringName], sequential: bool = true, loop: bool = true) -> void:
    destination_point_ids = points.duplicate()
    sequential_destinations = sequential
    loop_destinations = loop
    _destination_index = 0
    _has_fallback_target = false
    _route.clear()
    _route_index = 0
    if is_inside_tree():
        _start_behavior()


func set_direct_destinations(points: Array[Vector3], loop: bool = true) -> void:
    _direct_targets = points.duplicate()
    loop_destinations = loop
    _direct_index = 0
    _route.clear()
    _route_index = 0
    _has_fallback_target = false
    if is_inside_tree():
        _begin_next_direct_journey()


func set_follow_target(target: Node3D, offset: Vector3 = Vector3.ZERO) -> void:
    _follow_target = target
    follow_offset = offset
    if target != null:
        _set_state(BehaviorState.FOLLOWING)


func set_peers(peers: Array) -> void:
    _peers.clear()
    for peer in peers:
        if peer is Node3D and peer != self:
            _peers.append(peer as Node3D)


func set_obstacles(obstacles: Array) -> void:
    _obstacles.clear()
    for obstacle in obstacles:
        if obstacle is Node3D:
            _obstacles.append(obstacle as Node3D)


func set_activity_mode(mode: int, manager_controlled: bool = false) -> void:
    if manager_controlled:
        _manager_controlled = true
    var new_mode := mode as ActivityMode
    if activity_mode == new_mode:
        return
    activity_mode = new_mode
    if activity_mode == ActivityMode.FROZEN:
        velocity = Vector3.ZERO
        set_physics_process(false)
        _reset_pose()
    else:
        set_physics_process(true)


func snap_to_route_point(point_id: StringName) -> bool:
    _find_route_graph()
    if _route_graph == null or not _route_graph.has_method("get_point_position"):
        return false
    var point_position: Vector3 = _route_graph.call("get_point_position", point_id, global_position)
    global_position = point_position
    current_point_id = point_id
    return true


func get_behavior_state() -> BehaviorState:
    return _state


func get_behavior_state_name() -> String:
    match _state:
        BehaviorState.IDLE:
            return "idle"
        BehaviorState.WALKING:
            return "walking"
        BehaviorState.WAITING:
            return "waiting"
        BehaviorState.TURNING:
            return "turning"
        BehaviorState.FOLLOWING:
            return "following"
    return "unknown"


func get_role_name() -> String:
    match role:
        Role.PASSENGER:
            return "passenger"
        Role.VISITOR:
            return "visitor"
        Role.GROUND_CREW:
            return "ground_crew"
        Role.SECURITY:
            return "security"
        Role.MAINTENANCE:
            return "maintenance"
        Role.CLEANING:
            return "cleaning"
    return "passenger"


func get_current_point_id() -> StringName:
    return current_point_id


func get_current_destination_id() -> StringName:
    return _current_destination


func get_facing_yaw() -> float:
    return _current_yaw


func is_moving() -> bool:
    var flat_velocity := velocity
    flat_velocity.y = 0.0
    return flat_velocity.length() > 0.08


# --------------------------------------------------------------------------
# Appearance
# --------------------------------------------------------------------------

func apply_appearance() -> void:
    if _visual_root == null:
        return
    _visual_root.scale = Vector3.ONE * clampf(height_scale, 0.82, 1.12)

    _set_part_color("VisualRoot/BodyRoot/Torso", shirt_color, 0.82)
    _set_part_color("VisualRoot/BodyRoot/Pelvis", pants_color, 0.9)
    _set_part_color("VisualRoot/BodyRoot/ShoulderL/UpperArmL", shirt_color, 0.82)
    _set_part_color("VisualRoot/BodyRoot/ShoulderR/UpperArmR", shirt_color, 0.82)
    _set_part_color("VisualRoot/BodyRoot/ShoulderL/ElbowL/ForearmL", skin_color, 0.72)
    _set_part_color("VisualRoot/BodyRoot/ShoulderR/ElbowR/ForearmR", skin_color, 0.72)
    _set_part_color("VisualRoot/BodyRoot/ShoulderL/ElbowL/HandL", skin_color, 0.72)
    _set_part_color("VisualRoot/BodyRoot/ShoulderR/ElbowR/HandR", skin_color, 0.72)
    _set_part_color("VisualRoot/BodyRoot/HeadPivot/Neck", skin_color, 0.72)
    _set_part_color("VisualRoot/BodyRoot/HeadPivot/Head", skin_color, 0.68)
    _set_part_color("VisualRoot/BodyRoot/HeadPivot/Hair", hair_color, 0.92)
    _set_part_color("VisualRoot/BodyRoot/HeadPivot/HairBun", hair_color, 0.92)
    _set_part_color("VisualRoot/BodyRoot/HeadPivot/CapRoot/CapTop", cap_color, 0.78)
    _set_part_color("VisualRoot/BodyRoot/HeadPivot/CapRoot/CapBrim", cap_color, 0.78)
    _set_part_color("VisualRoot/BodyRoot/HipL/ThighL", pants_color, 0.9)
    _set_part_color("VisualRoot/BodyRoot/HipR/ThighR", pants_color, 0.9)
    _set_part_color("VisualRoot/BodyRoot/HipL/KneeL/ShinL", pants_color, 0.9)
    _set_part_color("VisualRoot/BodyRoot/HipR/KneeR/ShinR", pants_color, 0.9)
    _set_part_color("VisualRoot/BodyRoot/HipL/KneeL/ShoeL", shoe_color, 0.65)
    _set_part_color("VisualRoot/BodyRoot/HipR/KneeR/ShoeR", shoe_color, 0.65)
    _set_part_color("VisualRoot/BodyRoot/Vest", vest_color, 0.58)
    _set_part_color("VisualRoot/BodyRoot/ReflectiveStripe", Color(0.82, 0.85, 0.86), 0.35, 0.45)
    _set_part_color("VisualRoot/BodyRoot/Badge", Color(0.9, 0.91, 0.92), 0.4, 0.35)
    _set_part_color("VisualRoot/BodyRoot/Backpack", pants_color.darkened(0.12), 0.9)
    _set_part_color("VisualRoot/LuggageRoot/Suitcase", luggage_color, 0.62)
    _set_part_color("VisualRoot/LuggageRoot/HandleL", Color(0.55, 0.57, 0.60), 0.4, 0.6)
    _set_part_color("VisualRoot/LuggageRoot/HandleR", Color(0.55, 0.57, 0.60), 0.4, 0.6)
    _set_part_color("VisualRoot/LuggageRoot/WheelL", shoe_color, 0.6)
    _set_part_color("VisualRoot/LuggageRoot/WheelR", shoe_color, 0.6)

    _set_part_visible("VisualRoot/BodyRoot/Vest", hivis_enabled)
    _set_part_visible("VisualRoot/BodyRoot/ReflectiveStripe", hivis_enabled)
    _set_part_visible("VisualRoot/BodyRoot/Badge", badge_enabled)
    _set_part_visible("VisualRoot/BodyRoot/Backpack", backpack_enabled)
    _set_part_visible("VisualRoot/BodyRoot/HeadPivot/CapRoot", cap_enabled)
    _set_part_visible("VisualRoot/LuggageRoot", has_luggage)

    var hair := get_node_or_null("VisualRoot/BodyRoot/HeadPivot/Hair") as MeshInstance3D
    var bun := get_node_or_null("VisualRoot/BodyRoot/HeadPivot/HairBun") as MeshInstance3D
    if hair != null:
        hair.visible = hair_style != 3
        match hair_style:
            1:
                hair.scale = Vector3(1.02, 0.74, 1.04)
                hair.position = Vector3(0.0, 0.20, 0.035)
            2:
                hair.scale = Vector3(0.98, 0.86, 1.0)
                hair.position = Vector3(0.0, 0.21, 0.045)
            _:
                hair.scale = Vector3(0.98, 0.82, 1.02)
                hair.position = Vector3(0.0, 0.205, 0.028)
    if bun != null:
        bun.visible = hair_style == 2 and not cap_enabled


func _apply_profile(value: AirportNpcProfile) -> void:
    if value == null:
        return
    profile = value
    role = value.role
    skin_color = value.skin_color
    hair_color = value.hair_color
    shirt_color = value.shirt_color
    pants_color = value.pants_color
    shoe_color = value.shoe_color
    vest_color = value.vest_color
    cap_color = value.cap_color
    luggage_color = value.luggage_color
    height_scale = value.height_scale
    hair_style = value.hair_style
    cap_enabled = value.cap_enabled
    hivis_enabled = value.hivis_enabled
    badge_enabled = value.badge_enabled
    backpack_enabled = value.backpack_enabled
    has_luggage = value.luggage_enabled
    if value.walk_speed > 0.0:
        walk_speed = value.walk_speed
    if value.seed_value != 0:
        random_seed_value = value.seed_value
        _rng.seed = value.seed_value


func _apply_role_defaults() -> void:
    if _current_speed <= 0.0:
        _current_speed = walk_speed
    match role:
        Role.PASSENGER:
            _current_speed = walk_speed if walk_speed > 0.0 else 1.32
            if profile == null:
                has_luggage = has_luggage
        Role.VISITOR:
            _current_speed = walk_speed if walk_speed > 0.0 else 1.12
        Role.GROUND_CREW:
            _current_speed = walk_speed if walk_speed > 0.0 else 1.48
            hivis_enabled = true
            cap_enabled = true
        Role.SECURITY:
            _current_speed = walk_speed if walk_speed > 0.0 else 1.22
            cap_enabled = true
            badge_enabled = true
        Role.MAINTENANCE:
            _current_speed = walk_speed if walk_speed > 0.0 else 1.28
            hivis_enabled = true
            cap_enabled = true
        Role.CLEANING:
            _current_speed = walk_speed if walk_speed > 0.0 else 1.05
            cap_enabled = true
    # Small deterministic variation prevents a whole group marching in sync.
    _current_speed *= _rng.randf_range(0.92, 1.08)


# --------------------------------------------------------------------------
# Behaviour
# --------------------------------------------------------------------------

func _start_behavior() -> void:
    _deferred_start_done = true
    if not is_inside_tree():
        return
    if _follow_target != null and is_instance_valid(_follow_target):
        _set_state(BehaviorState.FOLLOWING)
        return
    if not destination_point_ids.is_empty():
        if _choose_next_destination():
            return
    if not _direct_targets.is_empty():
        _begin_next_direct_journey()
        return
    _begin_idle()


func _start_behavior_deferred() -> void:
    if _deferred_start_done:
        return
    _start_behavior()

func _choose_next_destination() -> bool:
    if destination_point_ids.is_empty():
        return false
    _find_route_graph()
    if current_point_id == &"" and _route_graph != null:
        current_point_id = _get_nearest_graph_point_id()

    var attempts := mini(destination_point_ids.size(), 4)
    for _attempt in attempts:
        var candidate: StringName
        if sequential_destinations:
            if _destination_index >= destination_point_ids.size():
                if not loop_destinations:
                    return false
                _destination_index = 0
            candidate = destination_point_ids[_destination_index]
            _destination_index += 1
        else:
            candidate = destination_point_ids[_rng.randi_range(0, destination_point_ids.size() - 1)]
        if candidate == current_point_id and destination_point_ids.size() > 1:
            continue
        _current_destination = candidate
        if _plan_route_to(candidate):
            return true
    return false


func _plan_route_to(destination_id: StringName) -> bool:
    _find_route_graph()
    _route.clear()
    _route_index = 0
    _has_fallback_target = false
    if _route_graph != null and _route_graph.has_method("find_route"):
        if current_point_id == &"":
            current_point_id = _get_nearest_graph_point_id()
        var raw_route: Array = _route_graph.call("find_route", current_point_id, destination_id)
        for item in raw_route:
            _route.append(item as StringName)
        if _route.size() >= 2:
            _route_index = 1 if _route[0] == current_point_id else 0
            _face_route_target_then_walk()
            return true
        if _route.size() == 1:
            current_point_id = destination_id
            _finish_journey()
            return true
    if _route_graph != null and _route_graph.has_method("get_point_position"):
        var fallback: Vector3 = _route_graph.call("get_point_position", destination_id, global_position)
        if fallback != global_position:
            _fallback_target = fallback
            _has_fallback_target = true
            _face_point_then_walk(fallback)
            return true
    return false


func _begin_next_direct_journey() -> bool:
    if _direct_targets.is_empty():
        _begin_idle()
        return false
    if _direct_index >= _direct_targets.size():
        if not loop_destinations:
            _begin_idle()
            return false
        _direct_index = 0
    _current_direct_target = _direct_targets[_direct_index]
    _has_direct_target = true
    _has_fallback_target = false
    _route.clear()
    _face_point_then_walk(_current_direct_target)
    return true


func _face_route_target_then_walk() -> void:
    var target_info := _get_current_target()
    if bool(target_info.get("ok", false)):
        _face_point_then_walk(target_info["position"] as Vector3)
    else:
        _set_state(BehaviorState.WALKING)


func _face_point_then_walk(target_position: Vector3) -> void:
    var to_target := target_position - global_position
    to_target.y = 0.0
    if to_target.length() < 0.35:
        _set_state(BehaviorState.WALKING)
        return
    var desired_yaw := _yaw_for_direction(to_target)
    var difference := absf(angle_difference(_current_yaw, desired_yaw))
    if difference > deg_to_rad(72.0):
        _turn_target_yaw = desired_yaw
        _turn_duration = clampf(difference / deg_to_rad(maxf(turn_speed_degrees, 1.0)), 0.18, 0.85)
        _after_turn_state = BehaviorState.WALKING
        _set_state(BehaviorState.TURNING)
    else:
        _set_state(BehaviorState.WALKING)


func _physics_process(delta: float) -> void:
    if activity_mode == ActivityMode.FROZEN:
        return
    _elapsed += delta
    _physics_frame += 1
    var effective_delta := delta
    if activity_mode == ActivityMode.REDUCED and _physics_frame % 3 != 0:
        return
    if activity_mode == ActivityMode.REDUCED:
        effective_delta = delta * 3.0

    _peer_refresh_timer -= effective_delta
    if _peers.is_empty() and _peer_refresh_timer <= 0.0:
        _peer_refresh_timer = 0.75
        set_peers(get_tree().get_nodes_in_group("npc_agents"))
    _obstacle_refresh_timer -= effective_delta
    if obstacle_avoidance_enabled and _obstacle_refresh_timer <= 0.0:
        _obstacle_refresh_timer = 2.0
        _refresh_obstacles()

    _update_behavior(effective_delta)
    _animate_visual(effective_delta)


func _update_behavior(delta: float) -> void:
    _state_time += delta
    match _state:
        BehaviorState.IDLE, BehaviorState.WAITING:
            velocity = Vector3.ZERO
            if _state_time >= _state_duration:
                _on_rest_finished()
        BehaviorState.TURNING:
            velocity = Vector3.ZERO
            _rotate_towards_yaw(_turn_target_yaw, delta)
            if _state_time >= _turn_duration or absf(angle_difference(_current_yaw, _turn_target_yaw)) < 0.08:
                _set_state(_after_turn_state)
        BehaviorState.WALKING:
            _update_walking(delta)
        BehaviorState.FOLLOWING:
            _update_following(delta)


func _update_walking(delta: float) -> void:
    var target_info := _get_current_target()
    if not bool(target_info.get("ok", false)):
        _finish_journey()
        return
    var target_position := target_info["position"] as Vector3
    var target_id := target_info.get("point_id", &"") as StringName
    var to_target := target_position - global_position
    to_target.y = 0.0
    var distance := to_target.length()
    var arrival_limit := maxf(arrival_radius, _current_speed * delta * 1.35)

    if distance <= arrival_limit:
        if target_id != &"":
            current_point_id = target_id
        _route_index += 1
        if _route_index >= _route.size() and not _has_direct_target and not _has_fallback_target:
            _finish_journey()
            return
        if _has_fallback_target:
            _has_fallback_target = false
            if _current_destination != &"":
                current_point_id = _current_destination
            _finish_journey()
            return
        if _has_direct_target:
            _direct_index += 1
            _has_direct_target = false
            _finish_journey()
            return
        # Continue to the next point on the planned route. A sharp corner
        # becomes a brief, readable turn-in-place instead of a snap.
        var next_info := _get_current_target()
        if bool(next_info.get("ok", false)):
            _face_point_then_walk(next_info["position"] as Vector3)
        return

    var desired_velocity := _get_steering_velocity(target_position, delta)
    velocity = velocity.lerp(desired_velocity, clampf(delta * 7.0, 0.0, 1.0))
    move_and_slide()
    _rotate_towards_yaw(_yaw_for_direction(to_target), delta)


func _update_following(delta: float) -> void:
    if _follow_target == null or not is_instance_valid(_follow_target):
        _follow_target = null
        _start_behavior()
        return
    var leader_yaw := 0.0
    if _follow_target.has_method("get_facing_yaw"):
        leader_yaw = float(_follow_target.call("get_facing_yaw"))
    var offset_world := Basis(Vector3.UP, leader_yaw) * follow_offset
    var target_position := _follow_target.global_position + offset_world
    var to_target := target_position - global_position
    to_target.y = 0.0
    var distance := to_target.length()

    if distance > follow_distance:
        var desired_velocity := _get_steering_velocity(target_position, delta)
        velocity = velocity.lerp(desired_velocity, clampf(delta * 7.0, 0.0, 1.0))
        move_and_slide()
        _rotate_towards_yaw(_yaw_for_direction(to_target), delta)
        if _state != BehaviorState.FOLLOWING:
            _set_state(BehaviorState.FOLLOWING)
    else:
        velocity = Vector3.ZERO
        var leader_direction := _follow_target.global_position - global_position
        leader_direction.y = 0.0
        if leader_direction.length() > 0.25:
            _rotate_towards_yaw(_yaw_for_direction(leader_direction), delta * 0.55)


func _finish_journey() -> void:
    velocity = Vector3.ZERO
    destination_reached.emit(_current_destination)
    _has_direct_target = false
    _has_fallback_target = false
    _route.clear()
    _route_index = 0

    var wait_time := 0.0
    var destination_point := _get_graph_point(_current_destination)
    if destination_point != null:
        wait_time = destination_point.wait_seconds
    if _current_destination == &"":
        wait_time = 0.0

    if wait_time > 0.05:
        wait_time *= _role_wait_factor()
        wait_time *= _rng.randf_range(0.8, 1.25)
        _state_duration = maxf(wait_time, 0.25)
        _set_state(BehaviorState.WAITING)
    else:
        _begin_idle()


func _begin_idle() -> void:
    _state_duration = _rng.randf_range(idle_min_seconds, idle_max_seconds)
    _set_state(BehaviorState.IDLE)


func _on_rest_finished() -> void:
    if _follow_target != null and is_instance_valid(_follow_target):
        _set_state(BehaviorState.FOLLOWING)
        return
    if not destination_point_ids.is_empty():
        if _choose_next_destination():
            return
    if not _direct_targets.is_empty():
        _begin_next_direct_journey()
        return
    _begin_idle()


func _get_current_target() -> Dictionary:
    if _route_index < _route.size():
        var point_id := _route[_route_index]
        var point := _get_graph_point(point_id)
        if point != null:
            return {"ok": true, "position": point.global_position, "point_id": point_id}
    if _has_fallback_target:
        return {"ok": true, "position": _fallback_target, "point_id": _current_destination}
    if _has_direct_target:
        return {"ok": true, "position": _current_direct_target, "point_id": &""}
    return {"ok": false, "position": global_position, "point_id": &""}


func _get_steering_velocity(target_position: Vector3, _delta: float) -> Vector3:
    var to_target := target_position - global_position
    to_target.y = 0.0
    var distance := to_target.length()
    if distance < 0.001:
        return Vector3.ZERO
    var desired := to_target.normalized() * _current_speed
    if distance < 1.25:
        desired *= clampf(distance / 1.25, 0.28, 1.0)
    desired += _get_separation_force()
    desired += _get_obstacle_force(global_position, target_position)
    # Avoid environmental slope/steps changing planar speed.
    desired.y = 0.0
    if desired.length() > _current_speed * 1.35:
        desired = desired.normalized() * _current_speed * 1.35
    return desired


func _get_separation_force() -> Vector3:
    var force := Vector3.ZERO
    for peer in _peers:
        if peer == null or not is_instance_valid(peer) or peer == self:
            continue
        var offset := global_position - peer.global_position
        offset.y = 0.0
        var distance := offset.length()
        if distance > 0.001 and distance < separation_radius:
            var falloff := 1.0 - distance / separation_radius
            force += offset.normalized() * falloff * separation_strength
    return force


func _get_obstacle_force(from_position: Vector3, to_position: Vector3) -> Vector3:
    if not obstacle_avoidance_enabled:
        return Vector3.ZERO
    var segment := to_position - from_position
    segment.y = 0.0
    var segment_length := segment.length()
    if segment_length < 0.001:
        return Vector3.ZERO
    var direction := segment / segment_length
    var tangent := Vector3(-direction.z, 0.0, direction.x)
    var total_force := Vector3.ZERO

    for obstacle in _obstacles:
        if obstacle == null or not is_instance_valid(obstacle):
            continue
        var radius := 2.5
        var strength := 1.25
        if obstacle.get("radius") != null:
            radius = float(obstacle.get("radius"))
        if obstacle.get("avoidance_strength") != null:
            strength = float(obstacle.get("avoidance_strength"))
        var relative_start := from_position - obstacle.global_position
        relative_start.y = 0.0
        var obstacle_vector := obstacle.global_position - from_position
        obstacle_vector.y = 0.0
        var projection := clampf(obstacle_vector.dot(direction), 0.0, segment_length)
        var closest := from_position + direction * projection
        var offset := closest - obstacle.global_position
        offset.y = 0.0
        var distance := offset.length()
        var influence := radius + 0.48
        if distance < influence:
            var side_sign := signf(tangent.dot(relative_start))
            if side_sign == 0.0:
                side_sign = 1.0
            var falloff := 1.0 - distance / influence
            total_force += tangent * side_sign * strength * falloff
    return total_force


func _set_state(new_state: BehaviorState) -> void:
    if _state == new_state and _state_time > 0.0:
        return
    _state = new_state
    _state_time = 0.0
    state_changed.emit(_state)


func _rotate_towards_yaw(target_yaw: float, delta: float) -> void:
    var speed := deg_to_rad(maxf(turn_speed_degrees, 1.0))
    if _state == BehaviorState.TURNING:
        speed = deg_to_rad(maxf(turn_speed_degrees, 1.0))
    var max_step := speed * delta
    var difference := angle_difference(_current_yaw, target_yaw)
    difference = clampf(difference, -max_step, max_step)
    _current_yaw += difference
    if _visual_root != null:
        _visual_root.rotation.y = _current_yaw


func _yaw_for_direction(direction: Vector3) -> float:
    # Godot characters face local -Z at yaw zero.
    return atan2(-direction.x, -direction.z)


func _role_wait_factor() -> float:
    match role:
        Role.SECURITY:
            return 0.55
        Role.CLEANING:
            return 1.25
        Role.MAINTENANCE:
            return 1.1
        Role.GROUND_CREW:
            return 0.8
        _:
            return 1.0


# --------------------------------------------------------------------------
# Procedural pivot animation (cheaper than an AnimationPlayer for dozens
# of simple stylised people; poses are deterministic and state-driven)
# --------------------------------------------------------------------------

func _animate_visual(delta: float) -> void:
    if _body_root == null:
        return
    _reset_pose()
    var flat_speed := velocity.length()
    var speed_target := clampf(flat_speed / maxf(_current_speed, 0.1), 0.0, 1.0)
    if _state == BehaviorState.IDLE or _state == BehaviorState.WAITING:
        speed_target = 0.0
    _speed_blend = lerpf(_speed_blend, speed_target, clampf(delta * 7.0, 0.0, 1.0))

    if _speed_blend > 0.02:
        _anim_phase += delta * lerpf(5.2, 8.6, _speed_blend)
    var walk := _speed_blend
    var swing := sin(_anim_phase) * 0.58 * walk
    var knee_lift_l := maxf(0.0, sin(_anim_phase + PI * 0.5)) * 0.55 * walk
    var knee_lift_r := maxf(0.0, sin(_anim_phase + PI * 1.5)) * 0.55 * walk

    _hip_l.rotation.x = -swing * 0.78
    _hip_r.rotation.x = swing * 0.78
    _knee_l.rotation.x = -0.08 - knee_lift_l
    _knee_r.rotation.x = -0.08 - knee_lift_r

    _shoulder_l.rotation.x = swing * 0.72
    _elbow_l.rotation.x = 0.28 + maxf(0.0, -swing) * 0.35
    if has_luggage:
        _shoulder_r.rotation.x = -0.52 + swing * 0.08
        _elbow_r.rotation.x = 0.18
    else:
        _shoulder_r.rotation.x = -swing * 0.72
        _elbow_r.rotation.x = 0.28 + maxf(0.0, swing) * 0.35

    _body_root.position.y = absf(sin(_anim_phase)) * 0.035 * walk
    _body_root.rotation.z = sin(_anim_phase) * 0.025 * walk
    _head_pivot.rotation.x = 0.04 + absf(sin(_anim_phase * 2.0)) * 0.018 * walk

    if walk < 0.25:
        var breathing := sin(_elapsed * 1.7 + _phase_offset)
        _body_root.position.y += breathing * 0.008
        _shoulder_l.rotation.x += breathing * 0.025
        if not has_luggage:
            _shoulder_r.rotation.x += breathing * 0.025
        _elbow_l.rotation.x += 0.04
        _elbow_r.rotation.x += 0.04

    if _state == BehaviorState.WAITING:
        _animate_waiting_role()
    elif _state == BehaviorState.TURNING:
        _body_root.position.y += absf(sin(_elapsed * 10.0)) * 0.012
        _hip_l.rotation.x += sin(_elapsed * 10.0) * 0.06
        _hip_r.rotation.x -= sin(_elapsed * 10.0) * 0.06

    if _luggage_root != null:
        _luggage_root.rotation.z = sin(_anim_phase) * 0.045 * walk
        _luggage_root.rotation.x = -0.08 - walk * 0.04


func _animate_waiting_role() -> void:
    var scan_amount := 0.28
    match role:
        Role.SECURITY:
            scan_amount = 0.62
        Role.PASSENGER, Role.VISITOR:
            scan_amount = 0.42
        Role.GROUND_CREW:
            scan_amount = 0.34
        _:
            scan_amount = 0.2
    _head_pivot.rotation.y = sin(_state_time * 0.75 + _phase_offset) * scan_amount

    if role == Role.CLEANING:
        _body_root.rotation.x = 0.16 + sin(_state_time * 1.4 + _phase_offset) * 0.035
        _shoulder_r.rotation.x = -0.55 + sin(_state_time * 2.2 + _phase_offset) * 0.28
        _elbow_r.rotation.x = 0.35
    elif role == Role.MAINTENANCE:
        _body_root.rotation.x = 0.13
        _body_root.position.y -= 0.045
        _shoulder_r.rotation.x = -0.35 + sin(_state_time * 1.1 + _phase_offset) * 0.12
    elif role == Role.GROUND_CREW:
        var pulse := 0.5 + 0.5 * sin(_state_time * 1.3 + _phase_offset)
        _shoulder_r.rotation.x = lerpf(_shoulder_r.rotation.x, -0.95, pulse * 0.35)


func _reset_pose() -> void:
    if _body_root == null:
        return
    _body_root.position = Vector3.ZERO
    _body_root.rotation = Vector3.ZERO
    _head_pivot.rotation = Vector3.ZERO
    _shoulder_l.rotation = Vector3.ZERO
    _shoulder_r.rotation = Vector3.ZERO
    _elbow_l.rotation = Vector3.ZERO
    _elbow_r.rotation = Vector3.ZERO
    _hip_l.rotation = Vector3.ZERO
    _hip_r.rotation = Vector3.ZERO
    _knee_l.rotation = Vector3.ZERO
    _knee_r.rotation = Vector3.ZERO
    if _luggage_root != null:
        _luggage_root.rotation = Vector3(-0.08, 0.0, 0.0)


# --------------------------------------------------------------------------
# Graph / obstacle / activity helpers
# --------------------------------------------------------------------------

func _find_route_graph() -> void:
    if _route_graph != null and is_instance_valid(_route_graph):
        return
    if route_graph_path != NodePath(""):
        _route_graph = get_node_or_null(route_graph_path) as Node3D
    if _route_graph == null:
        _route_graph = get_tree().get_first_node_in_group("airport_npc_route_graphs") as Node3D


func _find_follow_target() -> void:
    if follow_target_path != NodePath(""):
        _follow_target = get_node_or_null(follow_target_path) as Node3D


func _get_graph_point(point_id: StringName) -> AirportNpcRoutePoint:
    if point_id == &"":
        return null
    _find_route_graph()
    if _route_graph != null and _route_graph.has_method("get_point"):
        return _route_graph.call("get_point", point_id) as AirportNpcRoutePoint
    return null


func _get_nearest_graph_point_id() -> StringName:
    _find_route_graph()
    if _route_graph != null and _route_graph.has_method("get_nearest_point_id"):
        return _route_graph.call("get_nearest_point_id", global_position)
    return &""


func _refresh_obstacles() -> void:
    set_obstacles(get_tree().get_nodes_in_group("airport_npc_obstacles"))


func _update_standalone_activity() -> void:
    var camera := get_viewport().get_camera_3d()
    if camera == null:
        set_activity_mode(ActivityMode.FULL)
        return
    var distance := global_position.distance_to(camera.global_position)
    if distance <= full_activity_distance:
        set_activity_mode(ActivityMode.FULL)
    elif distance <= reduced_activity_distance:
        set_activity_mode(ActivityMode.REDUCED)
    else:
        set_activity_mode(ActivityMode.FROZEN)


func _set_part_color(path: String, color: Color, roughness: float = 0.82, metallic: float = 0.0) -> void:
    var part := get_node_or_null(path) as MeshInstance3D
    if part == null:
        return
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness
    material.metallic = metallic
    part.material_override = material


func _set_part_visible(path: String, is_visible: bool) -> void:
    var part := get_node_or_null(path) as Node3D
    if part != null:
        part.visible = is_visible
