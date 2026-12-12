import bpy, os, math, sys
from mathutils import Vector
out=os.path.dirname(__file__)
suffix=sys.argv[sys.argv.index('--')+1] if '--' in sys.argv else ''
col=bpy.data.collections['TEST • Sapin à branches alpha']
root=bpy.data.objects['Sapin alpha • TEST 01']; root.location=(0,0,0)
s=bpy.data.scenes.new('Aperçu sapin'); s.collection.children.link(col)
world=bpy.data.worlds.new('Studio'); world.use_nodes=True
world.node_tree.nodes['Background'].inputs[0].default_value=(.15,.18,.22,1)
world.node_tree.nodes['Background'].inputs[1].default_value=.65; s.world=world
def obj(name,data,loc):
    o=bpy.data.objects.new(name,data);s.collection.objects.link(o);o.location=loc;return o
cam=obj('Camera aperçu',bpy.data.cameras.new('Camera aperçu'),(8,-12,6.8))
cam.rotation_euler=(Vector((0,0,3))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=7.8;s.camera=cam
for name,loc,power,size in [('Key',(1,-6,10),1500,7),('Fill',(-5,-2,5),900,6),('Rim',(3,5,8),1800,5)]:
    data=bpy.data.lights.new(name,'AREA');data.energy=power;data.shape='DISK';data.size=size
    o=obj(name,data,loc);o.rotation_euler=(Vector((0,0,3))-o.location).to_track_quat('-Z','Y').to_euler()
mesh=bpy.data.meshes.new('Sol');mesh.from_pydata([(-200,-200,-.02),(200,-200,-.02),(200,200,-.02),(-200,200,-.02)],[],[(0,1,2,3)])
ground=obj('Sol',mesh,(0,0,0)); mat=bpy.data.materials.new('Sol neutre');mat.diffuse_color=(.105,.12,.14,1);ground.data.materials.append(mat)
s.render.engine='CYCLES';s.cycles.samples=32;s.cycles.use_denoising=True
s.cycles.transparent_max_bounces=64
s.render.resolution_x=1000;s.render.resolution_y=1000;s.render.resolution_percentage=100
s.view_settings.view_transform='AgX';s.render.image_settings.file_format='PNG'
s.render.filepath=os.path.join(out,'sapin_apercu'+suffix+'.png')
bpy.context.window.scene=s
for a in bpy.context.screen.areas:
    if a.type=='VIEW_3D':
        a.spaces.active.region_3d.view_location=(0,0,3)
        a.spaces.active.region_3d.view_distance=10
        a.spaces.active.shading.type='MATERIAL'
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out,'Sapin_alpha_asset'+suffix+'.blend'))
bpy.ops.render.render(write_still=True,scene=s.name)
