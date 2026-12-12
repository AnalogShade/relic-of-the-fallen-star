"""Add reusable harvest colonies and fishing rod to Foret_des_lueurs7 via MCP."""
import bpy, math, pathlib
from mathutils import Vector

root = pathlib.Path(bpy.data.filepath).parents[2]
assert pathlib.Path(bpy.data.filepath).name == 'Foret_des_lueurs7.blend'
assert '15 • Récolte et équipement' not in bpy.data.collections
collection = bpy.data.collections.new('15 • Récolte et équipement')
bpy.context.scene.collection.children.link(collection)
out = root / 'godot/assets/items'
out.mkdir(parents=True, exist_ok=True)
selected = list(bpy.context.selected_objects)
active = bpy.context.view_layer.objects.active

def export(objects, name):
    bpy.ops.object.select_all(action='DESELECT')
    for obj in objects: obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(filepath=str(out/name), export_format='GLB', use_selection=True, use_active_scene=True, export_yup=True)

# Each connected component is one complete mushroom. Group by proximity.
source = bpy.data.objects['Champignons • colonies']
mesh = source.data
adj = [[] for v in mesh.vertices]
for edge in mesh.edges:
    a,b = edge.vertices; adj[a].append(b); adj[b].append(a)
seen=set(); components=[]
for index in range(len(adj)):
    if index in seen: continue
    stack=[index]; seen.add(index); ids=[]
    while stack:
        v=stack.pop(); ids.append(v)
        for n in adj[v]:
            if n not in seen: seen.add(n); stack.append(n)
    center=sum((source.matrix_world@mesh.vertices[v].co for v in ids),Vector())/len(ids)
    components.append((ids,center))
groups=[]
for ids, center in components:
    group=next((g for g in groups if (g[0][1]-center).length<2.4),None)
    if group is None: groups.append([(ids,center)])
    else: group.append((ids,center))
colonies=[]
for index,group in enumerate(groups):
    ids=sorted(v for comp,_ in group for v in comp); lookup={v:i for i,v in enumerate(ids)}
    faces=[p for p in mesh.polygons if p.vertices[0] in lookup]
    data=bpy.data.meshes.new('Harvest colony mesh')
    data.from_pydata([source.matrix_world@mesh.vertices[v].co for v in ids],[],[[lookup[v] for v in p.vertices] for p in faces])
    for mat in mesh.materials: data.materials.append(mat)
    for p,old in zip(data.polygons,faces): p.material_index=old.material_index
    obj=bpy.data.objects.new('HarvestColony_%02d'%index,data); collection.objects.link(obj)
    obj['item_id']='mushroom'; obj['quantity']=len(group)
    colonies.append(obj)
export(colonies,'mushroom_colonies.glb')
# Preserve original modeling object, show the separate copies instead.
source.hide_render=True; source.hide_set(True)

def material(name,color,metallic=0):
    m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
    bs=m.node_tree.nodes.get('Principled BSDF'); bs.inputs['Base Color'].default_value=(*color,1)
    bs.inputs['Metallic'].default_value=metallic; bs.inputs['Roughness'].default_value=.65
    return m
wood=material('Canne • noisetier',(.32,.16,.055))
cork=material('Canne • poignée en liège',(.56,.35,.16))
iron=material('Canne • bronze ancien',(.24,.27,.21),.65)
line_mat=material('Canne • fil de lin',(.76,.69,.48))
rod=[]
def beam(name,a,b,r,mat,r2=None):
    a,b=Vector(a),Vector(b); d=b-a
    bpy.ops.mesh.primitive_cone_add(vertices=10,radius1=r,radius2=r if r2 is None else r2,depth=d.length,location=(a+b)/2)
    obj=bpy.context.object; obj.name=name; obj.rotation_euler=d.to_track_quat('Z','Y').to_euler()
    for c in list(obj.users_collection): c.objects.unlink(obj)
    collection.objects.link(obj); obj.data.materials.append(mat); rod.append(obj)
    return obj
beam('Rod_Grip',(0,0,-.12),(0,0,.28),.045,cork)
beam('Rod_Hazel',(0,0,.28),(.08,0,2.05),.022,wood,.006)
beam('Rod_Reel_Axle',(0,-.04,.12),(0,-.14,.12),.018,iron)
beam('Rod_Reel',(0,-.10,.12),(0,-.15,.12),.09,iron)
beam('Rod_Spool',(0,-.151,.12),(0,-.16,.12),.06,line_mat)
beam('Rod_Reel_Handle',(.06,-.17,.12),(.11,-.17,.12),.012,wood)
for z in [.55,1.05,1.5,2.0]:
    x=.08*(z-.28)/1.77
    bpy.ops.mesh.primitive_torus_add(major_radius=.023,minor_radius=.004,major_segments=12,minor_segments=6,location=(x,-.028,z))
    obj=bpy.context.object; obj.name='Rod_Line_Guide'
    for c in list(obj.users_collection): c.objects.unlink(obj)
    collection.objects.link(obj); obj.data.materials.append(iron); rod.append(obj)
beam('Rod_Fishing_Line',(0,-.04,.2),(.08,-.03,2.05),.002,line_mat)
export(rod,'fishing_rod.glb')
# Model is horizontal on the rear interior wall, matching the Godot room transform.
from mathutils import Matrix
mount=Matrix.Translation(Vector((-57.12,3.08,13.937393)))@Matrix.Rotation(math.pi/2,4,'Y')
for obj in rod: obj.matrix_world=mount@obj.matrix_world
interior=bpy.data.scenes.get('Cabane • Intérieur')
if interior: interior.collection.children.link(collection)
bpy.ops.object.select_all(action='DESELECT')
for obj in selected:
    if obj.name in bpy.context.view_layer.objects: obj.select_set(True)
bpy.context.view_layer.objects.active=active
bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
result={'colonies':len(colonies),'mushrooms':len(components),'rod_parts':len(rod),'saved':bpy.data.filepath}
