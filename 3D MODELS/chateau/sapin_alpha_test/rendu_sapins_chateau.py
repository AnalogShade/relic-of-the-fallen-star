import bpy,os
from mathutils import Vector
s=bpy.data.scenes['01 • Château amélioré — validation']
bpy.context.window.scene=s
d=bpy.data.cameras.new('Aperçu des sapins');c=bpy.data.objects.new('Aperçu des sapins',d);s.collection.objects.link(c)
c.location=(-46,62,38);c.rotation_euler=(Vector((-3,10,4))-c.location).to_track_quat('-Z','Y').to_euler()
d.type='ORTHO';d.ortho_scale=75;s.camera=c
s.render.engine='CYCLES';s.cycles.samples=16;s.cycles.use_denoising=True;s.cycles.transparent_max_bounces=64
s.render.resolution_x=1200;s.render.resolution_y=1000;s.render.resolution_percentage=100
s.render.image_settings.file_format='PNG';s.render.filepath=os.path.join(os.path.dirname(__file__),'chateau_sapins_apercu.png')
bpy.ops.render.render(write_still=True,scene=s.name)
