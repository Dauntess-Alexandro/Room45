import bpy
from mathutils import Vector

bpy.ops.wm.read_factory_settings(use_empty=True)

results = {}
for name in ["old_ussr_bath.glb", "washing_machine.glb"]:
    bpy.ops.import_scene.gltf(filepath=f"C:/Room45/models/{name}")
    obs = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    if obs:
        world_corners = []
        for o in obs:
            for corner in o.bound_box:
                world_corners.append(o.matrix_world @ Vector(corner))
        xs = [c.x for c in world_corners]
        ys = [c.y for c in world_corners]
        zs = [c.z for c in world_corners]
        size = [round(max(xs)-min(xs),3), round(max(ys)-min(ys),3), round(max(zs)-min(zs),3)]
        results[name] = size
    for o in bpy.context.scene.objects:
        bpy.data.objects.remove(o, do_unlink=True)

print("SIZES:", results)
