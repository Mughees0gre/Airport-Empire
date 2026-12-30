extends SceneTree
# Import art/aircraft/airliner.glb with GLTFDocument and report size/orientation.
# Usage: godot --headless --path . --script res://art/aircraft/check_glb.gd

var aabb := AABB()
var first := true
var tris := 0
var glass_z := 0.0
var glass_n := 0
var glass_y := 0.0

func _walk(n: Node, xf: Transform3D) -> void:
	if n is Node3D:
		xf = xf * (n as Node3D).transform
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n
		var m: Mesh = mi.mesh
		var a: AABB = xf * m.get_aabb()
		aabb = a if first else aabb.merge(a)
		first = false
		for s in m.get_surface_count():
			var mat := m.surface_get_material(s)
			var arr := m.surface_get_arrays(s)
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			tris += idx.size() / 3
			if mat and ("Glass" in mat.resource_name):
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				for i in verts.size():
					var p: Vector3 = xf * verts[i]
					glass_z += p.z
					glass_y += p.y
					glass_n += 1
	for c in n.get_children():
		_walk(c, xf)

func _initialize() -> void:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file("res://art/aircraft/airliner.glb", st)
	print("LOAD: ", err)
	var scene: Node = doc.generate_scene(st)
	root.add_child(scene)
	_walk(scene, Transform3D.IDENTITY)
	print("TRIS: ", tris)
	print("AABB size (x,y,z): ", aabb.size)
	print("AABB min: ", aabb.position, " max: ", aabb.end)
	print("GLASS/BLUE mean (y,z): ", glass_y / maxf(1.0, glass_n), ", ", glass_z / maxf(1.0, glass_n))
	for c in scene.get_children():
		print("CHILD: ", c.name, " : ", c.get_class())
	quit(0)
