"""Stylised airliner: 35 m long, ~35 m span, < 8000 tris, white with blue livery.
Run: blender --background --python art/aircraft/airliner.py
Blender axes: nose +Y, up +Z, right +X. Godot gets nose -Z, up +Y.
"""
import bpy, bmesh, math, os
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
GLB = os.path.join(HERE, "airliner.glb")
RENDERS = os.path.join(HERE, "renders")

# ---------------- builder ----------------
class B:
    def __init__(self):
        self.v = []; self.f = []; self.m = []
    def add(self, verts, faces, mat):
        o = len(self.v)
        self.v += [tuple(p) for p in verts]
        for f in faces:
            self.f.append(tuple(i + o for i in f))
            self.m.append(mat(f, verts) if callable(mat) else mat)

WHITE, BLUE, DARK, GREY, LIGHT = 0, 1, 2, 3, 4
b = B()
CZ = 2.55  # fuselage axis height

# ---------------- fuselage ----------------
# (y from tail to nose, radius)
prof = [(-17.5, 0.20), (-16.6, 0.62), (-14.5, 1.15), (-11.0, 1.62), (-6.0, 1.76),
        (4.0, 1.78), (9.0, 1.74), (12.2, 1.55), (14.6, 1.15), (16.3, 0.72), (17.3, 0.34)]
SIDES = 16
fv = []
for (y, r) in prof:
    for s in range(SIDES):
        a = 2 * math.pi * s / SIDES
        fv.append((math.cos(a) * r, y, CZ + math.sin(a) * r))
ff = []
for i in range(len(prof) - 1):
    for s in range(SIDES):
        a = i * SIDES + s
        c = i * SIDES + (s + 1) % SIDES
        ff.append((a, c, c + SIDES, a + SIDES))
# end caps
ff.append(tuple(reversed(range(SIDES))))  # tail
last = (len(prof) - 1) * SIDES
ff.append(tuple(last + s for s in range(SIDES)))  # nose

def fus_mat(f, verts):
    pts = [Vector(verts[i]) for i in f]
    c = sum(pts, Vector()) / len(pts)
    if c.y > 12.6 and c.z > CZ + 0.35 and abs(c.x) < 1.35:
        return DARK  # cockpit glazing
    if -12.8 < c.y < 11.0 and CZ + 0.22 < c.z < CZ + 0.80:
        return BLUE  # blue cheatline under the windows
    if c.y < -12.5 and c.z > CZ + 0.30:
        return BLUE  # blue tail cone top
    return WHITE

b.add(fv, ff, fus_mat)

# ---------------- lifting surfaces (slab quads) ----------------
def slab(p_root_le, p_root_te, p_tip_le, p_tip_te, t_root, t_tip, mat):
    """Tapered slab. Points are (x, y, z_center). Thickness is along Z."""
    rl, rt, tl, tt = map(Vector, (p_root_le, p_root_te, p_tip_le, p_tip_te))
    hr = Vector((0, 0, t_root / 2)); ht = Vector((0, 0, t_tip / 2))
    vs = [rl + hr, rt + hr, tt + ht, tl + ht,   # top
          rl - hr, rt - hr, tt - ht, tl - ht]   # bottom
    fs = [(0, 1, 2, 3), (7, 6, 5, 4),
          (0, 4, 5, 1), (3, 2, 6, 7), (0, 3, 7, 4), (1, 5, 6, 2)]
    b.add(vs, fs, mat)

# main wings: root x=1.55 -> tip x=17.5 (span 35.0), low wing z=1.05
for sx in (1, -1):
    slab((sx * 1.55, 0.8, 1.05), (sx * 1.55, -5.6, 1.05),
         (sx * 17.5, -6.1, 1.05), (sx * 17.5, -7.5, 1.05),
         0.55, 0.14, WHITE)
    # blue winglet
    slab((sx * 17.5, -6.1, 1.05), (sx * 17.5, -7.5, 1.05),
         (sx * 17.5, -7.0, 2.85), (sx * 17.5, -7.9, 2.85),
         0.14, 0.08, BLUE)
    # blue wingtip stripe near the tip
    slab((sx * 15.5, -5.95, 1.05), (sx * 15.5, -7.2, 1.05),
         (sx * 17.5, -6.1, 1.05), (sx * 17.5, -7.5, 1.05),
         0.16, 0.14, BLUE)

# horizontal stabilisers: root x=0.35 -> tip x=6.4, at z=2.75
for sx in (1, -1):
    slab((sx * 0.35, -13.2, 2.75), (sx * 0.35, -16.4, 2.75),
         (sx * 6.4, -15.6, 2.75), (sx * 6.4, -16.9, 2.75),
         0.30, 0.10, WHITE)

# vertical fin: thickness along X. Build as slab rotated: use custom verts.
def fin(pts_yz, x_half_root, x_half_tip, mat):
    """pts: 4 (y,z) corners: base_le, base_te, tip_le, tip_te."""
    bl, bt, tl, tt = map(Vector, ((0, pts_yz[0][0], pts_yz[0][1]), (0, pts_yz[1][0], pts_yz[1][1]),
                                  (0, pts_yz[2][0], pts_yz[2][1]), (0, pts_yz[3][0], pts_yz[3][1])))
    r = Vector((x_half_root, 0, 0)); t = Vector((x_half_tip, 0, 0))
    vs = [bl + r, bt + r, tt + t, tl + t, bl - r, bt - r, tt - t, tl - t]
    fs = [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (3, 2, 6, 7), (0, 3, 7, 4), (1, 5, 6, 2)]
    b.add(vs, fs, mat)

fin(((-11.0, 3.55), (-16.9, 2.9), (-16.2, 8.6), (-17.0, 8.6)), 0.30, 0.10, BLUE)

# ---------------- engines ----------------
def cylinder(cx, cy, cz, r, depth, sides, mat, axis='Y', r2=None):
    r2 = r if r2 is None else r2
    vs = []
    for e, rr in ((-depth / 2, r), (depth / 2, r2)):
        for s in range(sides):
            a = 2 * math.pi * s / sides
            if axis == 'Y':
                vs.append((cx + math.cos(a) * rr, cy + e, cz + math.sin(a) * rr))
            elif axis == 'X':
                vs.append((cx + e, cy + math.cos(a) * rr, cz + math.sin(a) * rr))
            else:  # Z
                vs.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr, cz + e))
    fs = []
    for s in range(sides):
        n = (s + 1) % sides
        fs.append((s, n, n + sides, s + sides))
    fs.append(tuple(reversed(range(sides))))
    fs.append(tuple(sides + s for s in range(sides)))
    b.add(vs, fs, mat)

def box(x0, x1, y0, y1, z0, z1, mat):
    vs = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
          (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    fs = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (1, 2, 6, 5), (0, 4, 7, 3)]
    b.add(vs, fs, mat)

for sx in (1, -1):
    ex, ey, ez = sx * 6.3, 0.9, 0.66  # nacelle hangs forward and below the wing
    # nacelle: blue cowl, dark intake, white exhaust cone
    cylinder(ex, ey, ez, 0.62, 2.8, 12, BLUE)
    cylinder(ex, ey + 1.13, ez, 0.52, 0.12, 12, DARK)              # intake face
    cylinder(ex, ey - 1.75, ez, 0.40, 0.8, 12, WHITE, r2=0.56)     # exhaust cone
    # pylon: white beam from nacelle top to wing leading edge
    box(ex - 0.16, ex + 0.16, -2.0, -0.1, 0.95, 1.32, WHITE)

# ---------------- landing gear ----------------
# nose gear
cylinder(0, 12.0, 0.55, 0.09, 1.05, 8, GREY, axis='Z')
cylinder(0, 12.0, 0.42, 0.42, 0.28, 10, DARK, axis='X')
# main gear (two legs, two wheels each visible as one wide wheel)
for sx in (1, -1):
    cylinder(sx * 2.6, -2.2, 0.85, 0.11, 1.5, 8, GREY, axis='Z')
    cylinder(sx * 2.6, -2.2, 0.50, 0.50, 0.52, 12, DARK, axis='X')

# ---------------- create object ----------------
bpy.ops.wm.read_factory_settings(use_empty=True)
mesh = bpy.data.meshes.new("Airliner")
mesh.from_pydata(b.v, [], b.f)
mesh.validate()
me = mesh

def mat(name, rgb, rough=0.45, metal=0.0, emit=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = (*rgb, 1)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    return m

mats = [mat("AirlinerWhite", (0.93, 0.94, 0.95), 0.35),
        mat("AirlinerBlue", (0.05, 0.20, 0.62), 0.30),
        mat("AirlinerGlass", (0.03, 0.06, 0.10), 0.12),
        mat("AirlinerGrey", (0.35, 0.36, 0.38), 0.5, 0.3),
        mat("AirlinerLight", (0.85, 0.87, 0.90), 0.4)]
for m in mats:
    me.materials.append(m)
# assign materials before from_pydata? do after: set polygon material_index
for i, p in enumerate(me.polygons):
    p.material_index = b.m[i]
# flat shading: low-poly stylised look. Recalculate normals outward.
bm = bmesh.new(); bm.from_mesh(me)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
bm.to_mesh(me); bm.free()
me.update()

obj = bpy.data.objects.new("Airliner", me)
bpy.context.collection.objects.link(obj)

# ---------------- stats ----------------
tris = sum(len(p.vertices) - 2 for p in me.polygons)
xs = [v.co.x for v in me.vertices]; ys = [v.co.y for v in me.vertices]; zs = [v.co.z for v in me.vertices]
print("STATS tris=%d verts=%d len(Y)=%.2f span(X)=%.2f height(Z)=%.2f zmin=%.2f nose_y=%.2f" % (
    tris, len(me.vertices), max(ys) - min(ys), max(xs) - min(xs), max(zs) - min(zs), min(zs), max(ys)))

# ---------------- export GLB (object only) ----------------
bpy.ops.object.select_all(action='DESELECT')
obj.select_set(True)
bpy.context.view_layer.objects.active = obj
bpy.ops.export_scene.gltf(filepath=GLB, export_format='GLB', use_selection=True, export_apply=True)
print("EXPORTED", GLB, os.path.getsize(GLB))

# ---------------- renders ----------------
os.makedirs(RENDERS, exist_ok=True)
scene = bpy.context.scene
scene.render.resolution_x = 900
scene.render.resolution_y = 650
scene.render.film_transparent = False
world = bpy.data.worlds.new("W"); scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.20, 0.28, 0.40, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.7

for eng in ('BLENDER_EEVEE_NEXT', 'BLENDER_EEVEE', 'BLENDER_WORKBENCH'):
    try:
        scene.render.engine = eng
        break
    except Exception:
        continue
print("ENGINE", scene.render.engine)

# sun
sun_d = bpy.data.lights.new("Sun", 'SUN'); sun_d.energy = 4.5
sun = bpy.data.objects.new("Sun", sun_d); scene.collection.objects.link(sun)
sun.rotation_euler = (math.radians(50), math.radians(15), math.radians(35))
fill_d = bpy.data.lights.new("Fill", 'SUN'); fill_d.energy = 1.6
fill = bpy.data.objects.new("Fill", fill_d); scene.collection.objects.link(fill)
fill.rotation_euler = (math.radians(-35), math.radians(20), math.radians(-140))

cam_d = bpy.data.cameras.new("Cam"); cam_d.type = 'ORTHO'; cam_d.ortho_scale = 40.0
cam = bpy.data.objects.new("Cam", cam_d); scene.collection.objects.link(cam)
scene.camera = cam
from mathutils import Matrix
verts = [v.co.copy() for v in me.vertices]

def look(pos, up, target):
    cam.location = pos
    d = (Vector(target) - Vector(pos)).normalized()
    # build rotation: -Z looks along d, Y is up
    upv = Vector(up).normalized()
    right = d.cross(upv).normalized()
    up2 = right.cross(d).normalized()
    m = Matrix(((right.x, up2.x, -d.x), (right.y, up2.y, -d.y), (right.z, up2.z, -d.z)))
    cam.rotation_euler = m.to_euler()
    # fit the whole aircraft in frame: project all vertices on the camera axes
    tgt = Vector(target)
    ex = max(abs((p - tgt).dot(right)) for p in verts)
    ey = max(abs((p - tgt).dot(up2)) for p in verts)
    aspect = scene.render.resolution_x / scene.render.resolution_y
    cam_d.ortho_scale = max(ex * 2.0, ey * 2.0 * aspect) * 1.12

views = {
    "front": (Vector((36, 52, 24)), (0, 0, 1), Vector((0, 0, 3.6))),
    "side": (Vector((90, 0, 4.0)), (0, 0, 1), Vector((0, 0, 3.8))),
    "top": (Vector((0, -0.001, 100)), (0, 1, 0), Vector((0, 0, 0))),
}
for name, (pos, up, tgt) in views.items():
    look(pos, up, tgt)
    scene.render.filepath = os.path.join(RENDERS, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("RENDER", scene.render.filepath, "ortho=%.1f" % cam_d.ortho_scale)
