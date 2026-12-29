class_name AirportNpcObstacle
extends Node3D
## Optional circular avoidance volume placed around a building footprint.
## Route points should still be authored clear of geometry; this is a
## final local-steering safeguard, not a full navigation mesh.

@export var radius: float = 3.0
@export var avoidance_strength: float = 1.25


func _ready() -> void:
    add_to_group("airport_npc_obstacles")
