"""Run through Blender MCP in nael_low_poly_with_animations_004.blend."""
import bpy, math, pathlib, json, hashlib
from mathutils import Vector, Matrix
ROOT=pathlib.Path(bpy.data.filepath).parents[2]
R=bpy.data.objects['Armature'];M=bpy.data.objects['char1']

def curves(a):
    return [f for layer in a.layers for strip in layer.strips for bag in strip.channelbags for f in bag.fcurves]

def digest(a):
    return hashlib.sha256(repr([(f.data_path,f.array_index,[(tuple(k.co),tuple(k.handle_left),tuple(k.handle_right),k.interpolation) for k in f.keyframe_points]) for f in curves(a)]).encode()).hexdigest()

def aim(name,direction):
    p=R.pose.bones[name];q=(p.tail-p.head).rotation_difference(Vector(direction).normalized())
    mat=p.matrix.copy();head=mat.translation.copy();mat=q.to_matrix().to_4x4()@mat;mat.translation=head;p.matrix=mat
    bpy.context.view_layer.update()

def build_poses():
    assert pathlib.Path(bpy.data.filepath).name=='nael_low_poly_with_animations_004.blend'
    original={a.name:digest(a) for a in bpy.data.actions}
    R.animation_data.action=bpy.data.actions['Nael_Idle_Breathe_Loop'];bpy.context.scene.frame_set(1)
    base={p.name:p.matrix_basis.copy() for p in R.pose.bones}
    for name in ['Nael_Glide_Loop','Nael_Fall_Loop']:
        assert name not in bpy.data.actions
        a=bpy.data.actions.new(name);a.use_fake_user=True;R.animation_data.action=a
        for frame in range(1,62,5):
            phase=(frame-1)/60*math.tau
            for p in R.pose.bones:p.matrix_basis=Matrix.Identity(4) if 'Glide' in name else base[p.name]
            bpy.context.view_layer.update()
            glide='Glide' in name
            for side,sign in [('Left',1),('Right',-1)]:
                if glide:
                    aim(side+'Arm',(sign*.64,0,-.77))
                    aim(side+'ForeArm',(sign*.61,-.13,-.78))
                    fore=R.pose.bones[side+'ForeArm'];aim(side+'Hand',fore.tail-fore.head)
                else:
                    aim(side+'Arm',(sign*.65,.03,-.75))
                    aim(side+'ForeArm',(sign*.40,-.14,.80))
                    aim(side+'Hand',(sign*.55,-.16,-.30))
            aim('LeftUpLeg',(.06,0 if glide else -.45,-1))
            aim('LeftLeg',(.03,0 if glide else .65,-1))
            aim('RightUpLeg',(-.06,.06,-1))
            aim('RightLeg',(-.02,.16,-1))
            if glide:
                hip=R.pose.bones['Hips'];head=hip.head.copy()
                hip.matrix=Matrix.Translation(head)@Matrix.Rotation(math.pi/2,4,'X')@Matrix.Translation(-head)@hip.matrix
                bpy.context.view_layer.update()
            for p in R.pose.bones:
                p.rotation_mode='QUATERNION'
                p.keyframe_insert('location',frame=frame,group=p.name)
                p.keyframe_insert('rotation_quaternion',frame=frame,group=p.name)
                p.keyframe_insert('scale',frame=frame,group=p.name)
        for f in curves(a):
            for k in f.keyframe_points:k.interpolation='BEZIER'
    (pathlib.Path(bpy.data.filepath).parent/'glide_original_action_hashes.json').write_text(json.dumps(original,indent=2))
    R.animation_data.action=bpy.data.actions['Nael_Glide_Loop'];bpy.context.scene.frame_set(1)
    return {'new_actions':['Nael_Glide_Loop','Nael_Fall_Loop'],'old_actions_unchanged':all(digest(bpy.data.actions[n])==h for n,h in original.items())}


def export_ready():
    assert pathlib.Path(bpy.data.filepath).name=='nael_low_poly_with_animations_004.blend'
    active=R.animation_data.action;scale=R.scale.copy();tracks=[];selected=list(bpy.context.selected_objects)
    dest=ROOT/'godot/assets/characters/nael.glb'
    try:
        R.animation_data.action=None
        for name in ['Nael_Idle_Breathe_Loop','Nael_Walk_Loop','Nael_Run_Loop','Nael_Jump','Nael_Jump_InPlace','Nael_FrontFlip','Nael_FrontFlip_InPlace','Nael_Glide_Loop','Nael_Fall_Loop']:
            track=R.animation_data.nla_tracks.new();track.name=name;track.strips.new(name,1,bpy.data.actions[name]);tracks.append(track)
        for o in selected:o.select_set(False)
        R.select_set(True);M.select_set(True);bpy.context.view_layer.objects.active=R
        R.scale=(.1,.1,.1);bpy.context.view_layer.update()
        bpy.ops.export_scene.gltf(filepath=str(dest),export_format='GLB',use_selection=True,export_animation_mode='NLA_TRACKS',export_animations=True,export_cameras=False,export_lights=False,export_force_sampling=True)
    finally:
        for track in tracks:R.animation_data.nla_tracks.remove(track)
        R.scale=scale;R.animation_data.action=active;bpy.context.scene.frame_set(1)
        for o in bpy.context.selected_objects:o.select_set(False)
        for o in selected:o.select_set(True)
    return {'export':str(dest),'bytes':dest.stat().st_size}
