import bpy, math, random
from mathutils import Vector
from mathutils.noise import noise_vector
from pathlib import Path
random.seed(81)
OUT=Path(r'C:\Users\Utilisateur\Documents\Dev\Jeux\Relic of the fallen star\environments\foret_des_lueurs')
scene=bpy.context.scene
for o in list(scene.objects): bpy.data.objects.remove(o,do_unlink=True)
for c in list(bpy.data.collections):
    if c.users==0 or c.name=='Collection': bpy.data.collections.remove(c)
cols={}
for name in ['01 • Terrain et berges','02 • Rivière et remous','03 • Arbres et racines','04 • Canopée','05 • Roches et mousse','06 • Sous-bois','07 • Sanctuaire','08 • Lumières et caméra']:
    c=bpy.data.collections.new(name);scene.collection.children.link(c);cols[name[:2]]=c
def move(o,c):
    for old in list(o.users_collection): old.objects.unlink(o)
    cols[c].objects.link(o)
def mat(name,color,rough=.8,metal=0,emission=0):
    m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
    if emission:p.inputs['Emission Color'].default_value=(*color,1);p.inputs['Emission Strength'].default_value=emission
    return m
earth=mat('Sol • mousse et terre',(.12,.21,.085))
n=earth.node_tree.nodes;l=earth.node_tree.links;p=n.get('Principled BSDF')
tex=n.new('ShaderNodeTexNoise');tex.inputs['Scale'].default_value=1.5;tex.inputs['Detail'].default_value=3
r=n.new('ShaderNodeValToRGB');r.color_ramp.elements[0].position=.25;r.color_ramp.elements[0].color=(.065,.095,.028,1);r.color_ramp.elements[1].position=.78;r.color_ramp.elements[1].color=(.31,.39,.105,1);l.new(tex.outputs['Fac'],r.inputs[0]);l.new(r.outputs[0],p.inputs['Base Color'])
b=n.new('ShaderNodeBump');b.inputs['Strength'].default_value=.23;b.inputs['Distance'].default_value=.12;l.new(tex.outputs['Fac'],b.inputs['Height']);l.new(b.outputs[0],p.inputs['Normal'])
barks=[mat('Écorce • '+str(i),c) for i,c in enumerate([(.13,.075,.042),(.20,.12,.065),(.26,.17,.095),(.10,.115,.075)])]
leaves=[mat('Feuillage • '+str(i),c) for i,c in enumerate([(.12,.26,.085),(.23,.36,.085),(.36,.44,.10),(.10,.29,.17),(.43,.49,.14),(.18,.34,.13)])]
stones=[mat('Schiste • '+str(i),c) for i,c in enumerate([(.24,.29,.27),(.34,.38,.32),(.19,.26,.25)])]
moss=mat('Mousse velours',(.25,.37,.09));sand=mat('Sédiment doré',(.35,.30,.17));fernmat=mat('Fougères jade',(.13,.34,.14));grassmat=mat('Herbes lumière',(.37,.43,.12))
water=mat('Eau • turquoise profonde',(.035,.28,.26),.17,.28)
n=water.node_tree.nodes;l=water.node_tree.links;p=n.get('Principled BSDF');tex=n.new('ShaderNodeTexNoise');tex.inputs['Scale'].default_value=5;tex.inputs['Detail'].default_value=2
b=n.new('ShaderNodeBump');b.inputs['Strength'].default_value=.22;b.inputs['Distance'].default_value=.065;l.new(tex.outputs['Fac'],b.inputs['Height']);l.new(b.outputs[0],p.inputs['Normal'])
foam=mat('Reflets • ivoire turquoise',(.48,.81,.69),.28,emission=.15)
gold=mat('Reliquaire • bronze ancien',(.42,.25,.065),.37,.65);crystal=mat('Éclat de l’étoile',(.20,.85,.64),.2,.25,2)
def mesh(name,v,f,materials,col,indices=None,smooth=False):
    me=bpy.data.meshes.new(name);me.from_pydata(v,[],f);me.update();o=bpy.data.objects.new(name,me);cols[col].objects.link(o)
    for m in materials:me.materials.append(m)
    for p in me.polygons:
        p.use_smooth=smooth
        if indices:p.material_index=indices[p.index]
    return o
def cx(y):return 1.9*math.sin(y*.19)+.065*y
def width(y):return 2.05+.35*math.sin(y*.3+1)
def height(x,y):
    d=abs(x-cx(y));w=width(y)
    bank=1-math.exp(-max(0,d-w+.2)*.7)
    hills=.65+.65*math.sin(x*.24+y*.1)**2+1.25*math.exp(-((x+10)**2+(y-13)**2)/100)+1.4*math.exp(-((x-13)**2+(y-18)**2)/140)
    ripple=.13*math.sin(x*1.3+y*.7)+.08*math.cos(y*1.8-x*.6)
    return -.48+bank*(hills+1)+ripple*bank
# Dense quad grid, softly deformed around the river channel and several hills.
N=180;v=[];f=[]
for j in range(N+1):
    y=-24+64*j/N
    for i in range(N+1):
        x=-32+64*i/N;v.append((x,y,height(x,y)))
for j in range(N):
    for i in range(N):
        a=j*(N+1)+i;f.append((a,a+1,a+N+2,a+N+1))
o=mesh('Terrain • vallée sculptée',v,f,[earth],'01',smooth=True)
sub=o.modifiers.new('Subdivision douce du relief','SUBSURF');sub.levels=1
v=[];f=[]
for j in range(241):
    y=-24+64*j/240
    for i in range(13):
        x=cx(y)+(i/12*2-1)*(width(y)+.32);v.append((x,y,.045+.009*math.sin(y*3+x*4)))
for j in range(240):
    for i in range(12):
        a=j*13+i;f.append((a,a+1,a+14,a+13))
mesh('Rivière • ruban sinueux',v,f,[water],'02',smooth=True)
def tube(name,points,radii,material,col,sides=9):
    v=[];f=[]
    for j,pt in enumerate(points):
        pt=Vector(pt);t=Vector(points[min(j+1,len(points)-1)])-Vector(points[max(j-1,0)]);t.normalize();u=t.cross(Vector((0,1,0)))
        if u.length<.1:u=t.cross(Vector((1,0,0)))
        u.normalize();vv=t.cross(u).normalized()
        for k in range(sides):
            a=2*math.pi*k/sides;rr=radii[j]*(1+.075*math.sin(k*3+j*.8));v.append(pt+rr*(u*math.cos(a)+vv*math.sin(a)))
    for j in range(len(points)-1):
        for k in range(sides):a=j*sides+k;bb=j*sides+(k+1)%sides;f.append((a,bb,bb+sides,a+sides))
    f.extend([tuple(range(sides-1,-1,-1)),tuple((len(points)-1)*sides+k for k in range(sides))])
    return mesh(name,v,f,[material],col)
def rock(name,loc,scale,material,col='05',sub=1):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub,radius=1,location=loc);o=bpy.context.object;o.name=name;move(o,col)
    for ve in o.data.vertices:
        co=ve.co;factor=random.uniform(.83,1.14);co.x*=scale[0]*factor;co.y*=scale[1]*factor;co.z*=scale[2]*factor
    o.data.materials.append(material);o.rotation_euler[2]=random.random()*6.28
    return o
def crown(loc,s):
    o=rock('Couronne • feuillage ciselé',loc,(s,s*.85,s*.64),random.choice(leaves),'04',2)
    for m in leaves:o.data.materials.append(m)
    for p in o.data.polygons:
        if random.random()<.24:p.material_index=random.randrange(len(o.data.materials))
def tree(x,y,h,r):
    z=height(x,y)-.1;lean=random.uniform(-.7,.7);ang=random.random()*6.28
    pts=[(x+lean*(i/7)**1.4,y+math.sin(i*.6+ang)*.22*i/7,z+h*i/7) for i in range(8)]
    tube('Tronc • croissance torsadée',pts,[r*(1-i/8)**1.2+.035 for i in range(8)],random.choice(barks),'03',11)
    for k in range(5):
        a=ang+k*6.28/5;dx=math.cos(a);dy=math.sin(a);length=r*random.uniform(3.3,5)
        points=[(x,y,z+.7),(x+dx*length*.38,y+dy*length*.38,height(x+dx*length*.38,y+dy*length*.38)+.14),(x+dx*length,y+dy*length,height(x+dx*length,y+dy*length)-.02)]
        tube('Racine • contrefort',points,[r*.53,r*.30,.025],barks[1],'03',7)
    for k in range(7):
        a=ang+k*2.399;start=Vector(pts[3+k%3]);extent=random.uniform(1.8,3.2)*h/10
        end=Vector((x+math.cos(a)*extent,y+math.sin(a)*extent,z+h*random.uniform(.75,1.04)))
        mid=start.lerp(end,.57);mid.z-=.3
        tube('Branche • ramification', [start,mid,end],[r*.36,r*.19,.035],barks[1],'03',7)
        crown(end,random.uniform(1.6,2.35)*h/10)
    crown(pts[-1],h*.22)
positions=[(-8,-4,12,.75),(9,-1,13,.8),(-10,5,13,.7),(11,8,14,.75),(-7,13,12,.65),(8,19,13,.7)]
for j in range(6):
    for i in range(9):
        x=-25+i*6+random.uniform(-1.5,1.5);y=5+j*6+random.uniform(-2,2)
        if abs(x-cx(y))<4.8 or (3<x<10 and 3<y<13):continue
        if any((x-a)**2+(y-b)**2<14 for a,b,_,_ in positions):continue
        positions.append((x,y,random.uniform(9,15),random.uniform(.38,.7)))
for x,y,h,r in positions:tree(x,y,h,r)
# Individually deformed river stones, with moss on upper surfaces.
for i in range(155):
    y=random.uniform(-19,34);side=random.choice([-1,1]);x=cx(y)+side*(width(y)+random.uniform(.1,1.7));z=height(x,y)
    s=random.uniform(.18,.72);rock('Galet • berge', (x,y,z+.08),(s,s*random.uniform(.7,1.4),s*.6),random.choice(stones),sub=2 if i%4==0 else 1)
for x,y,s in [(-4,0,1.6),(5,2,1.4),(-6,8,2),(8,14,1.8),(-8,-7,1.3),(6,-9,1.1)]:
    z=height(x,y);rock('Bloc ancien', (x,y,z+.25),(s,s*.8,s*.75),stones[0],sub=2);rock('Mousse • chapeau de roche',(x-.1,y,z+s*.69),(s*.85,s*.65,.2),moss,sub=2)
# Thin tapered blades and pinnate fern fronds are actual meshes.
gv=[];gf=[];fv=[];ff=[]
for i in range(2400):
    x=random.uniform(-23,23);y=random.uniform(-16,32)
    if abs(x-cx(y))<width(y)+.65:continue
    z=height(x,y)
    for k in range(random.randint(3,6)):
        a=random.random()*6.28;h=random.uniform(.18,.55);w=random.uniform(.025,.055);dx=math.cos(a);dy=math.sin(a);base=len(gv)
        gv.extend([(x-dy*w,y+dx*w,z),(x+dy*w,y-dx*w,z),(x+dx*h*.25+dy*w*.5,y+dy*h*.25-dx*w*.5,z+h*.6),(x+dx*h*.5,y+dy*h*.5,z+h)])
        gf.extend([(base,base+1,base+2),(base,base+2,base+3)])
mesh('Herbes • tapis de lames effilées',gv,gf,[grassmat],'06')
for i in range(160):
    x=random.uniform(-16,17);y=random.uniform(-12,25)
    if abs(x-cx(y))<width(y)+1:continue
    z=height(x,y)+.02;size=random.uniform(.5,1.1)
    for k in range(7):
        a=k*6.28/7+random.random()*.3;d=Vector((math.cos(a),math.sin(a),0));side=Vector((-d.y,d.x,0))
        for j in range(1,9):
            t=j/9;center=Vector((x,y,z))+d*(t*size);center.z+=size*(math.sin(t*2.5)*.65)
            length=.22*size*math.sin(math.pi*t)**.6
            for sign in [-1,1]:
                tip=center+side*length*sign+d*.08;tip.z+=.025;idx=len(fv);fv.extend([center-d*.045,center+d*.06,tip+d*.025,tip]);ff.append((idx,idx+1,idx+2,idx+3))
mesh('Fougères • frondes découpées',fv,ff,[fernmat],'06')
# A fallen trunk spans the stream obliquely, with exposed wood rings.
a=(-3.9,7.4,height(-3.9,7.4)+.45);bb=(4.5,10,height(4.5,10)+.5)
tube('Bois mort • passage sur la rivière',[a,(-1,8.1,1.3),(2,9.2,1.45),bb],[.37,.33,.31,.26],barks[0],'03',12)
wood=mat('Bois de cœur',(.5,.32,.14))
delta=(Vector(bb)-Vector(a)).normalized()
tube('Bois coupé • cœur',[Vector(a)-delta*.015,Vector(a)-delta*.025],[.30,.30],wood,'03',12)
for i in range(3):
    start=Vector(a).lerp(Vector(bb),.25+i*.2);tube('Bois mort • branche brisée',[start,start+Vector((-.4,.7,.5)),start+Vector((-.5,1,.8))],[.13,.08,.04],barks[0],'03',7)
# Small weathered arch, individually shaped wedge stones.
archx=6.8;archy=10.0;basez=height(archx,archy);radius=1.75
for side in [-1,1]:
    for j in range(4):
        bpy.ops.mesh.primitive_cube_add(size=1,location=(archx+side*radius,archy,basez+.36+j*.64));o=bpy.context.object;o.name='Sanctuaire • pilier érodé';move(o,'07');o.scale=(.65,.8,.59);o.rotation_euler[2]=random.uniform(-.045,.045);o.data.materials.append(stones[j%3]);be=o.modifiers.new('Arêtes érodées','BEVEL');be.width=.065;be.segments=2
for j in range(11):
    t0=j*math.pi/11+.025;t1=(j+1)*math.pi/11-.025;verts=[]
    for yy in [-.44,.44]:
        for rr,t in [(radius-.32,t0),(radius+.32,t0),(radius+.32,t1),(radius-.32,t1)]:verts.append((archx+math.cos(t)*rr,archy+yy,basez+2.5+math.sin(t)*rr))
    o=mesh('Sanctuaire • voussoir',verts,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],[stones[j%3]],'07');be=o.modifiers.new('Patine des angles','BEVEL');be.width=.035;be.segments=2
rock('Autel • socle',(archx,archy-.3,basez+.22),(1.15,.85,.35),stones[1],'07',2)
v=[(archx,archy-.3,basez+2.4)]+[(archx+.36*math.cos(k*math.pi/3),archy-.3+.36*math.sin(k*math.pi/3),basez+1.25) for k in range(6)]+[(archx,archy-.3,basez+.7)]
f=[(0,k+1,(k+1)%6+1) for k in range(6)]+[(7,(k+1)%6+1,k+1) for k in range(6)]
mesh('Relique • fragment suspendu',v,f,[crystal],'07')
for i in range(32):
    x=archx+random.uniform(-2,2);y=archy+random.uniform(-1,1);z=basez+random.uniform(.8,3.3);rock('Poussière stellaire',(x,y,z),(.018,.018,.018),crystal,'07')
# Delicate broken highlights along the stream.
for i in range(105):
    y=random.uniform(-19,32);x=cx(y)+random.uniform(-.85,.85)*width(y);length=random.uniform(.12,.65)
    tube('Eau • filet de lumière',[(x-length,y,.072),(x,y+.025,.073),(x+length*.55,y+.02,.072)],[.006,.014,.002],foam,'02',4)
def light(name,typ,loc,color,power,size=1,target=None):
    data=bpy.data.lights.new(name,typ);data.energy=power;data.color=color
    if typ=='AREA':data.shape='DISK';data.size=size
    o=bpy.data.objects.new(name,data);cols['08'].objects.link(o);o.location=loc
    if target:o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
    return o
sun=light('Soleil • fin d’après-midi','SUN',(0,0,20),(1,.79,.48),2.4,target=(-9,-8,0));sun.data.angle=.12
light('Ciel • ouverture douce','AREA',(2,-5,16),(.61,.80,1),1900,14,(0,5,0))
light('Lisière • lumière dorée','AREA',(-7,16,12),(1,.71,.3),2600,9,(0,4,2))
light('Relique • halo','POINT',(archx,archy-.8,basez+1.7),(.2,1,.65),65)
world=bpy.data.worlds.new('Ciel • sauge bleutée');scene.world=world;world.use_nodes=True;world.node_tree.nodes['Background'].inputs[0].default_value=(.20,.32,.36,1);world.node_tree.nodes['Background'].inputs[1].default_value=.45
bpy.ops.object.camera_add(location=(22,-31,16));cam=bpy.context.object;cam.name='Caméra • la rivière des lueurs';move(cam,'08');cam.rotation_euler=(Vector((0,8,3.5))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='PERSP';cam.data.lens=43;scene.camera=cam
scene.render.engine='CYCLES';scene.cycles.samples=32;scene.cycles.use_denoising=True
scene.render.resolution_x=1400;scene.render.resolution_y=1000;scene.render.resolution_percentage=70
scene.view_settings.view_transform='AgX'
scene.render.image_settings.file_format='PNG';scene.render.filepath=str(OUT/'preview_v01.png')
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':area.spaces.active.region_3d.view_perspective='CAMERA';area.spaces.active.clip_end=250
scene['Design']='Forêt des lueurs — étude de décor pour Relic of the fallen star. Terrain à quads déformés, troncs ramifiés et racines en maillages, frondes et herbes modélisées.'
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Foret_des_lueurs.blend'))
result={'objects':len(scene.objects),'trees':len(positions),'file':bpy.data.filepath}
