import bpy, math
from mathutils import Vector
TAU=math.pi*2
bpy.ops.wm.open_mainfile(filepath=r"C:\Room45\models\Cat.blend")
KEEP_CAT='Gato.003'; KEEP_RIG='rig.010'
cat=bpy.data.objects[KEEP_CAT]; rig=bpy.data.objects[KEEP_RIG]
for o in list(bpy.data.objects):
    if o.name not in (KEEP_CAT,KEEP_RIG): bpy.data.objects.remove(o,do_unlink=True)
# center, feet to z=0
mn=Vector((1e9,)*3); mx=Vector((-1e9,)*3)
for c in cat.bound_box:
    w=cat.matrix_world@Vector(c)
    for i in range(3): mn[i]=min(mn[i],w[i]); mx[i]=max(mx[i],w[i])
delta=Vector((-(mn.x+mx.x)/2,-(mn.y+mx.y)/2,-mn.z))
for o in (rig,cat):
    if o.parent is None: o.location+=delta
for pb in rig.pose.bones:
    if pb.name.startswith('DEF-'):
        for c in list(pb.constraints): pb.constraints.remove(c)
        pb.rotation_mode='XYZ'

# ---- render REST pose with real materials to confirm grey look ----
ctr=Vector((0,0,(mx.z-mn.z)/2))
world=bpy.data.worlds.new("W"); bpy.context.scene.world=world; world.use_nodes=True
[n for n in world.node_tree.nodes if n.type=="BACKGROUND"][0].inputs[1].default_value=1.2
sl=bpy.data.lights.new("S",'SUN'); sl.energy=4.0
so=bpy.data.objects.new("S",sl); bpy.context.collection.objects.link(so); so.rotation_euler=(math.radians(60),0,math.radians(20))
sc=bpy.context.scene
try: sc.render.engine='BLENDER_EEVEE_NEXT'
except: sc.render.engine='BLENDER_EEVEE'
sc.render.resolution_x=400; sc.render.resolution_y=470
cd=bpy.data.cameras.new("C"); cam=bpy.data.objects.new("C",cd); bpy.context.collection.objects.link(cam); sc.camera=cam
def shoot(loc,path):
    cam.location=Vector(loc); d=(ctr-cam.location).normalized()
    cam.rotation_euler=d.to_track_quat('-Z','Z').to_euler()
    sc.render.filepath=path; bpy.ops.render.render(write_still=True)
shoot((0,-1.7,ctr.z+0.12), r"C:\Room45\_raw\grey_front.png")
shoot((1.3,-1.1,ctr.z+0.3), r"C:\Room45\_raw\grey_34.png")

# ---- animations (legs walk, breathing idle, NO tail) ----
legs=[('DEF-thigh.L','DEF-shin.L',0.5,+1),('DEF-thigh.R','DEF-shin.R',0.0,+1),
      ('DEF-upper_arm.L','DEF-forearm.L',0.0,-1),('DEF-upper_arm.R','DEF-forearm.R',0.5,-1)]
spine=['DEF-spine.003','DEF-spine.004','DEF-spine.006']; SW=0.30; BD=0.40
legbones=[x for l in legs for x in l[:2]]
def key(bones,f):
    for b in bones:
        if b in rig.pose.bones: rig.pose.bones[b].keyframe_insert('rotation_euler',frame=f)
rig.animation_data_create(); rig.animation_data.action=None
walk=bpy.data.actions.new('Walk'); walk.use_fake_user=True; rig.animation_data.action=walk
CW=24
for f in list(range(1,CW+1,3))+[CW+1]:
    t=((f-1)%CW)/CW
    for up,lo,ph,bs in legs:
        a=TAU*(t-ph)
        rig.pose.bones[up].rotation_euler=(SW*math.sin(a),0,0)
        rig.pose.bones[lo].rotation_euler=(bs*BD*(0.5-0.5*math.cos(a)),0,0)
    key(legbones,f)
rig.animation_data.action=None
idle=bpy.data.actions.new('Idle'); idle.use_fake_user=True; rig.animation_data.action=idle
CI=48
for f in list(range(1,CI+1,4))+[CI+1]:
    t=((f-1)%CI)/CI
    for b in legbones: rig.pose.bones[b].rotation_euler=(0,0,0)
    br=0.025*math.sin(TAU*t)
    for b in spine: rig.pose.bones[b].rotation_euler=(br,0,0)
    key(legbones+spine,f)

for o in bpy.data.objects: o.select_set(o.name in (KEEP_CAT,KEEP_RIG))
bpy.context.view_layer.objects.active=rig
bpy.ops.export_scene.gltf(
    filepath=r"C:\Room45\models\cat_anim.glb", export_format='GLB', use_selection=True,
    export_animations=True, export_animation_mode='ACTIONS',
    export_def_bones=True, export_apply=False, export_yup=True, export_force_sampling=True)
print("GREY_EXPORT_OK")
