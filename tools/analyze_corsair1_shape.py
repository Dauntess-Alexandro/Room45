"""Detailed shape analysis of corsair1.glb.

Run:  blender --background --python tools/analyze_corsair1_shape.py
"""
import bpy, math
from collections import Counter

SRC = "c:/Room45/models/corsair1.glb"

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
obj = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
me = obj.data

cos = [v.co for v in me.vertices]
mn = [min(c[i] for c in cos) for i in range(3)]
mx = [max(c[i] for c in cos) for i in range(3)]
size = [mx[i] - mn[i] for i in range(3)]
long_a = max(range(3), key=lambda i: size[i])
thin = min(range(3), key=lambda i: size[i])
print(f"long axis={long_a} ({size[long_a]:.4f}m)  thin axis={thin} ({size[thin]:.4f}m)")

# Count face normals by dominant axis
counts = Counter()
for p in me.polygons:
    n = p.normal
    ax = max(range(3), key=lambda i: abs(n[i]))
    counts[(ax, '+' if n[ax] > 0 else '-')] += 1
print("face normal buckets:", dict(counts))

# Sample cross-section at mid-length
mid = (mn[long_a] + mx[long_a]) / 2
tol = size[long_a] * 0.02
rest = [i for i in range(3) if i != long_a]
a, b = rest
pts = []
for v in me.vertices:
    if abs(v.co[long_a] - mid) < tol:
        pts.append((v.co[a], v.co[b]))
if pts:
    ca = sum(p[0] for p in pts)/len(pts)
    cb = sum(p[1] for p in pts)/len(pts)
    radii = [math.hypot(p[0]-ca, p[1]-cb) for p in pts]
    print(f"mid cross-section: {len(pts)} verts, center=({ca:.4f},{cb:.4f}), r min={min(radii):.4f} max={max(radii):.4f}")

# Check connected components
bpy.ops.object.mode_set(mode='EDIT')
import bmesh
bm = bmesh.from_edit_mesh(me)
parts = []
visited = set()
for f in bm.faces:
    if f.index in visited:
        continue
    stack = [f]
    comp = []
    while stack:
        face = stack.pop()
        if face.index in visited:
            continue
        visited.add(face.index)
        comp.append(face.index)
        for e in face.edges:
            for nf in e.link_faces:
                if nf.index not in visited:
                    stack.append(nf)
    parts.append(len(comp))
bpy.ops.object.mode_set(mode='OBJECT')
print(f"connected components: {len(parts)} face counts (top 5): {sorted(parts, reverse=True)[:5]}")
