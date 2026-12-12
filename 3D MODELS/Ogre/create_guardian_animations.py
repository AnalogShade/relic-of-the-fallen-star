"""Extend Ogre_002 without touching its mesh, weights or existing actions."""
import bpy
import math
import json
from pathlib import Path
from mathutils import Vector, Quaternion

ROOT = Path(bpy.data.filepath).parent
PROJECT = ROOT.parent.parent
OUT = PROJECT / 'diagnostics/ogre_quest_20261021'
OUT.mkdir(parents=True, exist_ok=True)
# Reuse the exact pose/leg helpers used to validate this character's existing rig.
helpers = (ROOT / 'validation_idle_marche/creation_actions.py').read_text(encoding='utf-8')
exec(helpers.split('result=[create(')[0])
rig.animation_data_create()
for track in rig.animation_data.nla_tracks:
    track.mute = True
scene.render.fps = 24

def blend_keys(keys, frame):
    for a, b in zip(keys, keys[1:]):
        if a[0] <= frame <= b[0]:
            t = (frame-a[0]) / (b[0]-a[0])
            t = t*t*(3-2*t)
            return [x+(y-x)*t for x,y in zip(a[1:], b[1:])]
    return list(keys[-1][1:])

KICK = [(1,0,0,0,0), (9,.20,.19,-8,-10), (14,.40,.32,-13,-24),
        (17,-.63,.56,-9,9), (20,-.70,.57,-10,12), (29,-.28,.20,-2,0), (41,0,0,0,0), (49,0,0,0,0)]

def sleeping_pose(t, breathe=0):
    # Seated at the edge of the entrance, feet in front, head resting on chest.
    hips=rig.pose.bones[P+'Hips']
    hips.location=hips.bone.matrix_local.to_3x3().inverted() @ Vector((0,.04*t,-.52*t))
    rot('Spine',(1,0,0),12*t+breathe)
    rot('Spine1',(1,0,0),9*t)
    rot('Spine2',(1,0,0),5*t+breathe*.5)
    rot('Head',(1,0,0),24*t)
    for side,sign in [('Left',1),('Right',-1)]:
        rot(side+'Arm',(0,1,0),sign*20*t)
        rot(side+'ForeArm',(1,0,0),-38*t)
        rot(side+'Hand',(1,0,0),15*t)
    bpy.context.view_layer.update()
    for side,sign in [('Left',1),('Right',-1)]:
        target=rig.data.bones[P+side+'Foot'].head_local.copy()
        target += Vector((sign*.045*t,-.32*t,0))
        leg(side,target,0)

def pose(kind, frame, end):
    reset()
    phase=(frame-1)/(end-1)
    upper(0,False)
    if kind == 'Guardian_Kick':
        forward,lift,lean,arm = blend_keys(KICK,frame)
        hips=rig.pose.bones[P+'Hips']
        weight=math.sin(math.pi*min(1,(frame-1)/40))**2
        hips.location=hips.bone.matrix_local.to_3x3().inverted() @ Vector((.065*weight,.025*weight,-.02*weight))
        rot('Spine',(1,0,0),lean)
        rot('Spine2',(0,0,1),-8*weight)
        rot('LeftArm',(1,0,0),arm)
        rot('RightArm',(1,0,0),-arm*.7)
        rot('LeftForeArm',(1,0,0),-22*weight)
        rot('RightForeArm',(1,0,0),-25*weight)
        bpy.context.view_layer.update()
        for side in ['Left','Right']:
            target=rig.data.bones[P+side+'Foot'].head_local.copy()
            if side=='Right': target += Vector((0,forward,lift))
            leg(side,target,-18*weight if side=='Right' else 0)
    elif kind == 'Guardian_Drowsy':
        t=phase
        rot('Spine',(1,0,0),7*t+3*t*math.sin(phase*math.tau*2))
        rot('Spine2',(0,1,0),5*t*math.sin(phase*math.tau*1.5))
        rot('Head',(1,0,0),15*t+6*t*math.sin(phase*math.tau*2))
        rot('Head',(0,1,0),5*t*math.sin(phase*math.tau))
        rot('LeftForeArm',(1,0,0),-15*t)
        bpy.context.view_layer.update()
        for side in ['Left','Right']: leg(side,rig.data.bones[P+side+'Foot'].head_local.copy())
    elif kind == 'Guardian_Sit_Sleep':
        t=phase*phase*(3-2*phase)
        sleeping_pose(t)
    else:
        sleeping_pose(1,.65*math.sin(phase*math.tau))

report=[]
for name,end in [('Guardian_Kick',49),('Guardian_Drowsy',97),('Guardian_Sit_Sleep',97),('Guardian_Sleep',121)]:
    action=bpy.data.actions.new(name)
    action.use_fake_user=True
    rig.animation_data.action=action
    for frame in range(1,end+1):
        scene.frame_set(frame)
        pose(name,frame,end)
        for pb in rig.pose.bones:
            pb.keyframe_insert(data_path='rotation_quaternion', frame=frame, group=pb.name)
            if pb.name == P+'Hips': pb.keyframe_insert(data_path='location', frame=frame, group=pb.name)
    for layer in action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                for curve in bag.fcurves:
                    for key in curve.keyframe_points: key.interpolation='LINEAR'
    action['fps']=24
    action['loop']= name=='Guardian_Sleep'
    if name=='Guardian_Kick': action['impact_frame']=17
    report.append({'name':name,'frames':end,'seconds':(end-1)/24})

rig.animation_data.action=bpy.data.actions['Idle_Respiration']
scene.frame_set(1)
scene.frame_start=1
scene.frame_end=121
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'Ogre_003_guardian.blend'))
bpy.ops.object.select_all(action='DESELECT')
rig.select_set(True)
mesh.select_set(True)
bpy.context.view_layer.objects.active=rig
asset=PROJECT/'godot/assets/characters/ogre_guardian.glb'
bpy.ops.export_scene.gltf(filepath=str(asset), export_format='GLB', use_selection=True,
    export_animations=True, export_animation_mode='ACTIONS', export_frame_range=False,
    export_force_sampling=True, export_skins=True, export_morph=False,
    export_materials='EXPORT', export_yup=True)
(OUT/'animations.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print('GUARDIAN_EXPORT',asset,report)

# Contact-sheet source frames; preview changes are intentionally not saved in the blend.
from mathutils import Vector
camera=next(o for o in bpy.data.objects if o.type=='CAMERA')
camera.location=(3,-5,2.5)
camera.rotation_euler=(Vector((0,0,.85))-camera.location).to_track_quat('-Z','Y').to_euler()
camera.data.type='ORTHO'
camera.data.ortho_scale=2.45
scene.camera=camera
scene.render.engine='CYCLES'
scene.cycles.samples=12
scene.render.resolution_x=420
scene.render.resolution_y=420
scene.render.resolution_percentage=100
scene.world.color=(.28,.28,.28)
for loc,power,size in [((2,-3,4),450,4),((-3,-1,2),250,3)]:
    data=bpy.data.lights.new('GuardianPreview','AREA');data.energy=power;data.shape='DISK';data.size=size
    light=bpy.data.objects.new('GuardianPreview',data);scene.collection.objects.link(light);light.location=loc
    light.rotation_euler=(Vector((0,0,.9))-light.location).to_track_quat('-Z','Y').to_euler()
for name,frame in [('Guardian_Kick',1),('Guardian_Kick',14),('Guardian_Kick',18),('Guardian_Kick',35),('Guardian_Drowsy',70),('Guardian_Sit_Sleep',50),('Guardian_Sleep',1),('Guardian_Sleep',60)]:
    rig.animation_data.action=bpy.data.actions[name]
    scene.frame_set(frame)
    scene.render.filepath=str(OUT/f'{name}_{frame:03}.png')
    bpy.ops.render.render(write_still=True)
