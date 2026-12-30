extends RefCounted
## Day / evening lighting presets for the hero demo (Godot 4.8).
##
## Usage (from any scene script):
##   var presets := preload("res://environment/hero/lighting/lighting_presets.gd").new()
##   presets.apply_day(world_environment, sun)
##   presets.apply_evening(world_environment, sun)
##
## The Environment resources live next to this script; this helper only
## swaps the environment and retunes the directional sun (colour/energy).
## Camera exposure differences come from the Environment tonemap settings.

const DAY_ENV := "res://environment/hero/lighting/day_environment.tres"
const EVENING_ENV := "res://environment/hero/lighting/evening_environment.tres"


func apply_day(world_env: WorldEnvironment, sun: DirectionalLight3D) -> void:
	world_env.environment = load(DAY_ENV) as Environment
	if sun != null:
		sun.light_color = Color(1.0, 0.98, 0.94, 1.0)
		sun.light_energy = 0.78
		sun.shadow_enabled = true


func apply_evening(world_env: WorldEnvironment, sun: DirectionalLight3D) -> void:
	world_env.environment = load(EVENING_ENV) as Environment
	if sun != null:
		sun.light_color = Color(1.0, 0.62, 0.38, 1.0)
		sun.light_energy = 0.5
		sun.shadow_enabled = true
