import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)

for name in ["old_ussr_bath.glb", "washing_machine.glb"]:
    bpy.ops.import_scene.gltf(filepath=f"C:/Room45/models/{name}")
    obs = [o for o in bpy.context.scene.objects]
    for o in obs:
        print(f"{name}: obj={o.name} type={o.type} loc={[round(x,3) for x in o.location]} scale={[round(x,4) for x in o.scale]} rot={[round(x,4) for x in o.rotation_euler]}")
    for o in bpy.context.scene.objects:
        bpy.data.objects.remove(o, do_unlink=True)
