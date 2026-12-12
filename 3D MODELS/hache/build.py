import bpy,bmesh
from pathlib import Path
root=Path.cwd();o=bpy.data.objects['Camp_Billot_Hache_Rochers'];o.location=(0,0,0)
bm=bmesh.new();bm.from_mesh(o.data)
bmesh.ops.bisect_plane(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces),plane_co=(0,0,.125),plane_no=(0,0,1),clear_outer=True,dist=.000001)
edges=[e for e in bm.edges if e.is_boundary]
faces=bmesh.ops.holes_fill(bm,edges=edges,sides=0).get('faces',[])
wood=bpy.data.materials.new('Bois coupe');wood.diffuse_color=(.32,.19,.085,1);wood.use_nodes=True;wood.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=wood.diffuse_color;o.data.materials.append(wood)
for f in faces:f.material_index=len(o.data.materials)-1
unseen=set(bm.verts);groups=[]
while unseen:
 v=unseen.pop();stack=[v];group=[v]
 while stack:
  v=stack.pop()
  for e in v.link_edges:
   w=e.other_vert(v)
   if w in unseen:unseen.remove(w);stack.append(w);group.append(w)
 groups.append(group)
keep=max(groups,key=len)
bmesh.ops.delete(bm,geom=[v for g in groups if g is not keep for v in g],context='VERTS')
bm.to_mesh(o.data);bm.free()
bpy.ops.wm.save_as_mainfile(filepath=str(root/'3D MODELS/hache/camp_billot_sans_hache.blend'))
bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
bpy.ops.export_scene.gltf(filepath=str(root/'godot/assets/items/billot_sans_hache.glb'),use_selection=True,export_format='GLB')
for old in list(bpy.data.objects): bpy.data.objects.remove(old,do_unlink=True)
wood=bpy.data.materials.new('Manche noyer');wood.diffuse_color=(.23,.105,.035,1);wood.use_nodes=True;wood.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=wood.diffuse_color
steel=bpy.data.materials.new('Fer');steel.diffuse_color=(.38,.42,.46,1);steel.metallic=.75;steel.roughness=.45;steel.use_nodes=True;steel.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=steel.diffuse_color;steel.node_tree.nodes['Principled BSDF'].inputs['Metallic'].default_value=.75
bpy.ops.mesh.primitive_cylinder_add(vertices=8,radius=.032,depth=.68,location=(0,0,.17));handle=bpy.context.object;handle.name='Manche';handle.data.materials.append(wood)
verts=[(-.055,-.035,.43),(-.055,.035,.43),(-.055,-.035,.61),(-.055,.035,.61),(.24,-.018,.38),(.24,.018,.38),(.24,-.018,.65),(.24,.018,.65)]
mesh=bpy.data.meshes.new('Lame');mesh.from_pydata(verts,[],[(0,4,6,2),(1,3,7,5),(0,1,5,4),(2,6,7,3),(4,5,7,6),(0,2,3,1)]);blade=bpy.data.objects.new('Lame',mesh);bpy.context.collection.objects.link(blade);mesh.materials.append(steel)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.wm.save_as_mainfile(filepath=str(root/'3D MODELS/hache/hache_simple.blend'))
bpy.ops.export_scene.gltf(filepath=str(root/'godot/assets/items/axe.glb'),use_selection=True,export_format='GLB')


