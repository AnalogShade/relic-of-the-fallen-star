import bpy,os,json,math
from mathutils import Matrix,Vector
out=os.path.dirname(__file__)
project=os.path.abspath(os.path.join(out,'..','..','..','godot'))
source=bpy.data.collections['Sapin']
scene=bpy.data.scenes['Sapin • Modèle source'];bpy.context.window.scene=scene
bpy.ops.object.select_all(action='DESELECT')
for o in source.objects:
    if o.type!='MESH':continue
    o.select_set(True)
    if 'Tronc' in o.name:
        m=bpy.data.materials.new('Sapin_Ecorce');m.use_nodes=True
        p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(.12,.055,.023,1);p.inputs['Roughness'].default_value=.95
        o.data=o.data.copy();o.data.materials.clear();o.data.materials.append(m)
bpy.ops.export_scene.gltf(filepath=os.path.join(project,'assets','environment','vegetation','sapin_alpha.glb'),export_format='GLB',use_selection=True,use_active_scene=True,export_animations=False,export_cameras=False,export_lights=False)
T=Matrix.Translation(Vector((-226,32,12)))@Matrix.Rotation(math.pi/2-.35,4,'Z')@Matrix.Translation(Vector((-2,-4,0)))
placements=[]
for o in bpy.data.collections['05 • Sapins du château'].objects:
    p=T@o.location
    placements.append({'name':o.name,'position':[p.x,p.z,-p.y],'scale':[o.scale.x,o.scale.z,o.scale.y],'yaw':o.rotation_euler.z+math.pi/2-.35})
with open(os.path.join(project,'assets','environment','vegetation','sapins_chateau.json'),'w',encoding='utf8') as f:json.dump(placements,f,indent=2,ensure_ascii=False)
