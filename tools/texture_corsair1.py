"""Re-texture corsair1.glb — decimate scan, cylindrical UV, КОРСАР-1 atlas.

Run:
  python tools/build_corsair1_tex.py
  blender --background --python tools/texture_corsair1.py
"""
import bpy, math

ROOT = "c:/Room45"
SRC  = ROOT + "/models/corsair1.glb"
OUT  = ROOT + "/models/corsair1_tex.glb"
ATLAS = ROOT + "/tex_corsair1.png"
RENDER = ROOT + "/_raw/_corsair1_render.png"

# Normalized rects, TOP-LEFT origin — must match build_corsair1_tex.py
RECTS = {
    "SIDE":      (0.0,    0.0,    1.0,    0.75),
    "CAP_PLUS":  (0.375,  0.75,   0.125,  0.25),
    "CAP_MINUS": (0.5,    0.75,   0.125,  0.25),
}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def import_mesh():
    bpy.ops.import_scene.gltf(filepath=SRC)
    meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    bpy.ops.object.select_all(action='DESELECT')
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return obj


def axis_info(obj):
    cos = [v.co for v in obj.data.vertices]
    mn = [min(c[i] for c in cos) for i in range(3)]
    mx = [max(c[i] for c in cos) for i in range(3)]
    size = [mx[i] - mn[i] for i in range(3)]
    long_a = max(range(3), key=lambda i: size[i])
    rest = [i for i in range(3) if i != long_a]
    # pick the thinner of the two cross-section axes as "v" for caps
    a, b = rest
    if size[a] <= size[b]:
        cross_a, cross_b = a, b
    else:
        cross_a, cross_b = b, a
    center = [(mn[i] + mx[i]) * 0.5 for i in range(3)]
    return mn, mx, size, long_a, cross_a, cross_b, center


def decimate(obj, target_ratio=0.02):
    before = len(obj.data.polygons)
    m = obj.modifiers.new("dec", 'DECIMATE')
    m.ratio = target_ratio
    bpy.ops.object.modifier_apply(modifier=m.name)
    # dissolve nearly-flat shading splits from the scan
    m2 = obj.modifiers.new("planar", 'DECIMATE')
    m2.decimate_type = 'DISSOLVE'
    m2.angle_limit = math.radians(12)
    bpy.ops.object.modifier_apply(modifier=m2.name)
    print(f"[decimate] {before} -> {len(obj.data.polygons)} polys")


def project_uv(obj):
    mn, mx, size, long_a, cross_a, cross_b, center = axis_info(obj)
    me = obj.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    uv = me.uv_layers.active.data

    def atlas_uv(u, v, key):
        rx, ry, rw, rh = RECTS[key]
        u = max(0.0, min(1.0, u))
        v = max(0.0, min(1.0, v))
        return (rx + u * rw, 1.0 - (ry + v * rh))

    def cap_uv(co, key):
        # radial coords on the end face -> square cap texture
        u = (co[cross_a] - center[cross_a]) / max(size[cross_a], 1e-6) * 0.5 + 0.5
        v = (co[cross_b] - center[cross_b]) / max(size[cross_b], 1e-6) * 0.5 + 0.5
        return atlas_uv(u, v, key)

    for poly in me.polygons:
        n = poly.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            if ax == long_a:
                key = "CAP_PLUS" if n[long_a] > 0 else "CAP_MINUS"
                uv[li].uv = cap_uv(co, key)
            else:
                ang = math.atan2(
                    co[cross_b] - center[cross_b],
                    co[cross_a] - center[cross_a],
                )
                u = ang / (2.0 * math.pi) + 0.5
                v = (co[long_a] - mn[long_a]) / max(size[long_a], 1e-6)
                uv[li].uv = atlas_uv(u, v, "SIDE")


def assign_material(obj):
    mat = bpy.data.materials.new("Corsair1")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    img = nt.nodes.new("ShaderNodeTexImage")
    img.image = bpy.data.images.load(ATLAS)
    nt.links.new(img.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.72
    bsdf.inputs["Metallic"].default_value = 0.0
    obj.data.materials.clear()
    obj.data.materials.append(mat)


def render_preview(obj):
    scene = bpy.context.scene
    c = obj.matrix_world.translation
    dim = max(obj.dimensions)
    cam_data = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_data)
    cam_data.type = 'ORTHO'
    cam_data.ortho_scale = dim * 2.5
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.location = (c.x, c.y - dim * 2.5, c.z + dim * 0.2)
    d = c - cam.location
    cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", 'SUN'))
    sun.data.energy = 3.5
    sun.rotation_euler = (math.radians(55), 0, math.radians(25))
    scene.collection.objects.link(sun)
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x = 800
    scene.render.resolution_y = 400
    scene.render.filepath = RENDER
    scene.world = bpy.data.worlds.new("W")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.85, 0.85, 0.85, 1)
    bpy.ops.render.render(write_still=True)
    print("[render]", RENDER)


def main():
    reset()
    obj = import_mesh()
    print(f"[import] dims={[round(d, 4) for d in obj.dimensions]} polys={len(obj.data.polygons)}")
    decimate(obj)
    project_uv(obj)
    assign_material(obj)
    bpy.ops.export_scene.gltf(
        filepath=OUT,
        export_format='GLB',
        use_selection=False,
    )
    print("[export]", OUT)
    render_preview(obj)


main()
