import bpy
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath="C:/Room45/bathroom_tile_color_3d_scan.glb")
for o in bpy.context.scene.objects:
    print(f"name='{o.name}' type={o.type} parent={o.parent.name if o.parent else None}")
