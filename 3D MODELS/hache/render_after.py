import bpy
from pathlib import Path
from mathutils import Vector
root=Path.cwd();o=bpy.data.objects['Camp_Billot_Hache_Rochers']
for x in list(bpy.data.objects):
 if x!=o:bpy.data.objects.remove(x,do_unlink=True)
o.location=(0,0,0)
scene=bpy.context.scene
bpy.ops.object.camera_add(location=(.55,-.7,.48));cam=bpy.context.object;cam.rotation_euler=(Vector((0,0,.10))-cam.location).to_track_quat('-Z','Y').to_euler();scene.camera=cam
bpy.ops.object.light_add(type='AREA',location=(.3,-.4,.65));bpy.context.object.data.energy=35;bpy.context.object.data.size=.6
scene.render.engine='CYCLES';scene.cycles.samples=16;scene.render.resolution_x=800;scene.render.resolution_y=800;scene.render.resolution_percentage=100
scene.render.filepath=str(root/'3D MODELS/hache/billot_apres.png');bpy.ops.render.render(write_still=True)
