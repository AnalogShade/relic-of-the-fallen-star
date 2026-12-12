"""Export V3 to a separate GLB with sampled IK; do not modify the source blend."""
import bpy,json
from pathlib import Path
root=Path(__file__).parent
source_rig=bpy.data.objects['V3 • RIG Crystalmaw']
source_mesh=bpy.data.objects['V3 • Crystalmaw • maillage animé']
for track in source_rig.animation_data.nla_tracks:track.mute=True
for bone in source_rig.pose.bones:
    bone.location=(0,0,0);bone.rotation_euler=(0,0,0);bone.scale=(1,1,1)
bpy.context.scene.frame_set(1);bpy.context.view_layer.update()
scene=bpy.data.scenes.new('Crystalmaw_Game_Export');bpy.context.window.scene=scene
rig=source_rig.copy();rig.data=source_rig.data.copy();rig.name='CrystalmawRig';scene.collection.objects.link(rig)
rig.animation_data.action=None
names={'V3_01_Idle':'Lake_Idle','V3_02_Emerge':'Lake_Emerge','V3_03_Spit':'Lake_Spit','V3_04_WalkSlow_InPlace':'Lake_Walk'}
for track in list(rig.animation_data.nla_tracks):
    if track.name not in names:
        rig.animation_data.nla_tracks.remove(track);continue
    name=names[track.name];track.name=name;track.mute=False
    strip=track.strips[0];strip.name=name;action=strip.action.copy();action.name=name;strip.action=action
for bone in rig.pose.bones:
    for constraint in bone.constraints:
        if getattr(constraint,'target',None)==source_rig:constraint.target=rig
        if getattr(constraint,'pole_target',None)==source_rig:constraint.pole_target=rig
mesh=source_mesh.copy();mesh.data=source_mesh.data.copy();mesh.name='Crystalmaw_Mesh';scene.collection.objects.link(mesh);mesh.parent=rig
for mod in mesh.modifiers:
    if mod.type=='ARMATURE':mod.object=rig
bpy.ops.object.select_all(action='DESELECT');rig.select_set(True);mesh.select_set(True);bpy.context.view_layer.objects.active=rig
scene.render.fps=24;scene.frame_start=1;scene.frame_end=121
out=root.parents[1]/'godot/assets/enemies/lake_monster/crystalmaw_v003.glb'
out.parent.mkdir(parents=True,exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',use_selection=True,use_active_scene=True,export_animations=True,export_animation_mode='NLA_TRACKS',export_force_sampling=True,export_frame_range=False,export_cameras=False,export_lights=False,export_yup=True,export_extras=False,export_current_frame=False,export_def_bones=False)
print('CRYSTALMAW_GODOT_EXPORT',str(out),out.stat().st_size,flush=True)
