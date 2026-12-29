class_name AirportNpcRouteGraph
extends Node3D
## Lightweight authored waypoint graph.
##
## This deliberately avoids a runtime NavigationServer dependency for the
## demonstration: routes are explicit, predictable, cheap on mobile, and
## can be authored around buildings, gardens, roads and apron markings.
## Dijkstra runs only when a journey is planned, never every frame.

var _points: Dictionary = {}
var _built: bool = false


func _ready() -> void:
    add_to_group("airport_npc_route_graphs")
    ensure_built()


func ensure_built() -> void:
    if _built:
        return
    _points.clear()
    _collect_points(self)
    _built = true


func get_point(point_id: StringName) -> AirportNpcRoutePoint:
    ensure_built()
    return _points.get(point_id, null) as AirportNpcRoutePoint


func has_point(point_id: StringName) -> bool:
    return get_point(point_id) != null


func get_point_position(point_id: StringName, fallback: Vector3) -> Vector3:
    var point := get_point(point_id)
    if point == null:
        return fallback
    return point.global_position


func get_nearest_point_id(world_position: Vector3) -> StringName:
    ensure_built()
    var best_id: StringName = &""
    var best_distance: float = INF
    for point_id in _points.keys():
        var point := _points[point_id] as AirportNpcRoutePoint
        if point == null:
            continue
        var distance := world_position.distance_squared_to(point.global_position)
        if distance < best_distance:
            best_distance = distance
            best_id = point_id
    return best_id


func find_route(from_id: StringName, to_id: StringName) -> Array[StringName]:
    ensure_built()
    var route: Array[StringName] = []
    if not _points.has(from_id) or not _points.has(to_id):
        return route
    if from_id == to_id:
        route.append(from_id)
        return route

    var distances: Dictionary = {}
    var previous: Dictionary = {}
    var unvisited: Array[StringName] = []
    for point_id in _points.keys():
        distances[point_id] = INF
        unvisited.append(point_id)
    distances[from_id] = 0.0

    while not unvisited.is_empty():
        var current_id: StringName = unvisited[0]
        var current_distance: float = distances[current_id]
        for candidate_id in unvisited:
            var candidate_distance: float = distances[candidate_id]
            if candidate_distance < current_distance:
                current_id = candidate_id
                current_distance = candidate_distance
        if current_distance == INF:
            break
        unvisited.erase(current_id)
        if current_id == to_id:
            break

        var current_point := _points[current_id] as AirportNpcRoutePoint
        for neighbour_id in _get_neighbours(current_id):
            if not _points.has(neighbour_id):
                continue
            var neighbour_point := _points[neighbour_id] as AirportNpcRoutePoint
            var edge_cost := current_point.global_position.distance_to(neighbour_point.global_position)
            var candidate_cost: float = current_distance + edge_cost
            if candidate_cost < float(distances[neighbour_id]):
                distances[neighbour_id] = candidate_cost
                previous[neighbour_id] = current_id

    if not previous.has(to_id) and to_id != from_id:
        return route

    var cursor: StringName = to_id
    while cursor != from_id:
        route.push_front(cursor)
        if not previous.has(cursor):
            return []
        cursor = previous[cursor]
    route.push_front(from_id)
    return route


func _collect_points(node: Node) -> void:
    for child in node.get_children():
        if child is AirportNpcRoutePoint:
            var point := child as AirportNpcRoutePoint
            _points[point.point_id] = point
        _collect_points(child)


func _get_neighbours(point_id: StringName) -> Array[StringName]:
    var neighbours: Array[StringName] = []
    var point := _points.get(point_id, null) as AirportNpcRoutePoint
    if point != null:
        for connected_id in point.connections:
            if not neighbours.has(connected_id):
                neighbours.append(connected_id)
    # Connections are authored bidirectionally so a simple loop only needs
    # each physical link to be declared once.
    for other_id in _points.keys():
        var other := _points[other_id] as AirportNpcRoutePoint
        if other != null and other.connections.has(point_id) and not neighbours.has(other_id):
            neighbours.append(other_id)
    return neighbours
