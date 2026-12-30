import re, math
p = "environment/hero/scenes/hero_terminal_demo.tscn"
txt = open(p, encoding="utf-8").read()
subs = {}
for m in re.finditer(r'\[sub_resource type="(\w+)" id="(sub\w+)"\]\n(.*?)(?=\n\[)', txt, re.S):
    subs[m.group(2)] = (m.group(1), m.group(3))
named = {}
for m in re.finditer(r'\[node name="([^"]+)" type="(\w+)" parent="\."\]\n(.*?)(?=\n\[node|\Z)', txt, re.S):
    named[m.group(1)] = (m.group(2), m.group(3))
for sid, (typ, body) in subs.items():
    if typ != "MultiMesh":
        continue
    mm = re.search(r'mesh = SubResource\("(sub\w+)"\)', body)
    mi = re.search(r'instance_count = (\d+)', body)
    buf = re.search(r'buffer = PackedFloat32Array\(([^)]*)\)', body)
    if not buf: continue
    vals = [float(x) for x in buf.group(1).split(",") if x.strip()]
    sk = 0; rot = 0
    for i in range(0, len(vals) - 11, 12):
        m = vals[i:i+12]
        # rows: r0=(m0,m1,m2)=x axis?, r1=(m4,m5,m6), r2=(m8,m9,m10)
        a = m[0:3]; b = m[4:7]; c = m[8:11]
        la = math.sqrt(sum(v*v for v in a)); lb = math.sqrt(sum(v*v for v in b)); lc = math.sqrt(sum(v*v for v in c))
        if la*lb == 0 or la*lc == 0 or lb*lc == 0: continue
        d = max(abs(sum(a[j]*b[j] for j in range(3)))/(la*lb), abs(sum(a[j]*c[j] for j in range(3)))/(la*lc), abs(sum(b[j]*c[j] for j in range(3)))/(lb*lc))
        if d > 0.01: sk += 1
        if abs(d) <= 0.01 and abs(la - lb) < 0.01 and abs(lb - lc) < 0.01:
            pass
    count = int(mi.group(1))
    if sk:
        print("%s %s count=%d skewed=%d" % (sid, named and next((n for n,(t,bd) in named.items() if 'multimesh = SubResource("%s")' % sid in bd), "?"), count, sk))
