extends SceneTree

## Builds the Airport Empire CC0 modular kit: bevelled meshes (.res) and textures (.png).
## Run: godot --headless --path . --script res://tools/build_kit.gd
## Then run tools/build_materials.gd after the textures are imported.

const MESH_DIR := "res://assets/kit/meshes/"
const TEX_DIR := "res://assets/kit/textures/"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MESH_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEX_DIR))
	_build_meshes()
	_build_textures()
	print("KIT BUILD: DONE")
	quit()


# --- meshes -----------------------------------------------------------------

func _save_mesh(mesh: ArrayMesh, name: String) -> void:
	var err := ResourceSaver.save(mesh, MESH_DIR + name + ".res")
	if err != OK:
		push_error("save failed: " + name)


func _add_poly(st: SurfaceTool, pts: Array, desired: Vector3) -> void:
	if pts.size() < 3:
		return
	var a: Vector3 = pts[0]
	var b: Vector3 = pts[1]
	var c: Vector3 = pts[2]
	var geo := (c - a).cross(b - a)
	if geo.dot(desired) < 0.0:
		pts = pts.duplicate()
		pts.reverse()
	for i in range(1, pts.size() - 1):
		st.set_normal(desired)
		st.add_vertex(pts[0])
		st.set_normal(desired)
		st.add_vertex(pts[i])
		st.set_normal(desired)
		st.add_vertex(pts[i + 1])


func _beveled_box(size: Vector3, bevel: float) -> ArrayMesh:
	var h := size * 0.5
	var b: float = minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.9)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 6 faces.
	for axis in 3:
		var i1: int = (axis + 1) % 3
		var i2: int = (axis + 2) % 3
		for sgn in [-1.0, 1.0]:
			var pts: Array = []
			for uv in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
				var p := Vector3.ZERO
				p[axis] = sgn * h[axis]
				p[i1] = uv[0] * (h[i1] - b)
				p[i2] = uv[1] * (h[i2] - b)
				pts.append(p)
			var n := Vector3.ZERO
			n[axis] = sgn
			_add_poly(st, pts, n)

	# 12 edge bevels.
	for axis in 3:
		var i1: int = (axis + 1) % 3
		var i2: int = (axis + 2) % 3
		for s1 in [-1.0, 1.0]:
			for s2 in [-1.0, 1.0]:
				var pa := Vector3.ZERO
				var pb := Vector3.ZERO
				var pc := Vector3.ZERO
				var pd := Vector3.ZERO
				pa[axis] = -h[axis] + b
				pa[i1] = s1 * h[i1]
				pa[i2] = s2 * (h[i2] - b)
				pb[axis] = h[axis] - b
				pb[i1] = s1 * h[i1]
				pb[i2] = s2 * (h[i2] - b)
				pc[axis] = h[axis] - b
				pc[i1] = s1 * (h[i1] - b)
				pc[i2] = s2 * h[i2]
				pd[axis] = -h[axis] + b
				pd[i1] = s1 * (h[i1] - b)
				pd[i2] = s2 * h[i2]
				var n := Vector3.ZERO
				n[i1] = s1
				n[i2] = s2
				_add_poly(st, [pa, pb, pc, pd], n)

	# 8 corner bevels.
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var p1 := Vector3(sx * h.x, sy * (h.y - b), sz * (h.z - b))
				var p2 := Vector3(sx * (h.x - b), sy * h.y, sz * (h.z - b))
				var p3 := Vector3(sx * (h.x - b), sy * (h.y - b), sz * h.z)
				_add_poly(st, [p1, p2, p3], Vector3(sx, sy, sz).normalized())

	return st.commit()


func _cone(radius: float, height: float, segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0, height * 0.5, 0)
	var base_y := -height * 0.5
	for i in segments:
		var a0: float = TAU * float(i) / float(segments)
		var a1: float = TAU * float(i + 1) / float(segments)
		var p0 := Vector3(cos(a0) * radius, base_y, sin(a0) * radius)
		var p1 := Vector3(cos(a1) * radius, base_y, sin(a1) * radius)
		var mid := (p0 + p1) * 0.5
		var out := Vector3(mid.x, 0.0, mid.z).normalized() * height + Vector3(0, radius, 0)
		_add_poly(st, [tip, p0, p1], out.normalized())
		_add_poly(st, [Vector3.ZERO + Vector3(0, base_y, 0), p0, p1], Vector3(0, -1, 0))
	return st.commit()


func _build_meshes() -> void:
	_save_mesh(_beveled_box(Vector3(12.0, 0.2, 70.0), 0.03), "slab_runway")
	_save_mesh(_beveled_box(Vector3(15.0, 0.2, 4.0), 0.03), "slab_taxiway")
	_save_mesh(_beveled_box(Vector3(22.0, 0.12, 8.0), 0.02), "slab_apron")
	_save_mesh(_beveled_box(Vector3(12.0, 4.2, 5.5), 0.15), "terminal_body")
	_save_mesh(_beveled_box(Vector3(12.8, 0.45, 6.3), 0.1), "terminal_roof")
	_save_mesh(_beveled_box(Vector3(10.6, 1.5, 0.22), 0.04), "terminal_glass")
	_save_mesh(_beveled_box(Vector3(3.4, 2.0, 3.4), 0.12), "tower_base")
	_save_mesh(_beveled_box(Vector3(2.0, 7.2, 2.0), 0.35), "tower_shaft")
	_save_mesh(_beveled_box(Vector3(3.8, 1.6, 3.8), 0.2), "tower_cabin")
	_save_mesh(_beveled_box(Vector3(4.4, 0.4, 4.4), 0.12), "tower_roof")
	_save_mesh(_beveled_box(Vector3(2.8, 0.85, 0.18), 0.06), "sign_board")
	_save_mesh(_beveled_box(Vector3(0.16, 5.0, 0.16), 0.03), "lamp_post")
	_save_mesh(_beveled_box(Vector3(1.0, 0.2, 0.34), 0.04), "lamp_head")
	_save_mesh(_beveled_box(Vector3(0.12, 1.5, 0.12), 0.025), "fence_post")
	_save_mesh(_beveled_box(Vector3(2.0, 1.1, 0.05), 0.02), "fence_panel")
	_save_mesh(_beveled_box(Vector3(0.3, 1.4, 0.3), 0.08), "tree_trunk")
	_save_mesh(_cone(1.5, 3.4, 7), "tree_foliage")
	_save_mesh(_cone(1.1, 1.8, 7), "tree_top")


# --- textures ---------------------------------------------------------------

func _hash01(x: int, y: int, s: int) -> float:
	var n: int = x * 374761393 + y * 668265263 + s * 14466533
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xffff) / 65535.0


func _value_noise(x: float, y: float, s: int) -> float:
	var x0: int = int(floor(x))
	var y0: int = int(floor(y))
	var fx: float = x - float(x0)
	var fy: float = y - float(y0)
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var a: float = _hash01(x0, y0, s)
	var b: float = _hash01(x0 + 1, y0, s)
	var c: float = _hash01(x0, y0 + 1, s)
	var d: float = _hash01(x0 + 1, y0 + 1, s)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


func _fbm(x: float, y: float, s: int, octaves: int) -> float:
	var total: float = 0.0
	var amp: float = 0.5
	var norm: float = 0.0
	var fx: float = x
	var fy: float = y
	for i in octaves:
		total += _value_noise(fx, fy, s + i * 17) * amp
		norm += amp
		amp *= 0.5
		fx *= 2.0
		fy *= 2.0
	return total / norm


func _save_tex(img: Image, name: String) -> void:
	var err := img.save_png(TEX_DIR + name + ".png")
	if err != OK:
		push_error("texture save failed: " + name)


func _build_textures() -> void:
	# Greyscale variation maps for PBR albedo and roughness.
	var n := 128
	var albedo := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var rough := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var f: float = _fbm(float(x) / 16.0, float(y) / 16.0, 3, 3)
			var v: float = 0.86 + 0.14 * f
			albedo.set_pixel(x, y, Color(v, v, v, 1.0))
			var r: float = 0.6 + 0.4 * _fbm(float(x) / 24.0, float(y) / 24.0, 11, 3)
			rough.set_pixel(x, y, Color(r, r, r, 1.0))
	_save_tex(albedo, "noise_albedo")
	_save_tex(rough, "noise_roughness")

	_build_decal_runway_centerline()
	_build_decal_runway_threshold()
	_build_decal_taxi_centerline()
	_build_decal_hold_short()
	_build_decal_stand_box()
	_build_decal_tyre_wear()


func _build_decal_runway_centerline() -> void:
	var w := 64
	var h := 1024
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var dx: float = absf(float(x) - 31.5)
			var on_line: bool = dx < 5.0 and (y % 128) < 66
			var a: float = 0.0
			if on_line:
				a = 0.9 * (0.55 + 0.45 * _fbm(float(x) / 5.0, float(y) / 28.0, 5, 2))
			var v: float = 0.9 + 0.08 * _hash01(x, y, 9)
			img.set_pixel(x, y, Color(v, v, v * 0.97, a))
	_save_tex(img, "decal_runway_centerline")


func _build_decal_runway_threshold() -> void:
	var w := 512
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var bar: int = -1
			for i in 8:
				var x0: int = 36 + i * 58
				if x >= x0 and x < x0 + 34:
					bar = i
			var a: float = 0.0
			if bar >= 0 and y >= 36 and y < 220:
				a = 0.9 * (0.6 + 0.4 * _fbm(float(x) / 12.0, float(y) / 12.0, 21, 2))
			var v: float = 0.9 + 0.08 * _hash01(x, y, 22)
			img.set_pixel(x, y, Color(v, v, v * 0.97, a))
	_save_tex(img, "decal_runway_threshold")


func _build_decal_taxi_centerline() -> void:
	var w := 64
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var yellow := Color(0.93, 0.74, 0.10)
	for y in h:
		for x in w:
			var dx: float = absf(float(x) - 31.5)
			var a: float = 0.0
			if dx < 10.0:
				a = 0.86 * (0.62 + 0.38 * _fbm(float(x) / 6.0, float(y) / 30.0, 31, 2))
			img.set_pixel(x, y, Color(yellow.r, yellow.g, yellow.b, a))
	_save_tex(img, "decal_taxi_centerline")


func _build_decal_hold_short() -> void:
	var w := 128
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var yellow := Color(0.93, 0.74, 0.10)
	for y in h:
		for x in w:
			var in_bar: bool = (x >= 22 and x < 40) or (x >= 88 and x < 106)
			var a: float = 0.0
			if in_bar:
				a = 0.88 * (0.62 + 0.38 * _fbm(float(x) / 6.0, float(y) / 14.0, 41, 2))
			img.set_pixel(x, y, Color(yellow.r, yellow.g, yellow.b, a))
	_save_tex(img, "decal_hold_short")


func _build_decal_stand_box() -> void:
	var w := 512
	var h := 512
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var yellow := Color(0.93, 0.74, 0.10)
	for y in h:
		for x in w:
			var border: bool = false
			var thick: bool = false
			# Outer frame 30..482.
			if x >= 30 and x < 482 and y >= 30 and y < 482:
				var corner: bool = (x < 130 or x >= 382) and (y < 130 or y >= 382)
				var t: int = 34 if corner else 14
				if x < 30 + t or x >= 482 - t or y < 30 + t or y >= 482 - t:
					border = true
					thick = corner
			# Lead-in line at the bottom centre.
			if x >= 248 and x < 264 and y >= 300 and y < 482:
				border = true
			var a: float = 0.0
			if border:
				a = 0.88 * (0.6 + 0.4 * _fbm(float(x) / 16.0, float(y) / 16.0, 51, 2))
				if thick:
					a = minf(1.0, a * 1.08)
			img.set_pixel(x, y, Color(yellow.r, yellow.g, yellow.b, a))
	_save_tex(img, "decal_stand_box")


func _build_decal_tyre_wear() -> void:
	var w := 512
	var h := 512
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var u: float = float(x) / 511.0
			var v: float = float(y) / 511.0
			var lane: float = 0.0
			for c in [0.28, 0.72]:
				var d: float = absf(u - c) / 0.105
				if d < 1.0:
					lane = maxf(lane, 1.0 - d * d)
			var fade_in: float = smoothstep(0.0, 0.15, v)
			var fade_out: float = 1.0 - smoothstep(0.82, 1.0, v)
			var streak: float = _fbm(u * 80.0, v * 3.0, 61, 2)
			var a: float = lane * (0.2 + 0.5 * streak) * fade_in * fade_out
			a *= 0.9
			img.set_pixel(x, y, Color(0.04, 0.04, 0.05, clampf(a, 0.0, 0.65)))
	_save_tex(img, "decal_tyre_wear")

