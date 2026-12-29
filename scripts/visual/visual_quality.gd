extends Node

## Quality switches for the airport sample.
## SSAO is on by default on desktop. It is off by default on mobile (weak phones),
## and can be switched at runtime with set_ssao_enabled().

@export var environment_path: NodePath = ^"../WorldEnvironment"
@export var ssao_enabled: bool = true
@export var ssao_on_mobile: bool = false
@export var ssao_radius: float = 2.4
@export var ssao_intensity: float = 2.2


func _ready() -> void:
	_apply()


func set_ssao_enabled(enabled: bool) -> void:
	ssao_enabled = enabled
	_apply()


func is_ssao_active() -> bool:
	var mobile: bool = OS.has_feature("mobile")
	return ssao_enabled and (not mobile or ssao_on_mobile)


func _apply() -> void:
	var world := get_node_or_null(environment_path) as WorldEnvironment
	if world == null or world.environment == null:
		return
	var env: Environment = world.environment
	env.ssao_enabled = is_ssao_active()
	env.ssao_radius = ssao_radius
	env.ssao_intensity = ssao_intensity
