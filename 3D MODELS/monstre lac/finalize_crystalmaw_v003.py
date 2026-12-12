"""Recovery finalization from the already-saved V3. No source or Godot changes."""
import bpy
from pathlib import Path
from mathutils import Vector
root=Path(__file__).parent
sc=bpy.context.scene
rig=bpy.data.objects['V3 • RIG Crystalmaw']
for track in rig.animation_data.nla_tracks:track.mute=track.name!='V3_07_Demo_Complete'
sc.frame_start=1;sc.frame_end=757;sc.frame_step=1;sc.frame_set(145)
for marker in list(sc.timeline_markers):sc.timeline_markers.remove(marker)
for label,frame in [('SURGISSEMENT',1),('A LA SURFACE',121),('PREPARATION TIR',169),('TIR',225),('MARCHE LENTE',277),('DEMI-TOUR',469),('RETOUR AU LAC',529),('IMMERSION',709)]:sc.timeline_markers.new(label,frame=frame)
fx=bpy.data.collections.get('V3 • FX aperçu du tir — hors modèle')
if not fx:
    fx=bpy.data.collections.new('V3 • FX aperçu du tir — hors modèle');sc.collection.children.link(fx)
    def link(ob):
        for collection in list(ob.users_collection):collection.objects.unlink(ob)
        fx.objects.link(ob)
    def material(name,color):
        mat=bpy.data.materials.new(name);mat.diffuse_color=(*color,1);mat.use_nodes=True
        p=mat.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Emission Color'].default_value=(*color,1);p.inputs['Emission Strength'].default_value=2.5;p.inputs['Roughness'].default_value=.3
        return mat
    def driver(ob,path,index,expression):
        d=ob.driver_add(path,index).driver;d.expression=expression;v=d.variables.new();v.name='charge';v.type='SINGLE_PROP';v.targets[0].id=rig;v.targets[0].data_path='pose.bones["throat"].scale[0]'
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2,radius=.45,location=(0,-9.9,6.5));charge=bpy.context.object;link(charge);charge.name='V3 • FX charge dans la gueule';charge.data.materials.append(material('V3 • énergie de charge',(1,.26,.07)))
    con=charge.constraints.new('CHILD_OF');con.target=rig;con.subtarget='head';con.inverse_matrix=rig.data.bones['head'].matrix_local.inverted()
    for axis in range(3):driver(charge,'scale',axis,'max(.001,(charge-1)*5)')
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2,radius=.5,location=(0,-11,6.5));shot=bpy.context.object;link(shot);shot.name='V3 • FX crachat démonstration';shot.data.materials.append(material('V3 • projectile aqueux',(.12,.50,.55)))
    for axis in range(3):driver(shot,'scale',axis,'1 if charge>1.01 and ((57<=frame<=81) or (225<=frame<=249)) else .001')
    driver(shot,'location',1,'-11-max(0,(frame-168 if frame>168 else frame)-57)*.8')
    muzzle=bpy.data.objects.new('V3 • Muzzle — départ du tir',None);fx.objects.link(muzzle);muzzle.location=(0,-10.6,6.5);muzzle.empty_display_type='ARROWS';muzzle.empty_display_size=.6
    con=muzzle.constraints.new('CHILD_OF');con.target=rig;con.subtarget='head';con.inverse_matrix=rig.data.bones['head'].matrix_local.inverted()
sc.camera=bpy.data.objects['V3 • caméra présentation']
sc.camera.data.ortho_scale=37;sc.camera.location=(29,-32,18);sc.camera.rotation_euler=(Vector((0,-2,3.5))-sc.camera.location).to_track_quat('-Z','Y').to_euler()
sc.render.resolution_x=1500;sc.render.resolution_y=1000;sc.render.filepath=str(root/'crystalmaw_v003_apercu.png')
bpy.ops.object.select_all(action='DESELECT');rig.select_set(True);bpy.context.view_layer.objects.active=rig
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.region_3d.view_perspective='CAMERA';area.spaces.active.overlay.show_overlays=False
        elif area.type=='PROPERTIES' and screen.name=='Layout':
            area.type='NLA_EDITOR'
guide=bpy.data.texts.get('V3 — LIRE MOI') or bpy.data.texts.new('V3 — LIRE MOI')
guide.clear();guide.write((root/'README_V003.md').read_text(encoding='utf-8'))
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(root/'monstre_lac_v003.blend'))
print('CRYSTALMAW_V3_FINAL_SAVED',flush=True)
bpy.ops.render.render(write_still=True)
print('CRYSTALMAW_V3_FINAL_RENDERED',flush=True)
