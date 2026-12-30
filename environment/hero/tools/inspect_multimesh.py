import re, math, sys
p = "environment/hero/scenes/hero_terminal_demo.tscn"
txt = open(p, encoding="utf-8").read()
ext = dict(re.findall(r'\[ext_resource type="Material" path="res://([^"]+)" id="(ext\d+)"\]', txt))
ext = {v: k.split("/")[-1] for k, v in ext.items()}
subs = {}
for m in re.finditer(r'\[sub_resource type="(\w+)" id="(sub\w+)"\]\n(.*?)(?=\n\[)', txt, re.S):
    typ, sid, body = m.groups()
    subs[sid] = (typ, body)
named = {}
for m in re.finditer(r'\[node name="([^"]+)" type="(\w+)" parent="\."\]\n(.*?)(?=\n\[node|\Z)', txt, re.S):
    name, typ, body = m.groups()
    named[name] = (typ, body)
# multimesh groups
for sid, (typ, body) in subs.items():
    if typ != "MultiMesh":
        continue
    mm = re.search(r'mesh = SubResource\("(sub\w+)"\)', body)
    mi = re.search(r'instance_count = (\d+)', body)
    buf = re.search(r'buffer = PackedFloat32Array\(([^)]*)\)', body)
    if not buf:
        continue
    vals = [float(x) for x in buf.group(1).split(",") if x.strip()]
    mesh_sub = mm.group(1) if mm else "?"
    mesh_type, mesh_body = subs.get(mesh_sub, ("?", ""))
    mat = re.search(r'material = ExtResource\("(ext\d+)"\)', mesh_body)
    matname = ext.get(mat.group(1), "none") if mat else "none"
    size = re.search(r'size = Vector3\(([^)]*)\)', mesh_body)
    count = int(mi.group(1))
    bad = []
    if len(vals) != count * 12:
        bad.append("len=%d expected=%d" % (len(vals), count * 12))
    maxscale = 0.0
    maxpos = 0.0
    for i in range(0, len(vals) - 11, 12):
        m = vals[i:i+12]
        sx = math.sqrt(m[0]**2 + m[1]**2 + m[2]**2)
        sy = math.sqrt(m[4]**2 + m[5]**2 + m[6]**2)
        sz = math.sqrt(m[8]**2 + m[9]**2 + m[10]**2)
        sc = max(sx, sy, sz)
        pos = max(abs(m[3]), abs(m[7]), abs(m[11]))
        if sc > maxscale: maxscale = sc
        if sc > 80: bad.append("inst%d scale=(%.1f,%.2f,%.2f) pos=(%.1f,%.1f,%.1f)" % (i//12, sx, sy, sz, m[3], m[7], m[11]))
        if pos > 900: bad.append("inst%d far pos=(%.1f,%.1f,%.1f)" % (i//12, m[3], m[7], m[11]))
    # find node name using this submm
    nodename = "?"
    vis = ""
    for n, (t, b) in named.items():
        if 'multimesh = SubResource("%s")' % sid in b:
            nodename = n
            vr = re.search(r'visibility_range_end = ([\d.]+)', b)
            if vr: vis = " vis_end=" + vr.group(1)
            break
    if bad or len(sys.argv) > 1:
        print("%s [%s %s %s size=%s]%s count=%d maxscale=%.1f %s" % (nodename, sid, mesh_type, matname, size.group(1) if size else "-", vis, count, maxscale, "; ".join(bad[:4])))
