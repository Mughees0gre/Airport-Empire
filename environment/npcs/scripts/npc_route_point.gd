class_name AirportNpcRoutePoint
extends Marker3D
## A named destination/waypoint that can be used by AirportNpcAgent.
## Connections are treated as bidirectional for simple authored loops.

@export var point_id: StringName = &"point"
@export var connections: Array[StringName] = []
@export var wait_seconds: float = 1.5
@export var zone: StringName = &"public"


func _ready() -> void:
    add_to_group("airport_npc_route_points")
