import bpy, bmesh, math, random, os
from mathutils import Vector, noise
random.seed(9751)
s=bpy.context.scene
out=os.path.dirname(bpy.data.filepath)
cols={c.name[:2]:c for c in s.collection.children}
def material(name,color,rough=.6,emission=0):
    m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Roughness'].default_value=rough
    if emission:p.inputs['Emission Color'].default_value=(*color,1);p.inputs['Emission Strength'].default_value=emission
    return m
rockmat=material('Schiste humide / couleurs de sommets',(.045,.052,.058),.53)
n=rockmat.node_tree.nodes.new('ShaderNodeVertexColor');n.layer_name='MineralColor'
rockmat.node_tree.links.new(n.outputs['Color'],rockmat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
def colorize(o):
    me=o.data;me.materials.clear();me.materials.append(rockmat)
    for p in me.polygons:p.material_index=0
    ca=me.color_attributes.get('MineralColor') or me.color_attributes.new(name='MineralColor',type='FLOAT_COLOR',domain='CORNER')
    for p in me.polygons:
        for li in p.loop_indices:
            v=o.matrix_world@me.vertices[me.loops[li].vertex_index].co
            a=noise.noise_vector(v*.48)[0];b=noise.noise_vector(v*2.8)[1]
            f=.62+.46*a+.18*b
            warm=max(0,noise.noise_vector(v*.21)[2]-.15)*.045
            ca.data[li].color=(.062*f+warm,.071*f+warm*.62,.082*f+warm*.25,1)
def mesh(name,vs,fs,col):
    me=bpy.data.meshes.new(name);me.from_pydata(vs,[],fs);me.update()
    ob=bpy.data.objects.new(name,me);cols[col].objects.link(ob);return ob
# Replace straight cone profiles with bent, fluted mineral growth.
for ob in list(cols['03'].objects):
    old=ob.data;nn=len(old.vertices)//5
    base=sum((v.co for v in list(old.vertices)[:nn]),Vector())/nn
    tip=sum((v.co for v in list(old.vertices)[4*nn:]),Vector())/nn
    h=tip.z-base.z;r=sum((Vector((v.co.x-base.x,v.co.y-base.y))).length for v in list(old.vertices)[:nn])/nn
    phase=random.random()*math.tau;sectors=11;vs=[]
    ribs=[random.uniform(.76,1.28) for j in range(sectors)]
    profile=[(0,1.12),(.035,.98),(.10,.77),(.21,.65),(.36,.5),(.52,.39),(.69,.27),(.85,.16),(.96,.07),(1,.012)]
    for k,(t,rad) in enumerate(profile):
        center=base.lerp(tip,t);center.x+=math.sin(t*4.8)*r*.19;center.y+=math.sin(t*3.8)*r*.14
        for j in range(sectors):
            a=phase+j*math.tau/sectors+.075*math.sin(k*1.5)
            rr=r*rad*ribs[j]*random.uniform(.92,1.08)
            vs.append((center.x+rr*math.cos(a),center.y+rr*math.sin(a),center.z+(.02*h*math.sin(j*3+k) if 0<k<9 else 0)))
    fs=[tuple(reversed(range(sectors)))]
    for k in range(len(profile)-1):
        for j in range(sectors):
            a=k*sectors+j;b=k*sectors+(j+1)%sectors;c=b+sectors;d=a+sectors
            fs.extend([(a,b,c),(a,c,d)])
    fs.append(tuple(range(9*sectors,10*sectors)))
    me=bpy.data.meshes.new(ob.name+'_raffinee');me.from_pydata(vs,[],fs);me.update();ob.data=me
    # Short buttress fingers fuse the tall formations visually into their rock beds.
    for j in range(3 if h>5 else 1):
        angle=phase+j*2.1;vv=[]
        for k,(rad,zz) in enumerate([(1,0),(.7,.13),(.3,.39),(.03,.62)]):
            for v in range(6):
                t=v*math.tau/6;rr=r*.36*rad
                vv.append((base.x+math.cos(angle)*r*.8+math.cos(t)*rr,base.y+math.sin(angle)*r*.8+math.sin(t)*rr,base.z+h*zz*.7))
        ff=[]
        for k in range(3):
            for v in range(6):ff.append((k*6+v,k*6+(v+1)%6,(k+1)*6+(v+1)%6,(k+1)*6+v))
        mesh(ob.name+'_contrefort',vv,ff,'03')
# Layered fracture bands and hanging teeth replace the smooth sides of the blockout.
for ob in list(cols['01'].objects):
    if '_falaise' not in ob.name:continue
    top=[v.co.copy() for v in list(ob.data.vertices)[:40]];center=sum(top,Vector())/40
    for j in range(40):
        a=top[j];b=top[(j+1)%40];mid=(a+b)/2;direction=Vector((mid.x-center.x,mid.y-center.y,0)).normalized();width=(b-a).length
        if j%2==0:
            # Broad stratified ledges tucked below the walking rim.
            vs=[]
            for depth,overhang in [(.22,.10),(.55,.42),(1.0,.12),(1.8,.32),(2.25,-.10)]:
                for p in [a,b]:
                    q=p+direction*overhang;vs.append((q.x,q.y,p.z-depth-random.uniform(0,.18)))
            fs=[(k*2,k*2+1,k*2+3,k*2+2) for k in range(4)]
            mesh(ob.name+'_strate_'+str(j),vs,fs,'01')
        if j%3!=1:
            depth=random.uniform(2.8,6.8);rad=width*random.uniform(.32,.55);vs=[];count=7
            for k,(f,zz) in enumerate([(1,-.5),(.88,-1.8),(.5,-depth*.72),(.04,-depth)]):
                for v in range(count):
                    angle=v*math.tau/count;rr=rad*f*random.uniform(.7,1.3)
                    vs.append((mid.x+direction.x*.12+math.cos(angle)*rr,mid.y+direction.y*.12+math.sin(angle)*rr,mid.z+zz))
            fs=[]
            for k in range(3):
                for v in range(count):fs.append((k*count+v,(k+1)*count+v,(k+1)*count+(v+1)%count,k*count+(v+1)%count))
            mesh(ob.name+'_dent_'+str(j),vs,fs,'01')
# Add smaller triangular facets without smoothing away the deliberate low-poly silhouette.
for col in ['01','02','03','04']:
    for ob in cols[col].objects:
        if ob.type!='MESH':continue
        if '_sol' in ob.name:
            bm=bmesh.new();bm.from_mesh(ob.data);bmesh.ops.subdivide_edges(bm,edges=list(bm.edges),cuts=1,use_grid_fill=True);bm.to_mesh(ob.data);bm.free();ob.data.update()
        colorize(ob)
# Water is dark and reflective; tiny sheen fragments are subdued instead of glowing strokes.
for ob in cols['05'].objects:
    if '_reflet_' in ob.name:ob.hide_render=True;ob.hide_set(True)
    else:
        m=ob.data.materials[0];p=m.node_tree.nodes.get('Principled BSDF')
        p.inputs['Base Color'].default_value=(.006,.032,.043,1);p.inputs['Roughness'].default_value=.105;p.inputs['Metallic'].default_value=.48
        m.diffuse_color=(.006,.032,.043,1)
for ob in cols['06'].objects:
    for m in ob.data.materials:
        p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Emission Strength'].default_value=.7
# Warm mineral pockets reproduce the amber accents without adding gameplay props.
gold=material('Calcite doree / lueur',(.7,.22,.035),.35,2.2)
for idx,(x,y,z) in enumerate([(23,38,8),(4,4,1),(-29,-4,-2),(13,-28,-7)]):
    for j in range(5):
        xx=x+random.uniform(-.75,.75);yy=y+random.uniform(-.5,.5);h=random.uniform(.25,.85);r=.13
        vs=[(xx+math.cos(k*math.tau/5)*r,yy+math.sin(k*math.tau/5)*r,z) for k in range(5)]+[(xx+.08,yy,z+h)]
        o=mesh('Ambre_'+str(idx)+'_'+str(j),vs,[(k,(k+1)%5,5) for k in range(5)],'06');o.data.materials.append(gold)
    d=bpy.data.lights.new('Ambre / halo '+str(idx),'POINT');d.energy=190;d.color=(1,.39,.08);d.shadow_soft_size=1.15
    ob=bpy.data.objects.new(d.name,d);cols['08'].objects.link(ob);ob.location=(x,y,z+1.2)
for ob in cols['08'].objects:
    if ob.type=='LIGHT' and ob.data.type=='POINT' and '_lueur' in ob.name:ob.data.energy=210;ob.data.color=(.08,.55,1)
s.world.node_tree.nodes.get('Background').inputs[0].default_value=(.007,.013,.024,1)
s.world.node_tree.nodes.get('Background').inputs[1].default_value=.22
bpy.data.objects['Clair de roche'].data.energy=14500
bpy.data.objects['Lumiere chaude des profondeurs'].data.energy=8500
bpy.data.objects['Contour turquoise'].data.energy=11500
s.cycles.samples=48
s.render.resolution_x=1600;s.render.resolution_y=1200;s.render.resolution_percentage=85
s.camera=bpy.data.objects['Camera / ensemble'];s.camera.data.ortho_scale=102
s.render.filepath=os.path.join(out,'grotte1_apercu_raffine.png')
for screen in bpy.data.screens:
    for a in screen.areas:
        if a.type=='VIEW_3D':
            a.spaces.active.shading.type='MATERIAL';a.spaces.active.shading.use_scene_world=True;a.spaces.active.shading.use_scene_lights=True
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out,'grotte1_interieur_003.blend'))
result={'refined':True,'triangles':sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in s.objects if o.type=='MESH')}
def preview():
    bpy.ops.render.render(write_still=True)
    return None
bpy.app.timers.register(preview,first_interval=1)
