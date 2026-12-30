@tool
extends EditorScript
## merge_hero_and_save.gd -- in-engine hero scene merger (Godot 4.8)
##
## WHY: The hero scenes previously contained hand-written ArrayMesh bytes
##      with an incorrect vertex layout, which crashed the editor on load.
##      Mesh bytes must be produced by the engine itself. This tool script
##      does that: it loads the (safe, primitive-node) hero scenes, bakes
##      every MeshInstance3D / MultiMeshInstance3D surface with SurfaceTool
##      grouped by material, and saves engine-encoded ArrayMesh scenes with
##      ResourceSaver. No hand-written mesh data anywhere.
##
## HOW TO RUN (in the Godot 4.8 editor opening this project):
##   1. Select this script in the FileSystem dock.
##   2. Click "Run" (or File > Run... ). Watch the Output panel for results.
##   3. Outputs are written next to the sources (nothing is overwritten
##      unless MERGE_MODULES_IN_PLACE is set true):
##        - environment/hero/scenes/<module>_merged.tscn   (if enabled)
##        - environment/hero/scenes/hero_terminal_demo_merged.tscn
##      The flattened demo is fully self-contained (all module instances
##      baked in, cameras/light/environment preserved) and should bring
##      expanded draw calls far below the 300 target. Open it with F6 to
##      verify, then measure in the Profiler (Rendering > Draw Calls).
##   4. All outputs are commit-able; use git to revert if anything looks off.
##
## FLAGS (edit below):
##   MERGE_MODULES_IN_PLACE = false  # also merge each module scene to *_merged.tscn
##   MAKE_FLATTENED_DEMO     = true   # bake demo + all instances into one scene

const MERGE_MODULES_IN_PLACE := false
const MAKE_FLATTENED_DEMO := true

const MODULE_SCENES: Array[String] = [
	"res://environment/hero/scenes/terminal_hero.tscn",
	"res://environment/hero/scenes/airliner_hero.tscn",
	"res://environment/hero/scenes/jet_bridge_hero.tscn",
	"res://environment/hero/scenes/aircraft_stand_hero.tscn",
	"res://environment/hero/scenes/hero_apron.tscn",
	"res://environment/hero/scenes/hero_landside.tscn",
	"res://environment/hero/scenes/road_car_blue_hero.tscn",
	"res://environment/hero/scenes/road_car_white_hero.tscn",
	"res://environment/hero/scenes/road_car_grey_hero.tscn",
	"res://environment/hero/opt/background_buildings_cluster_opt.tscn",
	"res://environment/hero/opt/parking_canopy_opt.tscn",
	"res://environment/hero/opt/landscaping_opt.tscn",
	"res://environment/hero/opt/control_tower_opt.tscn",
	"res://environment/hero/opt/windsock_opt.tscn",
	"res://environment/hero/opt/security_camera_opt.tscn",
]
const DEMO_SCENE := "res://environment/hero/scenes/hero_terminal_demo.tscn"
const DEMO_OUT := "res://environment/hero/scenes/hero_terminal_demo_merged.tscn"


func _run() -> void:
	print("[merge_hero] starting")
	if MAKE_FLATTENED_DEMO:
		_merge_scene(DEMO_SCENE, DEMO_OUT, true)
	if MERGE_MODULES_IN_PLACE:
		for path in MODULE_SCENES:
			_merge_scene(path, _merged_path(path), false)
	print("[merge_hero] done. Now open hero_terminal_demo_merged.tscn (F6) and check Profiler > Rendering > Draw Calls.")


func _merged_path(path: String) -> String:
	return path.get_basename() + "_merged.tscn"


func _merge_scene(src_path: String, dst_path: String, flatten_demo: bool) -> void:
	var packed := load(src_path) as PackedScene
	if packed == null:
		push_error("[merge_hero] cannot load " + src_path)
		return
	var inst := packed.instantiate()
	# material -> Array of [Mesh, surface_index, Transform3D]
	var by_material: Dictionary = {}
	_collect(inst, Transform3D.IDENTITY, by_material)

	var root := Node3D.new()
	root.name = "HeroTerminalDemoMerged" if flatten_demo else inst.name
	var node_count := 0
	for mat_key in by_material:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for entry in by_material[mat_key]:
			var mesh: Mesh = entry[0]
			var surf: int = entry[1]
			var xf: Transform3D = entry[2]
			st.append_from(mesh, surf, xf)
		var arr_mesh := st.commit()
		if arr_mesh == null:
			continue
		var mat: Material = null
		if mat_key != "__none__":
			mat = mat_key as Material
		if mat != null:
			arr_mesh.surface_set_material(0, mat)
		var mi := MeshInstance3D.new()
		mi.mesh = arr_mesh
		mi.name = "Merged_" + _mat_name(mat)
		root.add_child(mi)
		mi.owner = root
		node_count += 1

	if flatten_demo:
		# Preserve demo cameras, sun and environment (direct children only).
		for child in inst.get_children():
			if child is Camera3D or child is DirectionalLight3D or child is WorldEnvironment:
				var dup: Node = child.duplicate()
				root.add_child(dup)
				_set_owner_recursive(dup, root)

	var out_packed := PackedScene.new()
	var err := out_packed.pack(root)
	if err != OK:
		push_error("[merge_hero] pack failed for %s (err %d)" % [dst_path, err])
		inst.free()
		root.free()
		return
	err = ResourceSaver.save(out_packed, dst_path)
	if err != OK:
		push_error("[merge_hero] save failed for %s (err %d)" % [dst_path, err])
	else:
		print("[merge_hero] wrote %s (%d merged mesh nodes, %d materials)" % [dst_path, node_count, by_material.size()])
	inst.free()
	root.free()


func _collect(node: Node, accum: Transform3D, by_material: Dictionary) -> void:
	var xf := accum
	if node is Node3D:
		xf = accum * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			_add_mesh_surfaces(mi.mesh, mi, xf, by_material)
	elif node is MultiMeshInstance3D:
		var mmi := node as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm != null and mm.mesh != null:
			for i in mm.instance_count:
				var inst_xf: Transform3D = xf * mm.get_instance_transform(i)
				_add_mesh_surfaces(mm.mesh, mmi, inst_xf, by_material)
	for child in node.get_children():
		_collect(child, xf, by_material)


func _add_mesh_surfaces(mesh: Mesh, gi: GeometryInstance3D, xf: Transform3D, by_material: Dictionary) -> void:
	for s in mesh.get_surface_count():
		var mat: Material = null
		var override := gi.get_surface_override_material(s)
		if override != null:
			mat = override
		else:
			mat = mesh.surface_get_material(s)
		var key: Variant = mat if mat != null else "__none__"
		if not by_material.has(key):
			by_material[key] = []
		by_material[key].append([mesh, s, xf])


func _mat_name(mat: Material) -> String:
	if mat == null:
		return "none"
	var n := mat.resource_name
	if n == "":
		n = mat.get_class()
	return n.replace(" ", "_").replace("-", "_")


func _set_owner_recursive(node: Node, owner_node: Node) -> void:
	node.owner = owner_node
	for child in node.get_children():
		_set_owner_recursive(child, owner_node)
