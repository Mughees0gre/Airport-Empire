extends SceneTree
# Compare the baked demo (7ca1c5b) against the working modular demo (57c0e34).
# Reports wrong instances and writes corrected buffers for affected groups.
# Usage: godot --headless --path . --script res://environment/hero/tools/fix_baked_transforms.gd

const OLD := "res://environment/hero/tools/_old.tscn"
const NEW := "res://environment/hero/scenes/hero_terminal_demo.tscn"
const OUT := "res://environment/hero/tools/_fix_buffers.tsv"

func _sig(mesh: Mesh) -> String:
	var cls := mesh.get_class()
	var m := mesh.surface_get_material(0) if mesh.get_surface_count() > 0 else null
	var mp := m.resource_path if m != null else "none"
	var s := cls + "|" + mp
	if mesh is BoxMesh:
		s += "|" + str(mesh.size)
	elif mesh is CylinderMesh:
		s += "|%s|%s|%s|%d|%d" % [mesh.top_radius, mesh.bottom_radius, mesh.height, mesh.radial_segments, mesh.rings]
	elif mesh is SphereMesh:
		s += "|%s|%s|%d|%d|%s" % [mesh.radius, mesh.height, mesh.radial_segments, mesh.rings, mesh.is_hemisphere]
	return s

func _xf_arr(t: Transform3D) -> Array:
	# MultiMesh buffer order; read back via buffer for comparison
	return []

func _collect(node: Node, acc: Dictionary, path: String) -> void:
	if node is MultiMeshInstance3D:
		var mm: MultiMesh = node.multimesh
		if mm and mm.mesh:
			var key := _sig(mm.mesh)
			if not acc.has(key):
				acc[key] = []
			var buf := mm.buffer
			for i in mm.instance_count:
				var base := i * 12
				var xf := Transform3D(
					Vector3(buf[base + 0], buf[base + 4], buf[base + 8]),
					Vector3(buf[base + 1], buf[base + 5], buf[base + 9]),
					Vector3(buf[base + 2], buf[base + 6], buf[base + 10]),
					Vector3(buf[base + 3], buf[base + 7], buf[base + 11]))
				acc[key].append([node.global_transform * xf, path + "/" + node.name])
	for c in node.get_children():
		_collect(c, acc, path + "/" + node.name)

func _close(a: Transform3D, b: Transform3D) -> bool:
	var mag := maxf(1.0, maxf(a.origin.length(), b.origin.length()))
	mag = maxf(mag, maxf(a.basis.get_scale().length(), b.basis.get_scale().length()))
	return (a.origin - b.origin).length() <= 0.01 * mag and (a.basis.x - b.basis.x).length() <= 0.01 * mag and (a.basis.y - b.basis.y).length() <= 0.01 * mag and (a.basis.z - b.basis.z).length() <= 0.01 * mag

func _initialize() -> void:
	var old_ps: PackedScene = load(OLD)
	var old := old_ps.instantiate()
	root.add_child(old)
	var ref: Dictionary = {}
	_collect(old, ref, "")
	old.queue_free()
	await process_frame

	var new_ps: PackedScene = load(NEW)
	var new := new_ps.instantiate()
	root.add_child(new)
	await process_frame
	var total_ref := 0
	for k in ref:
		total_ref += ref[k].size()
	print("REF keys=", ref.size(), " instances=", total_ref)

	var lines: Array[String] = []
	var total_wrong := 0
	for c in new.get_children():
		if not (c is MultiMeshInstance3D):
			continue
		var mm: MultiMesh = c.multimesh
		var key := _sig(mm.mesh)
		var refs: Array = ref.get(key, []).duplicate()
		var buf := mm.buffer
		var wrong: Array = []
		var used: Array = []
		for i in mm.instance_count:
			var base := i * 12
			var xf := Transform3D(
				Vector3(buf[base + 0], buf[base + 4], buf[base + 8]),
				Vector3(buf[base + 1], buf[base + 5], buf[base + 9]),
				Vector3(buf[base + 2], buf[base + 6], buf[base + 10]),
				Vector3(buf[base + 3], buf[base + 7], buf[base + 11]))
			var found := -1
			for j in refs.size():
				if used.has(j):
					continue
				if _close(xf, refs[j][0]):
					found = j
					break
			if found >= 0:
				used.append(found)
			else:
				wrong.append(i)
		var leftover: Array = []
		for j in refs.size():
			if not used.has(j):
				leftover.append(refs[j][0])
		if wrong.size() > 0 or leftover.size() > 0:
			print("%s count=%d wrong=%d leftover_ref=%d key=%s" % [c.name, mm.instance_count, wrong.size(), leftover.size(), key])
			for w in wrong.slice(0, 3):
				var base: int = w * 12
				print("   wrong inst %d: pos=(%.1f,%.1f,%.1f)" % [w, buf[base + 3], buf[base + 7], buf[base + 11]])
			total_wrong += wrong.size()
			if wrong.size() == leftover.size():
				var nb := buf.duplicate()
				for n in wrong.size():
					var t: Transform3D = leftover[n]
					var base: int = wrong[n] * 12
					var xs := [t.basis.x.x, t.basis.y.x, t.basis.z.x, t.origin.x, t.basis.x.y, t.basis.y.y, t.basis.z.y, t.origin.y, t.basis.x.z, t.basis.y.z, t.basis.z.z, t.origin.z]
					for q in 12:
						nb[base + q] = xs[q]
				var sid := ""
				# find submm id from scene text later; record node name
				var parts: Array[String] = []
				for v in nb:
					parts.append(str(v))
				lines.append(c.name + "\t" + ",".join(parts))
	print("TOTAL WRONG=", total_wrong)
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	for l in lines:
		f.store_line(l)
	f.close()
	quit(0)
