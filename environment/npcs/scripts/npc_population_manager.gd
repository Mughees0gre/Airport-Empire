class_name AirportNpcPopulationManager
extends Node3D
## Spawns a scalable, distance-managed airport population.
##
## Six role scenes are instantiated below this node. Passengers may travel
## as small leader/follower groups; visitors use public routes; ground
## crew, security, maintenance and cleaning staff use operational loops.
## Activity is reviewed periodically against the active camera: nearby
## agents animate at full rate, mid-distance agents update at one third
## rate, and distant agents are frozen. Population size can be forced to
## desktop/mobile budgets or selected automatically.

signal population_spawned(agent_count: int)

enum PopulationMode {
    AUTO,
    DESKTOP,
    MOBILE,
    CUSTOM,
}

@export_group("Scenes")
@export var role_scenes: Array[PackedScene] = [] ## In AirportNpcProfile.Role order.
@export var passenger_scene: PackedScene
@export var visitor_scene: PackedScene
@export var ground_crew_scene: PackedScene
@export var security_scene: PackedScene
@export var maintenance_scene: PackedScene
@export var cleaning_scene: PackedScene

@export_group("Population")
@export var population_mode: PopulationMode = PopulationMode.AUTO
@export var desktop_population: int = 36
@export var mobile_population: int = 18
@export var custom_population: int = 26
@export var create_passenger_groups: bool = true
@export var max_passenger_groups: int = 3
@export var spawn_on_ready: bool = true
@export var seed_value: int = 20261229

@export_group("References")
@export var route_graph_path: NodePath
@export var camera_path: NodePath
@export var spawn_container_path: NodePath

@export_group("Activity management")
@export var full_activity_distance: float = 85.0
@export var reduced_activity_distance: float = 150.0
@export var management_interval: float = 0.35

var _rng := RandomNumberGenerator.new()
var _agents: Array[Node3D] = []
var _graph: Node3D
var _camera: Camera3D
var _container: Node3D
var _management_timer: float = 0.0
var _spawned: bool = false


func _ready() -> void:
    _rng.seed = seed_value
    _resolve_references()
    if spawn_on_ready:
        call_deferred("spawn_population")


func _process(delta: float) -> void:
    if not _spawned:
        return
    _management_timer -= delta
    if _management_timer > 0.0:
        return
    _management_timer = maxf(management_interval, 0.05)
    _update_activity_modes()


func get_target_population() -> int:
    match population_mode:
        PopulationMode.DESKTOP:
            return maxi(desktop_population, 0)
        PopulationMode.MOBILE:
            return maxi(mobile_population, 0)
        PopulationMode.CUSTOM:
            return maxi(custom_population, 0)
        _:
            if OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile"):
                return maxi(mobile_population, 0)
            return maxi(desktop_population, 0)


func spawn_population(requested_count: int = -1) -> int:
    clear_population()
    _resolve_references()
    var total := requested_count if requested_count >= 0 else get_target_population()
    if total <= 0:
        _spawned = true
        population_spawned.emit(0)
        return 0

    var counts := _population_counts(total)
    # Operational staff first establishes movement on service routes.
    _spawn_role_range(AirportNpcProfile.Role.GROUND_CREW, int(counts[AirportNpcProfile.Role.GROUND_CREW]))
    _spawn_role_range(AirportNpcProfile.Role.SECURITY, int(counts[AirportNpcProfile.Role.SECURITY]))
    _spawn_role_range(AirportNpcProfile.Role.MAINTENANCE, int(counts[AirportNpcProfile.Role.MAINTENANCE]))
    _spawn_role_range(AirportNpcProfile.Role.CLEANING, int(counts[AirportNpcProfile.Role.CLEANING]))
    _spawn_role_range(AirportNpcProfile.Role.VISITOR, int(counts[AirportNpcProfile.Role.VISITOR]))
    _spawn_passengers(int(counts[AirportNpcProfile.Role.PASSENGER]))

    for agent in _agents:
        agent.call("set_peers", _agents)
    _spawned = true
    _update_activity_modes()
    population_spawned.emit(_agents.size())
    return _agents.size()


func clear_population() -> void:
    for agent in _agents:
        if is_instance_valid(agent):
            agent.queue_free()
    _agents.clear()
    _spawned = false


func get_agents() -> Array:
    return _agents.duplicate()


func refresh_activity_now() -> void:
    _update_activity_modes()


func _population_counts(total: int) -> Dictionary:
    var counts := {
        AirportNpcProfile.Role.PASSENGER: int(round(float(total) * 0.42)),
        AirportNpcProfile.Role.VISITOR: int(round(float(total) * 0.18)),
        AirportNpcProfile.Role.GROUND_CREW: int(round(float(total) * 0.14)),
        AirportNpcProfile.Role.SECURITY: int(round(float(total) * 0.08)),
        AirportNpcProfile.Role.MAINTENANCE: int(round(float(total) * 0.09)),
        AirportNpcProfile.Role.CLEANING: int(round(float(total) * 0.09)),
    }
    if total >= 12:
        counts[AirportNpcProfile.Role.SECURITY] = maxi(int(counts[AirportNpcProfile.Role.SECURITY]), 2)
        counts[AirportNpcProfile.Role.GROUND_CREW] = maxi(int(counts[AirportNpcProfile.Role.GROUND_CREW]), 3)
    var assigned := 0
    for value in counts.values():
        assigned += int(value)
    counts[AirportNpcProfile.Role.PASSENGER] = maxi(int(counts[AirportNpcProfile.Role.PASSENGER]) + total - assigned, 0)
    return counts


func _spawn_passengers(count: int) -> void:
    var remaining := count
    var groups_created := 0
    if create_passenger_groups:
        while remaining >= 2 and groups_created < maxi(max_passenger_groups, 0):
            var group_size := mini(remaining, _rng.randi_range(2, 4))
            _spawn_passenger_group(group_size)
            remaining -= group_size
            groups_created += 1
    while remaining > 0:
        _spawn_single_passenger(_agents.size())
        remaining -= 1


func _spawn_passenger_group(group_size: int) -> void:
    var route := _passenger_route_options().pick_random() as Array
    var start_id := route[0] as StringName
    var destinations := _ids(route.slice(1))
    var leader := _spawn_agent(
        AirportNpcProfile.Role.PASSENGER,
        start_id,
        destinations,
        true,
        "PassengerGroupLeader"
    )
    if leader == null:
        return
    var offsets: Array[Vector3] = [
        Vector3(0.85, 0.0, 1.15),
        Vector3(-0.85, 0.0, 1.25),
        Vector3(0.0, 0.0, 2.15),
    ]
    for index in group_size - 1:
        var follower := _spawn_agent(
            AirportNpcProfile.Role.PASSENGER,
            start_id,
            [],
            true,
            "PassengerFollower",
            offsets[index % offsets.size()]
        )
        if follower != null:
            follower.call("set_follow_target", leader, offsets[index % offsets.size()])


func _spawn_single_passenger(_index: int) -> void:
    var route := _passenger_route_options().pick_random() as Array
    _spawn_agent(
        AirportNpcProfile.Role.PASSENGER,
        route[0] as StringName,
        _ids(route.slice(1)),
        _rng.randf() > 0.45,
        "Passenger"
    )


func _spawn_role_range(role: int, count: int) -> void:
    for index in count:
        var start_id: StringName = &"terminal_canopy"
        var destinations: Array[StringName] = []
        var sequential := true
        var prefix := "Npc"
        match role:
            AirportNpcProfile.Role.VISITOR:
                start_id = _pick_id([&"garden_west", &"parking_north", &"terminal_canopy", &"courtyard"])
                destinations = _ids(_visitor_route_options().pick_random() as Array)
                sequential = false
                prefix = "Visitor"
            AirportNpcProfile.Role.GROUND_CREW:
                start_id = _pick_id([&"tower_door", &"apron_central", &"hangar_apron", &"service_door"])
                destinations = _ids(_ground_route_options().pick_random() as Array)
                prefix = "GroundCrew"
            AirportNpcProfile.Role.SECURITY:
                start_id = _pick_id([&"perimeter_nw", &"perimeter_ne", &"gate_queue", &"terminal_canopy"])
                destinations = _ids(_security_route_options().pick_random() as Array)
                prefix = "Security"
            AirportNpcProfile.Role.MAINTENANCE:
                start_id = _pick_id([&"service_door", &"service_dock", &"hangar_apron"])
                destinations = _ids(_maintenance_route_options().pick_random() as Array)
                prefix = "Maintenance"
            AirportNpcProfile.Role.CLEANING:
                start_id = _pick_id([&"terminal_canopy", &"terminal_door", &"service_door"])
                destinations = _ids(_cleaning_route_options().pick_random() as Array)
                sequential = false
                prefix = "Cleaning"
        _spawn_agent(role, start_id, destinations, sequential, prefix)


func _spawn_agent(
    role: int,
    start_id: StringName,
    destinations: Array[StringName],
    sequential: bool,
    prefix: String,
    local_offset: Vector3 = Vector3.ZERO
) -> Node3D:
    var packed_scene := _scene_for_role(role)
    if packed_scene == null:
        return null
    var agent := packed_scene.instantiate() as Node3D
    if agent == null:
        return null

    var agent_seed := _rng.randi_range(1, 100000000)
    var profile := _make_profile(role, agent_seed)
    agent.name = "%s_%03d" % [prefix, _agents.size() + 1]
    agent.set("role", role)
    agent.set("profile", profile)
    agent.set("random_seed_value", agent_seed)
    agent.set("start_point_id", start_id)
    agent.set("current_point_id", start_id)
    agent.set("destination_point_ids", destinations)
    agent.set("sequential_destinations", sequential)
    agent.set("loop_destinations", true)
    agent.set("auto_activity_management", false)

    _container.add_child(agent)
    if _graph != null:
        agent.global_position = _graph_position(start_id, agent.global_position) + local_offset
        agent.call("set_route_graph", _graph)
    agent.call("set_destination_points", destinations, sequential, true)
    if destinations.is_empty():
        agent.call("_begin_idle")
    _agents.append(agent)
    _update_activity_for_agent(agent)
    return agent


func _scene_for_role(role: int) -> PackedScene:
    var explicit_scenes: Array[PackedScene] = [
        passenger_scene,
        visitor_scene,
        ground_crew_scene,
        security_scene,
        maintenance_scene,
        cleaning_scene,
    ]
    if role >= 0 and role < explicit_scenes.size() and explicit_scenes[role] != null:
        return explicit_scenes[role]
    if role >= 0 and role < role_scenes.size():
        return role_scenes[role]
    return null


func _make_profile(role: int, seed_value: int) -> AirportNpcProfile:
    var profile := AirportNpcProfile.new()
    profile.display_name = _role_display_name(role)
    profile.role = role as AirportNpcProfile.Role
    profile.seed_value = seed_value
    profile.skin_color = _pick_color(_skin_colors())
    profile.hair_color = _pick_color(_hair_colors())
    profile.hair_style = _rng.randi_range(0, 3)
    profile.height_scale = _rng.randf_range(0.93, 1.04)
    profile.pants_color = _pick_color(_pants_colors())
    profile.shoe_color = Color(0.09, 0.09, 0.10).lightened(_rng.randf_range(0.0, 0.08))
    profile.walk_speed = 0.0

    match role:
        AirportNpcProfile.Role.PASSENGER:
            profile.shirt_color = _pick_color(_passenger_shirts())
            profile.luggage_enabled = _rng.randf() < 0.48
            profile.luggage_color = _pick_color(_luggage_colors())
            profile.backpack_enabled = _rng.randf() < 0.22
        AirportNpcProfile.Role.VISITOR:
            profile.shirt_color = _pick_color(_visitor_shirts())
            profile.luggage_enabled = _rng.randf() < 0.16
            profile.luggage_color = _pick_color(_luggage_colors())
            profile.backpack_enabled = _rng.randf() < 0.18
        AirportNpcProfile.Role.GROUND_CREW:
            profile.shirt_color = _pick_color([Color(0.88, 0.89, 0.90), Color(0.78, 0.81, 0.84)])
            profile.pants_color = _pick_color([Color(0.13, 0.15, 0.22), Color(0.18, 0.19, 0.21)])
            profile.vest_color = Color(0.82, 0.68, 0.07)
            profile.cap_color = Color(0.10, 0.13, 0.28)
            profile.cap_enabled = true
            profile.hivis_enabled = true
        AirportNpcProfile.Role.SECURITY:
            profile.height_scale = _rng.randf_range(0.96, 1.05)
            profile.shirt_color = Color(0.09, 0.12, 0.25)
            profile.pants_color = Color(0.08, 0.10, 0.20)
            profile.cap_color = Color(0.07, 0.09, 0.22)
            profile.cap_enabled = true
            profile.badge_enabled = true
        AirportNpcProfile.Role.MAINTENANCE:
            profile.shirt_color = _pick_color([Color(0.16, 0.28, 0.52), Color(0.30, 0.34, 0.38)])
            profile.pants_color = _pick_color([Color(0.18, 0.20, 0.24), Color(0.24, 0.25, 0.27)])
            profile.vest_color = Color(0.86, 0.38, 0.08)
            profile.cap_color = _pick_color([Color(0.72, 0.28, 0.06), Color(0.12, 0.16, 0.30)])
            profile.cap_enabled = true
            profile.hivis_enabled = true
        AirportNpcProfile.Role.CLEANING:
            profile.shirt_color = _pick_color([Color(0.08, 0.42, 0.45), Color(0.16, 0.48, 0.50)])
            profile.pants_color = Color(0.10, 0.20, 0.24)
            profile.cap_color = Color(0.08, 0.32, 0.36)
            profile.cap_enabled = true
    return profile


func _resolve_references() -> void:
    if _graph == null and route_graph_path != NodePath(""):
        _graph = get_node_or_null(route_graph_path) as Node3D
    if _graph == null:
        _graph = get_tree().get_first_node_in_group("airport_npc_route_graphs") as Node3D
    if _camera == null and camera_path != NodePath(""):
        _camera = get_node_or_null(camera_path) as Camera3D
    if _container == null:
        if spawn_container_path != NodePath(""):
            _container = get_node_or_null(spawn_container_path) as Node3D
        if _container == null:
            _container = self


func _update_activity_modes() -> void:
    if _camera == null or not is_instance_valid(_camera):
        _camera = null
        if camera_path != NodePath(""):
            _camera = get_node_or_null(camera_path) as Camera3D
        if _camera == null:
            _camera = get_viewport().get_camera_3d()
    for agent in _agents:
        if is_instance_valid(agent):
            _update_activity_for_agent(agent)


func _update_activity_for_agent(agent: Node3D) -> void:
    var mode := AirportNpcAgent.ActivityMode.FULL
    if _camera != null and is_instance_valid(_camera):
        var distance := agent.global_position.distance_to(_camera.global_position)
        if distance > reduced_activity_distance:
            mode = AirportNpcAgent.ActivityMode.FROZEN
        elif distance > full_activity_distance:
            mode = AirportNpcAgent.ActivityMode.REDUCED
    agent.call("set_activity_mode", mode, true)


func _graph_position(point_id: StringName, fallback: Vector3) -> Vector3:
    if _graph != null and _graph.has_method("get_point_position"):
        return _graph.call("get_point_position", point_id, fallback)
    return fallback


func _passenger_route_options() -> Array:
    return [
        [&"terminal_door", &"terminal_canopy", &"apron_central", &"apron_south", &"crossing_mid", &"parking_north", &"sidewalk", &"gate_queue"],
        [&"gate_queue", &"sidewalk", &"parking_north", &"crossing_mid", &"apron_south", &"apron_central", &"terminal_canopy", &"terminal_door"],
        [&"terminal_canopy", &"apron_central", &"courtyard", &"garden_east", &"courtyard", &"apron_south", &"parking_north"],
        [&"parking_north", &"sidewalk", &"gate_queue", &"sidewalk", &"parking_north", &"crossing_mid", &"apron_south", &"apron_central", &"terminal_canopy"],
    ]


func _visitor_route_options() -> Array:
    return [
        [&"garden_west", &"courtyard", &"terminal_canopy", &"apron_central", &"courtyard", &"garden_east"],
        [&"parking_north", &"sidewalk", &"courtyard", &"garden_west", &"courtyard", &"terminal_canopy"],
        [&"terminal_canopy", &"courtyard", &"garden_east", &"courtyard", &"apron_south", &"parking_north"],
    ]


func _ground_route_options() -> Array:
    return [
        [&"tower_door", &"apron_central", &"hangar_apron", &"hangar_door", &"apron_central", &"apron_south"],
        [&"apron_central", &"service_door", &"service_dock", &"service_door", &"apron_central", &"hangar_door"],
        [&"hangar_door", &"hangar_apron", &"apron_central", &"tower_door", &"apron_central", &"service_door"],
    ]


func _security_route_options() -> Array:
    return [
        [&"perimeter_nw", &"perimeter_north", &"perimeter_ne", &"perimeter_east", &"perimeter_se", &"gate_queue", &"perimeter_sw", &"perimeter_west"],
        [&"perimeter_se", &"perimeter_east", &"perimeter_ne", &"perimeter_north", &"perimeter_nw", &"perimeter_west", &"perimeter_sw", &"gate_queue"],
        [&"terminal_canopy", &"apron_central", &"apron_south", &"gate_queue", &"parking_north", &"sidewalk"],
    ]


func _maintenance_route_options() -> Array:
    return [
        [&"service_door", &"service_dock", &"service_door", &"apron_central", &"hangar_apron", &"hangar_door"],
        [&"hangar_door", &"hangar_apron", &"apron_south", &"service_door", &"service_dock"],
        [&"service_dock", &"service_side", &"service_door", &"apron_central", &"tower_door"],
    ]


func _cleaning_route_options() -> Array:
    return [
        [&"terminal_canopy", &"terminal_door", &"terminal_canopy", &"apron_central", &"courtyard"],
        [&"service_door", &"service_dock", &"service_door", &"apron_central", &"terminal_canopy"],
        [&"terminal_door", &"terminal_canopy", &"courtyard", &"apron_south", &"crossing_mid", &"parking_north"],
    ]


func _pick_id(options: Array[StringName]) -> StringName:
    return options[_rng.randi_range(0, options.size() - 1)]


func _ids(values: Array) -> Array[StringName]:
    var result: Array[StringName] = []
    for value in values:
        result.append(value as StringName)
    return result


func _pick_color(colors: Array[Color]) -> Color:
    return colors[_rng.randi_range(0, colors.size() - 1)]


func _role_display_name(role: int) -> String:
    match role:
        AirportNpcProfile.Role.PASSENGER:
            return "Passenger"
        AirportNpcProfile.Role.VISITOR:
            return "Visitor"
        AirportNpcProfile.Role.GROUND_CREW:
            return "Ground crew"
        AirportNpcProfile.Role.SECURITY:
            return "Security"
        AirportNpcProfile.Role.MAINTENANCE:
            return "Maintenance"
        AirportNpcProfile.Role.CLEANING:
            return "Cleaning"
    return "Passenger"


func _skin_colors() -> Array[Color]:
    return [
        Color(0.98, 0.80, 0.66), Color(0.88, 0.66, 0.50), Color(0.76, 0.55, 0.40),
        Color(0.62, 0.42, 0.30), Color(0.47, 0.31, 0.21), Color(0.32, 0.20, 0.13),
    ]


func _hair_colors() -> Array[Color]:
    return [
        Color(0.08, 0.06, 0.05), Color(0.16, 0.11, 0.07), Color(0.36, 0.23, 0.12),
        Color(0.58, 0.42, 0.24), Color(0.72, 0.70, 0.66), Color(0.45, 0.18, 0.12),
    ]


func _pants_colors() -> Array[Color]:
    return [
        Color(0.13, 0.15, 0.22), Color(0.20, 0.22, 0.26), Color(0.28, 0.27, 0.25),
        Color(0.16, 0.28, 0.24), Color(0.36, 0.30, 0.24), Color(0.42, 0.44, 0.46),
    ]


func _passenger_shirts() -> Array[Color]:
    return [
        Color(0.20, 0.36, 0.62), Color(0.62, 0.20, 0.18), Color(0.18, 0.44, 0.38),
        Color(0.78, 0.62, 0.24), Color(0.52, 0.34, 0.62), Color(0.82, 0.80, 0.76),
        Color(0.24, 0.26, 0.32), Color(0.70, 0.42, 0.22),
    ]


func _visitor_shirts() -> Array[Color]:
    return [
        Color(0.28, 0.48, 0.62), Color(0.58, 0.34, 0.24), Color(0.34, 0.52, 0.38),
        Color(0.76, 0.64, 0.36), Color(0.62, 0.52, 0.58), Color(0.84, 0.82, 0.78),
    ]


func _luggage_colors() -> Array[Color]:
    return [
        Color(0.55, 0.16, 0.14), Color(0.12, 0.22, 0.48), Color(0.14, 0.14, 0.16),
        Color(0.58, 0.48, 0.28), Color(0.18, 0.42, 0.34), Color(0.62, 0.34, 0.14),
    ]
