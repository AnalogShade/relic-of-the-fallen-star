"""Export du décor des Battements depuis les trois sources Blender versionnées.
blender --background --factory-startup --python tools/export_earthbeats.py
Les sources restent inchangées. Godot génère les LOD à l'import.
"""
import bpy,sys
from pathlib import Path
root=Path(__file__).resolve().parents[1]
out=root/'godot/assets/environment/earthbeats'
out.mkdir(parents=True,exist_ok=True)
models=root/'3D MODELS'/'Les battements de la terre'
for name,file in [('windfall','01_Tronc_deracine/Tronc_deracine_001.blend'),('edge','02_Arbre_partiellement_corrompu/Arbre_partiellement_corrompu_002.blend'),('monument','03_Arbre_monumental_du_cratere/Arbre_monumental_005.blend')]:
 bpy.ops.wm.open_mainfile(filepath=str(models/file),load_ui=False,use_scripts=False)
 for o in bpy.context.scene.objects:
  if o.type!='MESH':continue
  if o.name.startswith("03"):
   o.name="Crown"
   # Preserve vertex colours in glTF. The custom shader recreates the leaf
   # tint, cutout and backlighting, which are not portable Blender nodes.
   for i,m in enumerate(o.data.materials):
    m.name='Pale' if i else 'Shade'
    nt=m.node_tree
    im=next(n.image for n in nt.nodes if n.type=='TEX_IMAGE')
    nt.nodes.clear()
    image=nt.nodes.new('ShaderNodeTexImage');image.image=im
    bs=nt.nodes.new('ShaderNodeBsdfPrincipled')
    output=nt.nodes.new('ShaderNodeOutputMaterial')
    nt.links.new(image.outputs["Color"],bs.inputs['Base Color'])
    nt.links.new(image.outputs['Alpha'],bs.inputs['Alpha'])
    nt.links.new(bs.outputs[0],output.inputs['Surface'])
   # UV2.x drives the wind only at the flexible ends.
   layer=o.data.uv_layers.new(name='Wind')
   for loop in o.data.loops:
    layer.data[loop.index].uv=(o.vertex_groups[0].weight(loop.vertex_index),.5)
  elif name!='monument':o.name=name.title()
 for im in bpy.data.images:
  if im.type=='IMAGE' and im.size[0]>2048:
   im.scale(2048,2048)
   im.pack()
 bpy.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),export_format='GLB',
  export_vertex_color='ACTIVE',export_materials='EXPORT',export_apply=True,export_animations=False,
  export_yup=True,export_cameras=False,export_lights=False)

