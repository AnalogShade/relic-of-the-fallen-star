import bpy,bmesh,json
from mathutils import Vector
from pathlib import Path
root=Path.cwd()
o=bpy.data.objects['Camp_Billot_Hache_Rochers']
bm=bmesh.new();bm.from_mesh(o.data); unseen=set(bm.verts); parts=[]
while unseen:
 v=unseen.pop(); stack=[v]; group=[v]
 while stack:
  for e in stack.pop().link_edges:
   w=e.other_vert(group[0]) if False else None
   for w in e.verts:
    if w in unseen: unseen.remove(w);stack.append(w);group.append(w)
 parts.append(dict(n=len(group),min=[min(v.co[i] for v in group) for i in range(3)],max=[max(v.co[i] for v in group) for i in range(3)]))
print('PARTS',json.dumps(sorted(parts,key=lambda p:-p['n'])[:25]))
for x in bpy.data.objects: x.hide_render=x!=o
o.location=(0,0,0)
scene=bpy.context.scene
bpy.ops.object.camera_add(location=(.55,-.7,.48));cam=bpy.context.object;cam.rotation_euler=(Vector((0,0,.10))-cam.location).to_track_quat('-Z','Y').to_euler();scene.camera=cam
bpy.ops.object.light_add(type='AREA',location=(.3,-.4,.65));bpy.context.object.data.energy=35;bpy.context.object.data.shape='DISK';bpy.context.object.data.size=.6
scene.render.engine='CYCLES';scene.cycles.samples=16;scene.render.resolution_x=800;scene.render.resolution_y=800;scene.render.resolution_percentage=100
scene.render.filepath=str(root/'3D MODELS/hache/billot_avant.png');bpy.ops.render.render(write_still=True)
