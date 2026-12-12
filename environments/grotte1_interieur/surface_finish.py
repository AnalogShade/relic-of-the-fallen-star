import bpy, math, os, random
from mathutils import Vector, noise
s=bpy.context.scene;out=os.path.dirname(bpy.data.filepath);random.seed(751)
m=bpy.data.materials['Schiste humide / couleurs de sommets']
size=384
def periodic(x,y):
    # Blend four shifted noise fields so all tile edges match.
    def n(a,b):return noise.fractal(Vector((a*7,b*7,1.87)),1.0,2.0,4)
    return n(x,y)*(1-x)*(1-y)+n(x-1,y)*x*(1-y)+n(x,y-1)*(1-x)*y+n(x-1,y-1)*x*y
height=[]
for y in range(size):
    for x in range(size):
        u=x/size;v=y/size;n=periodic(u,v)
        veins=abs(math.sin(u*math.tau*4+v*math.tau*3+n*4))
        height.append(n*.65)
pixels=[];normals=[]
for y in range(size):
    for x in range(size):
        i=y*size+x;h=height[i];f=max(.28,min(1.6,.83+h*.95))
        warm=max(0,h-.3)*.038
        pixels.extend((.073*f+warm,.079*f+warm*.65,.086*f+warm*.3,1))
        dx=(height[y*size+(x+1)%size]-height[y*size+(x-1)%size])*7
        dy=(height[((y+1)%size)*size+x]-height[((y-1)%size)*size+x])*7
        n=Vector((-dx,-dy,1)).normalized();normals.extend((n.x*.5+.5,n.y*.5+.5,n.z*.5+.5,1))
def image(name,data,noncolor=False):
    im=bpy.data.images.new(name,width=size,height=size)
    if noncolor:im.colorspace_settings.name='Non-Color'
    im.pixels.foreach_set(data);im.filepath_raw=os.path.join(out,name+'.png');im.file_format='PNG';im.save();im.pack();return im
color=image('schiste_couleur',pixels);normal=image('schiste_normale',normals,True)
nodes=m.node_tree.nodes;links=m.node_tree.links;p=nodes.get('Principled BSDF')
tex=nodes.new('ShaderNodeTexImage');tex.image=color;tex.label='Texture minerale exportable'
links.new(tex.outputs['Color'],p.inputs['Base Color'])
tn=nodes.new('ShaderNodeTexImage');tn.image=normal
nm=nodes.new('ShaderNodeNormalMap');nm.inputs['Strength'].default_value=.3
links.new(tn.outputs['Color'],nm.inputs['Color']);links.new(nm.outputs['Normal'],p.inputs['Normal'])
p.inputs['Roughness'].default_value=.6
for ob in s.objects:
    if ob.type!='MESH' or m not in list(ob.data.materials):continue
    me=ob.data
    # Texture handles color; remove the previous color layer to avoid multiplying it twice at export.
    ca=me.color_attributes.get('MineralColor')
    if ca:me.color_attributes.remove(ca)
    uv=me.uv_layers.active or me.uv_layers.new(name='UV_mineral')
    for poly in me.polygons:
        n=poly.normal
        for li in poly.loop_indices:
            v=ob.matrix_world@me.vertices[me.loops[li].vertex_index].co
            if abs(n.z)>.55:u,w=v.x,v.y
            elif abs(n.x)>abs(n.y):u,w=v.y,v.z
            else:u,w=v.x,v.z
            uv.data[li].uv=(u/3.2,w/3.2)
# Tiny angular shards enrich peripheral rock piles; the playable center stays clear.
col=next(c for c in s.collection.children if c.name.startswith('04'))
parents=[o for o in col.objects if 'eboulis' in o.name.lower()]
for k in range(120):
    par=random.choice(parents);x,y,z=par.location
    # Most procedural spire rubble has real object translations.
    x+=random.uniform(-1.4,1.4);y+=random.uniform(-1.4,1.4)
    r=random.uniform(.07,.23)
    me=bpy.data.meshes.new('Eclat');me.from_pydata([(x-r,y-r,z),(x+r,y-r*.5,z),(x+r*.5,y+r,z),(x-r*.8,y+r*.6,z),(x,y,z+r*.6)],[],[(0,1,4),(1,2,4),(2,3,4),(3,0,4)])
    ob=bpy.data.objects.new('Eclat_schiste_'+str(k),me);col.objects.link(ob);me.materials.append(m)
    uv=me.uv_layers.new(name='UV_mineral')
    for li in range(len(me.loops)):
        v=me.vertices[me.loops[li].vertex_index].co;uv.data[li].uv=(v.x/3.2,v.y/3.2)
# Water gets gentle geometric ripples; no shader-specific animation is required.
watermat=next(o.data.materials[0] for o in s.objects if '_flaque_' in o.name)
nw=watermat.node_tree.nodes;lw=watermat.node_tree.links;pw=nw.get('Principled BSDF')
tex=nw.new('ShaderNodeTexImage');tex.image=normal
nm=nw.new('ShaderNodeNormalMap');nm.inputs['Strength'].default_value=.045
lw.new(tex.outputs['Color'],nm.inputs['Color']);lw.new(nm.outputs['Normal'],pw.inputs['Normal'])
pw.inputs['Roughness'].default_value=.19
s.cycles.samples=64
s.camera=bpy.data.objects['Camera / immersion'];s.camera.location=(30,-48,29)
s.camera.rotation_euler=(Vector((-1,-2,0))-s.camera.location).to_track_quat('-Z','Y').to_euler();s.camera.data.ortho_scale=48
s.render.resolution_x=1600;s.render.resolution_y=1100;s.render.resolution_percentage=90
s.render.filepath=os.path.join(out,'grotte1_detail_final.png')
bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
def preview():
    bpy.ops.render.render(write_still=True)
    return None
bpy.app.timers.register(preview,first_interval=1)
result={'textures':'packed PNG color + normal','detail_render':s.render.filepath}
