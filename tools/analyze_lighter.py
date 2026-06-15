"""Analyze basic_lighter.glb bounds for scene placement."""
import bpy

SRC = "c:/Room45/models/basic_lighter.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
mn = [1e9, 1e9, 1e9]
mx = [-1e9, -1e9, -1e9]
for obj in meshes:
    for v in obj.bound_box:
        w = obj.matrix_world @ bpy.mathutils.Vector(v)
        for i in range(3):
            mn[i] = min(mn[i], w[i])
            mx[i] = max(mx[i], w[i])
size = [mx[i]-mn[i] for i in range(3)]
print("bbox min", [round(v,4) for v in mn])
print("bbox max", [round(v,4) for v in mx])
print("size", [round(v,4) for v in size])
