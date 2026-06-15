"""Analyze corsair1.glb mesh structure for UV/texturing.

Run:  blender --background --python tools/analyze_corsair1.py
"""
import bpy

SRC = "c:/Room45/models/corsair1.glb"

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)

for obj in bpy.context.scene.objects:
    if obj.type != 'MESH':
        continue
    me = obj.data
    cos = [v.co for v in me.vertices]
    mn = [min(c[i] for c in cos) for i in range(3)]
    mx = [max(c[i] for c in cos) for i in range(3)]
    size = [mx[i] - mn[i] for i in range(3)]
    print(f"[mesh] {obj.name} verts={len(me.vertices)} polys={len(me.polygons)}")
    print(f"  bbox min={[round(v,4) for v in mn]} max={[round(v,4) for v in mx]}")
    print(f"  size={[round(v,4) for v in size]}")
    print(f"  materials={len(me.materials)} uv_layers={[uv.name for uv in me.uv_layers]}")
    for i, mat in enumerate(me.materials):
        print(f"  mat[{i}]={mat.name if mat else None}")
