"""Рендер иконки предмета: GLB → PNG на прозрачном фоне.

Запуск (headless):
  blender --background --python tools/render_icon.py -- <input.glb> <output.png>
"""
import bpy
import sys
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
glb_path = argv[0]
out_path = argv[1]

# Пустая сцена.
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# Импорт модели.
bpy.ops.import_scene.gltf(filepath=glb_path)

# Общий bounding box всех мешей.
meshes = [o for o in scene.objects if o.type == "MESH"]
min_c = Vector((1e9, 1e9, 1e9))
max_c = Vector((-1e9, -1e9, -1e9))
for o in meshes:
    for corner in o.bound_box:
        wc = o.matrix_world @ Vector(corner)
        for i in range(3):
            min_c[i] = min(min_c[i], wc[i])
            max_c[i] = max(max_c[i], wc[i])
center = (min_c + max_c) * 0.5
size = max((max_c - min_c).length, 0.001)

# Камера под углом 3/4.
cam_data = bpy.data.cameras.new("IconCam")
cam = bpy.data.objects.new("IconCam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam
direction = Vector((1.0, -1.0, 0.7)).normalized()
cam.location = center + direction * size * 1.6
look = center - cam.location
cam.rotation_euler = look.to_track_quat('-Z', 'Y').to_euler()
cam_data.lens = 50

# Свет.
light_data = bpy.data.lights.new("IconSun", type='SUN')
light_data.energy = 3.5
light = bpy.data.objects.new("IconSun", light_data)
scene.collection.objects.link(light)
light.rotation_euler = (0.6, 0.2, 0.4)

# Движок рендера (пробуем по очереди — id отличается между версиями Blender).
for eng in ('BLENDER_EEVEE_NEXT', 'BLENDER_EEVEE', 'BLENDER_WORKBENCH'):
    try:
        scene.render.engine = eng
        break
    except TypeError:
        continue

# Прозрачный PNG 256×256.
scene.render.film_transparent = True
scene.render.resolution_x = 256
scene.render.resolution_y = 256
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGBA'
scene.render.filepath = out_path

bpy.ops.render.render(write_still=True)
print("ICON WRITTEN:", out_path)
