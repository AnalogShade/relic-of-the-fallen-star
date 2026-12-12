import bpy, math, random, os, json
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt
random.seed(1842)
OUT=os.path.dirname(os.path.abspath(__file__))
old=bpy.data.scenes.get('Grotte 01 - La descente des echos')
if old:
    bpy.context.window.scene=bpy.data.scenes.get('Scene')
    for ob in list(old.objects):bpy.data.objects.remove(ob,do_unlink=True)
    bpy.data.scenes.remove(old)
# A separate scene preserves the user's original starting scene.
scene=bpy.data.scenes.new('Grotte 01 - La descente des echos')
bpy.context.window.scene=scene
scene.unit_settings.system='METRIC'
scene.unit_settings.scale_length=1
cols={}
for name in ['01_Sols_et_falaises','02_Rampes','03_Stalagmites','04_Eboulis','05_Flaques','06_Mineraux','07_Reperes','08_Presentation']:
    c=bpy.data.collections.new(name); scene.collection.children.link(c); cols[name[:2]]=c
def mat(name,color,rough=.8,metal=0,emission=0):
    m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1)
    p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
    if emission:p.inputs['Emission Color'].default_value=(*color,1);p.inputs['Emission Strength'].default_value=emission
    return m
stone=[mat('Schiste / '+str(i),tuple(v*f for v in (.105,.145,.165))) for i,f in enumerate([.85,.92,1,1.05,1.1,1.15])]
cliff=[mat('Tranche / '+str(i),tuple(v*f for v in (.068,.086,.105))) for i,f in enumerate([.65,.85,1,1.2])]
ochre=mat('Veines de calcite',(.23,.185,.12))
water=mat('Eau / bleu profond',(.015,.12,.155),.16,.5)
wet=mat('Rives humides',(.045,.085,.095),.3)
crystals=[mat('Mineral cyan '+str(i),c,.24,.18,1.5) for i,c in enumerate([(.035,.34,.46),(.085,.62,.72),(.22,.78,.86)])]
amber=mat('Calcite ambree',(.8,.3,.07),.4,0,.8)
def mesh(name,verts,faces,mats,col):
    me=bpy.data.meshes.new(name);me.from_pydata(verts,[],faces);me.update()
    ob=bpy.data.objects.new(name,me);cols[col].objects.link(ob)
    for m in mats:me.materials.append(m)
    for p in me.polygons:p.material_index=random.randrange(len(mats))
    uv=me.uv_layers.new(name='UV_planar')
    for p in me.polygons:
        for li in p.loop_indices:
            co=me.vertices[me.loops[li].vertex_index].co;uv.data[li].uv=(co.x*.1,co.y*.1)
    return ob
rooms=[('01_Seuil',27,36,8,7,6),('02_Balcon',14,21,5,8,7),('03_Cathedrale',0,-2,1,14,12),('04_Eboulis',-26,-8,-2,9,8),('05_Vasques',-19,-29,-5,10,8),('06_Salle_profonde',9,-32,-7,12,9)]
transition_routes=[]
for k in range(5):
    a,b=rooms[k:k+2];av=Vector(a[1:3]);bv=Vector(b[1:3]);d=(bv-av).normalized()
    ra=1/math.sqrt((d.x/a[4])**2+(d.y/a[5])**2);rb=1/math.sqrt((d.x/b[4])**2+(d.y/b[5])**2)
    transition_routes.append((av+d*(ra-2.4),bv-d*(rb-2.4),a[3],b[3],3 if k==2 else 2.7))
ponds={0:[(-1,1,2,1.4)],1:[(-2,1,2.8,1.8)],2:[(-5,-1,3.6,2.4),(5,-4,3.2,2.1),(3,5,2.1,1.7)],3:[(-2,-1,3,2)],4:[(1,1,4.2,2.7),(-4,-2,1.7,1.3)],5:[(3,2,4.4,2.7),(-4,-2,2.3,1.5)]}
def ground(i,x,y):
    z=rooms[i][3]+.045*math.sin(x*1.8+y*.7)+.035*math.cos(y*2.3-x)
    for px,py,rx,ry in ponds[i]:
        q=math.sqrt(((x-px)/rx)**2+((y-py)/ry)**2)
        if q<1.25:z=min(z,rooms[i][3]-.30*min(1,(1.25-q)/.27))
    q=Vector((rooms[i][1]+x,rooms[i][2]+y))
    for a,b,za,zb,w in transition_routes:
        d=b-a;t=(q-a).dot(d)/d.length_squared
        if 0<t<1:
            dist=(q-(a+t*d)).length
            if dist<w+.9:
                zz=za+(zb-za)*t-.025
                blend=max(0,min(1,(w+.9-dist)/.7))
                z=min(z,z*(1-blend)+zz*blend)
    return z
def polygon(rx,ry,n=40):
    return [(math.cos(t)*rx*(1+.10*math.sin(5*t+.4)+.045*math.sin(11*t)),math.sin(t)*ry*(1+.09*math.sin(7*t))) for t in [2*math.pi*j/n for j in range(n)]]
for i,(name,cx,cy,z,rx,ry) in enumerate(rooms):
    boundary=polygon(rx,ry);points=list(boundary)
    for x in range(-int(rx)+1,int(rx)):
        for y in range(-int(ry)+1,int(ry)):
            xx=x+random.uniform(-.35,.35); yy=y+random.uniform(-.35,.35)
            if (xx/rx)**2+(yy/ry)**2<.84:points.append((xx,yy))
    vv,ee,ff,*_=delaunay_2d_cdt([Vector(p) for p in points],[],[list(range(len(boundary)))],1,.0001)
    ob=mesh(name+'_sol',[(cx+p.x,cy+p.y,ground(i,p.x,p.y)) for p in vv],ff,stone,'01')
    ob['usage']='Surface marchable; collisions trimesh a creer lors de integration'
    vs=[];n=len(boundary)
    for k in range(4):
        for j,(x,y) in enumerate(boundary):
            fac=[1,1.015,.88,.65][k];depth=[0,.7,3.6,7.5][k]
            zz=ground(i,x,y) if k==0 else z-depth-random.uniform(0,.65 if k<3 else 2.5)
            vs.append((cx+x*fac,cy+y*fac,zz))
    fs=[]
    for k in range(3):
        for j in range(n):
            a=k*n+j;b=k*n+(j+1)%n;c=b+n;d=a+n
            fs.extend([(a,d,b),(b,d,c)])
    fs.append(tuple(reversed(range(3*n,4*n))))
    mesh(name+'_falaise',vs,fs,cliff+stone[:2],'01')
    for pi,(px,py,prx,pry) in enumerate(ponds[i]):
        b=polygon(prx,pry,32)
        # Water remains below the surrounding ground; depressions are modeled in the floor.
        mesh(name+'_flaque_'+str(pi),[(cx+px+x,cy+py+y,z-.17) for x,y in b],[tuple(range(len(b)))],[water],'05')
        # Restrained floating highlights, actual geometry, compatible with glTF.
        for h in range(6):
            hx=cx+px+random.uniform(-.6,.6)*prx;hy=cy+py+random.uniform(-.5,.5)*pry
            ln=random.uniform(.15,.65)
            mesh(name+'_reflet_'+str(pi)+'_'+str(h),[(hx-ln,hy,z-.165),(hx+ln,hy+.045,z-.165),(hx+.4*ln,hy+.075,z-.165)],[(0,1,2)],[crystals[0]],'05')
# Five continuous inclined rock shelves, with 4.6-6 m clear width.
routes=[]
for k in range(5):
    a=rooms[k];b=rooms[k+1];av=Vector((a[1],a[2]));bv=Vector((b[1],b[2]));direction=(bv-av).normalized()
    ra=1/math.sqrt((direction.x/a[4])**2+(direction.y/a[5])**2)
    rb=1/math.sqrt((direction.x/b[4])**2+(direction.y/b[5])**2)
    start=av+direction*(ra-2.4);end=bv-direction*(rb-2.4);side=Vector((-direction.y,direction.x))
    length=(end-start).length;width=2.7 if k!=2 else 3
    vs=[];steps=max(8,int(length*1.5))
    for j in range(steps+1):
        t=j/steps;p=start.lerp(end,t);zz=a[3]+(b[3]-a[3])*t
        # Flat overlap at each landing avoids a lip.
        for u in [-1,0,1]:
            q=p+side*(u*(width+.12*math.sin(j*2.4)))
            vs.append((q.x,q.y,zz))
    fs=[]
    for j in range(steps):
        for u in range(2):
            n=j*3+u;fs.extend([(n,n+1,n+3),(n+1,n+4,n+3)])
    ob=mesh('Rampe_'+str(k+1)+'_descente',vs,fs,stone,'02')
    if sum(p.normal.z for p in ob.data.polygons)<0:ob.data.flip_normals()
    # Thick irregular sides underneath the walkable ribbon.
    for edge in [0,2]:
        vv=[]
        for j in range(steps+1):
            x,y,z=vs[j*3+edge];vv.extend([(x,y,z),(x,y,z-2.3-random.random())])
        mesh('Rampe_'+str(k+1)+'_tranche_'+str(edge),vv,[(j*2,j*2+1,j*2+3,j*2+2) for j in range(steps)],cliff,'02')
    routes.append({'start':list(start),'end':list(end),'width_m':width*2,'slope_degrees':math.degrees(math.atan2(abs(a[3]-b[3]),length))})
def spire(name,x,y,z,r,h,col='03',mats=None):
    n=random.choice([7,8,9]);vs=[];phase=random.random()*6.28;leanx=random.uniform(-.12,.12)*h;leany=random.uniform(-.1,.1)*h
    for k,(f,zz) in enumerate([(1,0),(.78,.16),(.46,.47),(.24,.76),(.025,1)]):
        for j in range(n):
            t=2*math.pi*j/n+phase;rr=r*f*random.uniform(.85,1.15)
            vs.append((x+math.cos(t)*rr+leanx*zz,y+math.sin(t)*rr+leany*zz,z+h*zz))
    fs=[tuple(reversed(range(n)))]
    for k in range(4):
        for j in range(n):fs.append((k*n+j,k*n+(j+1)%n,(k+1)*n+(j+1)%n,(k+1)*n+j))
    fs.append(tuple(range(4*n,5*n)))
    return mesh(name,vs,fs,mats or stone+ [ochre],'03' if col=='03' else col)
def rock(name,x,y,z,r):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=1,location=(x,y,z))
    ob=bpy.context.object;ob.name=name
    for c in list(ob.users_collection):c.objects.unlink(ob)
    cols['04'].objects.link(ob)
    for v in ob.data.vertices:
        v.co.x*=r*random.uniform(.8,1.25);v.co.y*=r*random.uniform(.7,1.1);v.co.z*=r*random.uniform(.55,.9)
    for m in stone:ob.data.materials.append(m)
    for p in ob.data.polygons:p.material_index=random.randrange(len(stone))
    return ob
# Keep connector landing sectors open and concentrate vertical silhouettes along the edges.
for i,(name,cx,cy,z,rx,ry) in enumerate(rooms):
    def near_route(x,y):
        q=Vector((x,y))
        for rr in routes:
            a=Vector(rr['start']);b=Vector(rr['end']);d=b-a;t=max(0,min(1,(q-a).dot(d)/d.length_squared))
            if (q-(a+t*d)).length<4.0:return True
        return False
    for j in range(14 if i==2 else 9):
        t=2*math.pi*j/(14 if i==2 else 9)+.2
        x=cx+rx*.79*math.cos(t);y=cy+ry*.79*math.sin(t)
        if near_route(x,y):continue
        h=random.uniform(2.2,5.8)
        if j in [2,5]:h*=1.7
        r=h*random.uniform(.13,.2)
        spire(name+'_stalagmite_'+str(j),x,y,z-.03,r,h)
        for u in range(random.randint(3,6)):
            angle=random.random()*6.28;rr=random.uniform(.6,1.8)*r
            rock(name+'_eboulis',x+math.cos(angle)*rr,y+math.sin(angle)*rr,z+.12,random.uniform(.25,.85))
        if j%3==0:spire(name+'_aiguille_soeur',x+r,y-.6,z,.4*r,h*.47)
    # Small rock piles in peripheral pockets.
    for j in range(22):
        t=random.random()*6.28;x=cx+math.cos(t)*rx*random.uniform(.78,.98);y=cy+math.sin(t)*ry*random.uniform(.78,.98)
        if not near_route(x,y):rock(name+'_galet',x,y,z+.08,random.uniform(.18,.6))
    # Cyan mineral groups placed as visual wayfinding beacons.
    for group,t in enumerate([2.6,5.4]):
        x=cx+math.cos(t)*rx*.73;y=cy+math.sin(t)*ry*.7
        if near_route(x,y):y+=2
        rock(name+'_socle_mineral',x,y,z+.15,.85)
        for j in range(5):
            dx=random.uniform(-.65,.65);dy=random.uniform(-.6,.6);h=random.uniform(.65,1.8)
            spire(name+'_cristal',x+dx,y+dy,z+.2,.16+h*.1,h,'06',crystals)
        ld=bpy.data.lights.new(name+'_lueur','POINT');ld.energy=130;ld.color=(.09,.65,1);ld.shadow_soft_size=1.5
        ob=bpy.data.objects.new(ld.name,ld);cols['08'].objects.link(ob);ob.location=(x,y,z+1.6)
    # Named empty markers are editable and will export as nodes.
    e=bpy.data.objects.new(name+'_repere',None);cols['07'].objects.link(e);e.location=(cx,cy,z+.1);e.empty_display_size=.7
    e['altitude_m']=z;e['role']='entree' if i==0 else ('combat_final' if i==5 else 'zone_exploration_combat')
# One tall central cluster echoes the reference but leaves the south passage free.
spire('Pilier_majeur',1,2,1,1.65,12)
spire('Pilier_majeur_secondaire',2.5,3,1,.9,6)
for j in range(9):
    t=j*2.4;rock('Pilier_eboulis',1+math.cos(t)*2,2+math.sin(t)*1.8,1.2,random.uniform(.3,.85))
world=bpy.data.worlds.new('Vide bleu nuit');scene.world=world;world.use_nodes=True
world.node_tree.nodes.get('Background').inputs[0].default_value=(.035,.052,.085,1)
world.node_tree.nodes.get('Background').inputs[1].default_value=.35
def area(name,loc,color,power,size,target):
    d=bpy.data.lights.new(name,'AREA');d.energy=power;d.color=color;d.shape='DISK';d.size=size
    o=bpy.data.objects.new(name,d);cols['08'].objects.link(o);o.location=loc;o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
area('Clair de roche',(-20,-10,45),(.56,.73,1),18000,35,(0,0,0))
area('Lumiere chaude des profondeurs',(25,20,30),(1,.67,.36),13500,25,(0,0,0))
area('Contour turquoise',(-10,35,18),(.2,.65,.85),16000,25,(0,0,0))
def camera(name,loc,target,scale):
    d=bpy.data.cameras.new(name);o=bpy.data.objects.new(name,d);cols['08'].objects.link(o);o.location=loc;o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler();d.type='ORTHO';d.ortho_scale=scale;d.clip_end=500;return o
scene.camera=camera('Camera / ensemble',(86,-120,103),(0,0,-5),102)
camera('Camera / plan',(0,-3,110),(0,-3,0),80)
camera('Camera / immersion',(25,-37,17),(-1,-1,1),43)
scene.render.engine='CYCLES';scene.cycles.samples=32;scene.cycles.use_denoising=True
scene.render.resolution_x=1600;scene.render.resolution_y=1300;scene.render.resolution_percentage=85
scene.view_settings.view_transform='AgX'
scene.render.image_settings.file_format='PNG'
scene.render.filepath=os.path.join(OUT,'grotte1_apercu.png')
for screen in bpy.data.screens:
    for a in screen.areas:
        if a.type=='VIEW_3D':
            a.spaces.active.region_3d.view_perspective='CAMERA'
            a.spaces.active.overlay.show_overlays=False
            a.spaces.active.shading.type='MATERIAL'
bpy.ops.object.select_all(action='DESELECT')
scene['Description']='Grotte sans murs inspiree du concept grotte1_interieur.png. Six paliers, descente 8m a -7m. Materiaux PBR simples exportables.'
scene['Integration']='Modele uniquement. Collisions, navigation et eau animee a configurer ulterieurement dans Godot.'
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT,'grotte1_interieur_002.blend'))
with open(os.path.join(OUT,'layout_metrics.json'),'w',encoding='utf8') as f:json.dump({'rooms':rooms,'ramps':routes},f,indent=2)
result={'scene':scene.name,'objects':len(scene.objects),'faces':sum(len(o.data.polygons) for o in scene.objects if o.type=='MESH'),'file':bpy.data.filepath,'ramps':routes}
