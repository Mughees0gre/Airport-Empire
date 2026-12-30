#!/usr/bin/env python3
"""Static validation for hero scenes (no Godot required).

Fails (exit 1) on:
  - duplicate ext_resource / sub_resource ids
  - load_steps mismatch
  - unresolved ExtResource/SubResource references
  - duplicate sibling node names (same parent)  <-- regression check
  - MultiMesh buffer length != 12 * instance_count
  - hand-written ArrayMesh sub_resources (forbidden; crash risk)
  - literal backslash-quote sequences
  - bare stray lines (generator defect signature)
Usage: python3 validate_hero_scenes.py [repo_root]
"""
import os, re, sys
from collections import Counter

ROOT = sys.argv[1] if len(sys.argv) > 1 else os.getcwd()

def check(rel):
    errs = []
    txt = open(os.path.join(ROOT, rel)).read()
    if '\\"' in txt:
        errs.append('literal backslash-quote present')
    if 'type="ArrayMesh"' in txt:
        errs.append('ArrayMesh sub_resource present (hand-written mesh data forbidden)')
    ext = re.findall(r'\[ext_resource type="([^"]+)" path="([^"]+)" id="([^"]+)"\]', txt)
    subs = re.findall(r'\[sub_resource type="([^"]+)" id="([^"]+)"\]', txt)
    eids = [e for _, _, e in ext]; sids = [s for _, s in subs]
    if len(eids) != len(set(eids)): errs.append('duplicate ext_resource ids')
    if len(sids) != len(set(sids)): errs.append('duplicate sub_resource ids')
    m = re.search(r'load_steps=(\d+)', txt)
    if m and int(m.group(1)) != len(ext) + len(subs) + 1:
        errs.append(f'load_steps {m.group(1)} != {len(ext)+len(subs)+1}')
    eset, sset = set(eids), set(sids)
    for r in sorted(set(re.findall(r'ExtResource\("([^"]+)"\)', txt))):
        if r not in eset: errs.append(f'unresolved ExtResource {r}')
    for r in sorted(set(re.findall(r'SubResource\("([^"]+)"\)', txt))):
        if r not in sset: errs.append(f'unresolved SubResource {r}')
    # duplicate sibling names
    sib = []
    for header in re.findall(r'\[node ([^\]]+)\]', txt):
        nm = re.search(r'name="([^"]+)"', header)
        pm = re.search(r'parent="([^"]+)"', header)
        if nm: sib.append(((pm.group(1) if pm else '.'), nm.group(1)))
    for (par, nm), k in Counter(sib).items():
        if k > 1: errs.append(f'duplicate sibling node name "{nm}" under parent "{par}" x{k}')
    # MultiMesh buffer lengths
    for mm in re.finditer(r'instance_count = (\d+)\nbuffer = PackedFloat32Array\(([^)]*)\)', txt):
        n = int(mm.group(1)); cnt = len([x for x in mm.group(2).split(',') if x.strip()])
        if cnt != 12 * n: errs.append(f'MultiMesh buffer {cnt} floats != 12x{n}')
    for ln, line in enumerate(txt.splitlines(), 1):
        s = line.strip()
        if not s or s.startswith('[') or '=' in s: continue
        errs.append(f'bare stray line {ln}: {s[:60]}'); break
    return errs

def main():
    files = []
    for base in ('environment/hero', 'environment/repaired'):
        for d, _, fs in os.walk(os.path.join(ROOT, base)):
            for f in fs:
                if f.endswith('.tscn'):
                    files.append(os.path.relpath(os.path.join(d, f), ROOT))
    total = 0
    for rel in sorted(files):
        e = check(rel)
        if e:
            print('ERR', rel, '; '.join(e)); total += len(e)
    print(f'scenes={len(files)} errors={total}')
    print('VALIDATION PASS' if total == 0 else 'VALIDATION FAIL')
    return 1 if total else 0

if __name__ == '__main__':
    sys.exit(main())
