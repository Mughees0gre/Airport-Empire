extends SceneTree

## Creates the PBR material resources for the kit.
## Run after textures are imported: godot --headless --path . --script res://tools/build_materials.gd

const KIT := "res://assets/kit/"
const MAT_DIR := "res://assets/kit/materials/"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MAT_DIR))
	_build_surface_materials()
	_build_decal_materials()
	print("MATERIALS BUILD: DONE")
	quit()


func _tex(name: String) -> Texture2D:
	return load(KIT + "textures/" + name + ".png") as Texture2D


func _save(mat: StandardMaterial3D, name: String) -> void:
	mat.resource_name = name
	var err := ResourceSaver.save(mat, MAT_DIR + name + ".tres")
	if err != OK:
		push_error("material save failed: " + name)


func _surface(name: String, albedo: Color, roughness: float, metallic: float, maps: bool, uv_scale: float, emission: Variant = null) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = roughness
	m.metallic = metallic
	m.metallic_specular = 0.5
	if maps:
		m.albedo_texture = _tex("noise_albedo")
		m.roughness_texture = _tex("noise_roughness")
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	if emission != null:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = 3.5
	_save(m, name)


func _build_surface_materials() -> void:
	_surface("grass", Color(0.17, 0.25, 0.11), 0.95, 0.0, false, 0.0)
	_surface("asphalt_runway", Color(0.18, 0.19, 0.20), 0.82, 0.0, true, 0.12)
	_surface("asphalt_taxiway", Color(0.27, 0.28, 0.29), 0.76, 0.0, true, 0.12)
	_surface("concrete_apron", Color(0.66, 0.65, 0.62), 0.90, 0.0, true, 0.12)
	_surface("terminal_wall", Color(0.86, 0.84, 0.80), 0.62, 0.05, true, 0.2)
	_surface("terminal_roof", Color(0.82, 0.84, 0.86), 0.55, 0.15, false, 0.0)
	_surface("terminal_glass", Color(0.16, 0.38, 0.64), 0.07, 0.4, false, 0.0)
	_surface("metal_painted", Color(0.76, 0.78, 0.80), 0.32, 0.65, false, 0.0)
	_surface("metal_dark", Color(0.16, 0.18, 0.22), 0.5, 0.5, false, 0.0)
	_surface("sign_blue", Color(0.06, 0.32, 0.72), 0.35, 0.1, false, 0.0)
	_surface("sign_orange", Color(0.89, 0.60, 0.18), 0.35, 0.1, false, 0.0)
	_surface("lamp_glow", Color(1.0, 0.92, 0.72), 0.25, 0.0, false, 0.0, Color(1.0, 0.86, 0.58))
	_surface("tree_foliage", Color(0.13, 0.25, 0.10), 0.9, 0.0, false, 0.0)
	_surface("tree_top", Color(0.18, 0.32, 0.12), 0.9, 0.0, false, 0.0)
	_surface("tree_trunk", Color(0.34, 0.24, 0.15), 0.9, 0.0, false, 0.0)
	_surface("fence_metal", Color(0.55, 0.58, 0.62), 0.4, 0.6, false, 0.0)


func _decal(name: String, texture: String) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(texture)
	m.albedo_color = Color(1, 1, 1, 1)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.8
	_save(m, name)


func _build_decal_materials() -> void:
	_decal("decal_runway_centerline", "decal_runway_centerline")
	_decal("decal_runway_threshold", "decal_runway_threshold")
	_decal("decal_taxi_centerline", "decal_taxi_centerline")
	_decal("decal_hold_short", "decal_hold_short")
	_decal("decal_stand_box", "decal_stand_box")
	_decal("decal_tyre_wear", "decal_tyre_wear")
