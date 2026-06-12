import bpy
import bmesh

bpy.ops.wm.read_factory_settings(use_empty=True)

mesh = bpy.data.meshes.new("Baseboard")
obj = bpy.data.objects.new("Baseboard", mesh)
bpy.context.scene.collection.objects.link(obj)

bm = bmesh.new()

# Cross-section: Y = thickness out from wall, Z = height
# 1.5cm thick, 9.5cm tall, chamfer on top-front edge
profile = [
    (0.000, 0.000),  # bottom-back
    (0.015, 0.000),  # bottom-front
    (0.015, 0.082),  # front, below chamfer
    (0.006, 0.095),  # chamfer break
    (0.000, 0.095),  # top-back
]

n = len(profile)
vs0 = [bm.verts.new((0.0, p[0], p[1])) for p in profile]
vs1 = [bm.verts.new((1.0, p[0], p[1])) for p in profile]

for i in range(n - 1):
    bm.faces.new([vs0[i], vs1[i], vs1[i+1], vs0[i+1]])

# back face (wall side)
bm.faces.new([vs0[4], vs1[4], vs1[0], vs0[0]])
# end caps
bm.faces.new([vs0[0], vs0[1], vs0[2], vs0[3], vs0[4]])
bm.faces.new([vs1[4], vs1[3], vs1[2], vs1[1], vs1[0]])

bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
bm.to_mesh(mesh)
bm.free()

mat = bpy.data.materials.new("BaseboardMat")
mat.use_nodes = True
bsdf = mat.node_tree.nodes["Principled BSDF"]
bsdf.inputs["Base Color"].default_value = (0.92, 0.92, 0.90, 1.0)
bsdf.inputs["Roughness"].default_value = 0.25
obj.data.materials.append(mat)

bpy.ops.export_scene.gltf(
    filepath="C:/Room45/models/baseboard.glb",
    use_selection=False,
    export_format='GLB',
    export_yup=True,
)
print("DONE: exported C:/Room45/models/baseboard.glb")
print(f"Verts: {len(mesh.vertices)}, Faces: {len(mesh.polygons)}")
