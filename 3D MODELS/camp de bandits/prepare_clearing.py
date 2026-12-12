"""Export a camp variant of sector 02; keep the original Blender/GLB untouched."""
import bpy, json
from pathlib import Path
from mathutils import Vector
root=Path(r'C:\Users\Utilisateur\Documents\Dev\Jeux\Relic of the fallen star')
namespace={}
exec((root/'environments/foret_des_lueurs/expand_world.py').read_text(encoding='utf-8'),namespace)
source=bpy.data.collections['02_Vallee_des_sources']
scene=bpy.data.scenes.new('Vallee_Camp_Clairiere')
bpy.context.window.scene=scene
coll=bpy.data.collections.new('Export_Camp_Clairiere')
scene.collection.children.link(coll)
mapping={'01 Terrain':'Terrain-col','02 Eau':'Water','03 Arbres':'Wood-col','04 Canopée':'Leaves','05 Rochers':'Rocks-col','06 Sous-bois':'Undergrowth','07 Sentiers':'Paths','08 Repères':'Landmarks-col'}
removed=[]
for sub in source.children:
    key=sub.name.split(' / ')[-1]
    objects=[]
    for o in sub.objects:
        p=o.matrix_world.translation
        if key=='05 Rochers':
            p=sum((o.matrix_world@Vector(c) for c in o.bound_box),Vector())/8
        inside=((p.x-22)/5.8)**2+((p.y-60)/7.4)**2<1
        if key in ['03 Arbres','04 Canopée','05 Rochers','06 Sous-bois'] and inside:
            removed.append(o.name)
        else:objects.append(o)
    if not objects:continue
    o=namespace['merged'](mapping[key],objects,coll)
    for slot in o.material_slots:
        original=slot.material
        p=original.node_tree.nodes.get('Principled BSDF') if original.use_nodes else None
        color=tuple(p.inputs['Base Color'].default_value) if p else tuple(original.diffuse_color)
        if original.name.startswith('Sol'):color=(.18,.26,.085,1)
        m=bpy.data.materials.new(original.name+'_CampExport');m.use_nodes=True
        bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=color;bs.inputs['Roughness'].default_value=.85
        slot.material=m
dest=root/'godot/assets/environment/world/tile_02_vallee_camp.glb'
bpy.ops.export_scene.gltf(filepath=str(dest),export_format='GLB',use_active_scene=True,export_animations=False,export_cameras=False,export_lights=False)
(root/'3D MODELS/camp de bandits/clearing_manifest.json').write_text(json.dumps({'removed_from_variant':removed,'source_unchanged':str(bpy.data.filepath),'export':str(dest)},indent=2),encoding='utf-8')
print('CAMP_CLEARING',removed)
