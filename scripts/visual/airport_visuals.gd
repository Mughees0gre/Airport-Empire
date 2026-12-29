extends Node3D

## Builds the MultiMesh detail layers (trees, lamps, fences) of the airport sample.
## Visual only. Gameplay, paths and camera are not touched.

const MESH_DIR := "res://assets/kit/meshes/"
const MAT_DIR := "res://assets/kit/materials/"

const TREE_POSITIONS: Array[Vector2] = [
	Vector2(34.0, -22.0), Vector2(34.0, -10.0), Vector2(34.0, 3.0), Vector2(34.0, 17.0), Vector2(34.0, 28.0),
	Vector2(-34.0, -22.0), Vector2(-34.0, -10.0), Vector2(-34.0, 3.0), Vector2(-34.0, 17.0), Vector2(-34.0, 28.0),
	Vector2(-25.0, -31.0), Vector2(-30.0, -31.0), Vector2(25.0, -31.0), Vector2(30.0, -31.0),
]

const LAMP_POSITIONS: Array[Vector2] = [
	Vector2(-6.9, -30.0), Vector2(6.9, -30.0),
	Vector2(-6.9, -18.0), Vector2(6.9, -18.0),
	Vector2(-6.9, -6.0), Vector2(6.9, -6.0),
	Vector2(-6.9, 24.0), Vector2(6.9, 24.0),
	Vector2(-6.9, 32.0), Vector2(6.9, 32.0),
	Vector2(-28.0, 1.2), Vector2(28.0, 1.2),
	Vector2(-28.0, 8.8), Vector2(28.0, 8.8),
]

const FENCE_END := 98.0
const FENCE_POST_END := 112.0


func _ready() -> void:
	_build_trees()
	_build_lamps()
	_build_fences()


func _make_multimesh(node_name: String, mesh_file: String, mat_file: String, xforms: Array, range_end: float, casts_shadow: bool = true) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = load(MESH_DIR + mesh_file + ".res") as Mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = load(MAT_DIR + mat_file + ".tres") as Material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if range_end > 0.0:
		mmi.visibility_range_end = range_end
		mmi.visibility_range_end_margin = 4.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(mmi)


func _build_trees() -> void:
	var trunks: Array = []
	var foliage: Array = []
	var tops: Array = []
	for i in TREE_POSITIONS.size():
		var p: Vector2 = TREE_POSITIONS[i]
		var s: float = 0.85 + 0.05 * float((i * 7) % 6)
		var basis: Basis = Basis(Vector3.UP, float(i) * 1.57).scaled(Vector3(s, s, s))
		trunks.append(Transform3D(basis, Vector3(p.x, 0.7 * s, p.y)))
		foliage.append(Transform3D(basis, Vector3(p.x, 2.95 * s, p.y)))
		tops.append(Transform3D(basis, Vector3(p.x, 4.25 * s, p.y)))
	# Distance-based detail hiding: far trees disappear first as whole objects.
	_make_multimesh("TreeTrunks", "tree_trunk", "tree_trunk", trunks, 94.0)
	_make_multimesh("TreeFoliage", "tree_foliage", "tree_foliage", foliage, 95.0)
	_make_multimesh("TreeTops", "tree_top", "tree_top", tops, 95.0)


func _build_lamps() -> void:
	var posts: Array = []
	var heads: Array = []
	for p in LAMP_POSITIONS:
		var on_apron: bool = absf(p.x) > 7.0 and p.y < 9.5
		var base_y: float = 0.2 if on_apron else 0.0
		posts.append(Transform3D(Basis.IDENTITY, Vector3(p.x, base_y + 2.5, p.y)))
		var toward_center: float = -0.45 * signf(p.x)
		heads.append(Transform3D(Basis.IDENTITY, Vector3(p.x + toward_center, base_y + 5.05, p.y)))
	_make_multimesh("LampPosts", "lamp_post", "metal_dark", posts, 120.0)
	# Lamp heads hold the only emissive material (the only glow source).
	# Far heads hide first; posts stay visible longer.
	_make_multimesh("LampHeads", "lamp_head", "lamp_glow", heads, 82.0)


func _build_fences() -> void:
	var posts: Array = []
	var panels: Array = []
	var seen: Dictionary = {}
	var side_basis: Basis = Basis(Vector3.UP, PI * 0.5)

	# Back fence along z = -36, x from -40 to 40 (2 m modules).
	for i in 41:
		var x: float = -40.0 + float(i) * 2.0
		_add_post(posts, seen, Vector3(x, 0.75, -36.0))
		if i < 40:
			panels.append(Transform3D(Basis.IDENTITY, Vector3(x + 1.0, 0.75, -36.0)))
	# Side fences along x = -40 and x = 40, z from -36 to 30.
	for side in [-1.0, 1.0]:
		var sx: float = side * 40.0
		for i in 35:
			var z: float = -36.0 + float(i) * 2.0
			_add_post(posts, seen, Vector3(sx, 0.75, z))
			if i < 34:
				panels.append(Transform3D(side_basis, Vector3(sx, 0.75, z + 1.0)))
	_make_multimesh("FencePosts", "fence_post", "fence_metal", posts, FENCE_POST_END)
	_make_multimesh("FencePanels", "fence_panel", "fence_metal", panels, FENCE_END)


func _add_post(posts: Array, seen: Dictionary, pos: Vector3) -> void:
	var key := Vector3i(roundi(pos.x * 2.0), roundi(pos.y * 2.0), roundi(pos.z * 2.0))
	if seen.has(key):
		return
	seen[key] = true
	posts.append(Transform3D(Basis.IDENTITY, pos))
