import bpy, random, math
from mathutils import Vector
random.seed(177)
scene=bpy.context.scene
canopy=bpy.data.collections['04 • Canopée']
mats=[bpy.data.materials['Feuillage • '+str(i)] for i in range(6)]
verts=[];faces=[];indices=[]
for o in list(canopy.objects):
    if not o.name.startswith('Couronne'):continue
    coords=[v.co.copy() for v in o.data.vertices]
    sx=max(abs(v.x) for v in coords);sy=max(abs(v.y) for v in coords);sz=max(abs(v.z) for v in coords)
    for vert in o.data.vertices:vert.co*=.86
    for i in range(150):
        az=random.uniform(0,6.283);zz=random.uniform(-.92,1);rr=math.sqrt(1-zz*zz)
        center=o.matrix_world @ Vector((sx*rr*math.cos(az)*.91,sy*rr*math.sin(az)*.91,sz*zz*.91))
        for j in range(3):
            a=az+j*2.1+random.uniform(-.5,.5);length=random.uniform(.20,.43);w=length*.45;d=Vector((math.cos(a),math.sin(a),random.uniform(-.25,.4)));side=Vector((-d.y,d.x,0));c=center+Vector((random.uniform(-.18,.18),random.uniform(-.18,.18),random.uniform(-.12,.12)))
            k=len(verts);verts.extend([c-d*length,c-side*w,c+Vector((0,0,.085)),c+d*length,c+side*w]);faces.extend([(k,k+1,k+2),(k+1,k+3,k+2),(k+3,k+4,k+2),(k+4,k,k+2)])
            idx=random.choices(range(6),[3,4,2,2,1,3])[0];indices.extend([idx]*4)
me=bpy.data.meshes.new('Feuilles • limbes pliés');me.from_pydata(verts,[],faces);me.update();ob=bpy.data.objects.new('Feuillage • feuilles sculptées',me);canopy.objects.link(ob)
for m in mats:me.materials.append(m)
for p,idx in zip(me.polygons,indices):p.material_index=idx
# Soft mist establishes distance without hiding the modeled foreground.
fog=bpy.data.materials.new('Brume • profondeur bleue');fog.use_nodes=True;n=fog.node_tree.nodes;n.clear();out=n.new('ShaderNodeOutputMaterial');vol=n.new('ShaderNodeVolumePrincipled');vol.inputs['Density'].default_value=.008;vol.inputs['Color'].default_value=(.62,.76,.75,1);vol.inputs['Anisotropy'].default_value=.3;fog.node_tree.links.new(vol.outputs['Volume'],out.inputs['Volume'])
bpy.ops.mesh.primitive_cube_add(size=1,location=(0,18,10));o=bpy.context.object;o.name='Atmosphère • brume de sous-bois';o.scale=(64,70,30);o.data.materials.append(fog)
for c in list(o.users_collection):c.objects.unlink(o)
bpy.data.collections['08 • Lumières et caméra'].objects.link(o);o.display_type='WIRE'
# Additional ground detail: hand-shaped mushroom caps and curved stems.
def material(name,color):
    m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True;m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(*color,1);return m
capmat=material('Champignons • ocre corail',(.55,.17,.065));stmat=material('Champignons • ivoire',(.63,.55,.35))
def ground(x,y):
    origin=Vector((x,y,20));hit,loc,n,idx=bpy.data.objects['Terrain • vallée sculptée'].ray_cast(origin,Vector((0,0,-1)));return loc.z if hit else 0
v=[];f=[];ix=[]
for px,py in [(-4,-6),(4,-5),(7,1),(-5,3),(9,8),(-3,-10)]:
    for j in range(6):
        x=px+random.uniform(-.6,.6);y=py+random.uniform(-.6,.6);z=ground(x,y);s=random.uniform(.12,.28);h=s*1.6
        base=len(v);rings=[(0,.19),(h*.7,.15),(h,.12),(h,.95),(h+s*.3,1),(h+s*.65,.65),(h+s*.78,.02)]
        for zz,rr in rings:
            for k in range(10):
                a=k*math.tau/10;v.append((x+math.cos(a)*s*rr+zz*.12,y+math.sin(a)*s*rr,z+zz))
        for r in range(len(rings)-1):
            for k in range(10):a=base+r*10+k;b=base+r*10+(k+1)%10;f.append((a,b,b+10,a+10));ix.append(0 if r<3 else 1)
me=bpy.data.meshes.new('Champignons • profils');me.from_pydata(v,[],f);me.materials.append(stmat);me.materials.append(capmat);o=bpy.data.objects.new('Champignons • colonies',me);bpy.data.collections['06 • Sous-bois'].objects.link(o)
for p,i in zip(me.polygons,ix):p.material_index=i;p.use_smooth=True
scene.camera.location=(20,-30,13.5);scene.camera.rotation_euler=(Vector((0,8,3.7))-scene.camera.location).to_track_quat('-Z','Y').to_euler();scene.camera.data.lens=43
bpy.data.lights['Soleil • fin d’après-midi'].energy=3.2
bpy.data.lights['Lisière • lumière dorée'].energy=3800
prefs=bpy.context.preferences.addons['cycles'].preferences;prefs.compute_device_type='OPTIX';prefs.get_devices()
for d in prefs.devices:d.use=d.type=='OPTIX'
scene.cycles.device='GPU';scene.cycles.samples=48
scene.render.filepath=bpy.path.abspath('//preview_v02.png')
bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
result={'leaf_faces':len(faces),'file':bpy.data.filepath}
def render_preview():
    bpy.ops.render.render(write_still=True)
    return None
bpy.app.timers.register(render_preview,first_interval=2)
