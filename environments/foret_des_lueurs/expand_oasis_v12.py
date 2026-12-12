"""Editable northern oasis. Run build once in the open v12, then export_all.
Existing terrain is sampled, never rebuilt. XY/Z-up source, glTF Y-up export.
"""
import bpy, math, random, json, bisect
from pathlib import Path
from mathutils import Vector

ROOT=Path(__file__).parent
OUT=ROOT.parents[1]/'godot/assets/environment/world'
LABEL='75 • Nord — oasis des ermites'
N=180
CX,CY,W=7.,213.,5.5
HUTS=[(-26,221,.18,1.0),(15,246,-.28,.85),(42,235,.62,1.08)]
rng=random.Random(120913)

def smooth(t):
    t=max(0,min(1,t));return t*t*(3-2*t)
def col(name,parent):
    c=bpy.data.collections.new(name);parent.children.link(c);return c
def mat(name,color):
    m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Roughness'].default_value=.88
    return m
def mesh(name,v,f,c,mats,indices=None):
    me=bpy.data.meshes.new(name);me.from_pydata(v,[],f);me.update()
    for m in mats:me.materials.append(m)
    if indices:
        for p,i in zip(me.polygons,indices):p.material_index=i
    o=bpy.data.objects.new(name,me);c.objects.link(o);return o
def box(name,loc,size,c,m,angle=0):
    x,y,z=loc;dx,dy,dz=[s/2 for s in size];cs=math.cos(angle);sn=math.sin(angle)
    v=[(x+a*cs-b*sn,y+a*sn+b*cs,z+d) for a,b,d in [(-dx,-dy,-dz),(dx,-dy,-dz),(dx,dy,-dz),(-dx,dy,-dz),(-dx,-dy,dz),(dx,-dy,dz),(dx,dy,dz),(-dx,dy,dz)]]
    return mesh(name,v,[(0,3,2,1),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7)],c,[m])
def beam(name,a,b,r,c,m,r2=None,sides=7):
    a=Vector(a);b=Vector(b);d=(b-a).normalized();u=d.cross(Vector((0,0,1)))
    if u.length<.01:u=d.cross(Vector((0,1,0)))
    u.normalize();v=d.cross(u);r2=r if r2 is None else r2
    pts=[tuple(p+(math.cos(i*math.tau/sides)*u+math.sin(i*math.tau/sides)*v)*rr) for p,rr in [(a,r),(b,r2)] for i in range(sides)]
    f=[tuple(reversed(range(sides))),tuple(range(sides,sides*2))]+[(i,(i+1)%sides,(i+1)%sides+sides,i+sides) for i in range(sides)]
    return mesh(name,pts,f,c,[m])
def rock(name,x,y,z,s,c,m):
    # Newly sculpted angular sandstone: distinct unequal rings, no repeated forest rock.
    v=[]
    for h,rr in [(-.25,.78),(.3,1),(.93,.62)]:
        for i in range(7):
            a=i*math.tau/7;f=rng.uniform(.82,1.17)
            v.append((x+math.cos(a)*s[0]*rr*f,y+math.sin(a)*s[1]*rr*f,z+h*s[2]*rng.uniform(.9,1.1)))
    f=[tuple(reversed(range(7))),tuple(range(14,21))]
    f += [(j*7+i,j*7+(i+1)%7,(j+1)*7+(i+1)%7,(j+1)*7+i) for j in range(2) for i in range(7)]
    return mesh(name,v,f,c,[m])
def setup():
    global XS,HS
    edge={}
    for o in bpy.context.scene.objects:
        if not o.name.startswith('Terrain') or o.type!='MESH':continue
        if not any(abs((o.matrix_world@Vector(p)).y-168)<.001 for p in o.bound_box):continue
        for v in o.data.vertices:
            p=o.matrix_world@v.co
            if abs(p.y-168)<.001:edge[round(p.x,5)]=p.z
    XS=sorted(edge);HS=[edge[x] for x in XS]
    assert len(XS)>1400, len(XS)
def edgeheight(x):
    i=max(0,min(len(XS)-2,bisect.bisect_right(XS,x)-1));a=(x-XS[i])/(XS[i+1]-XS[i]);return HS[i]*(1-a)+HS[i+1]*a
def radius(x,y):
    dx=(x-CX)/24;dy=(y-CY)/18;a=math.atan2(dy,dx)
    return math.hypot(dx,dy)/(1+.085*math.sin(3*a+.5)+.045*math.cos(5*a))
def streamx(y):return 6.4+1.8*math.sin((y-177)*.12)
def height(x,y):
    h=8.5+2.2*math.sin(x*.046+y*.026)+1.6*math.sin(x*.097-y*.065)
    h+=5*math.exp(-((x-99)/41)**2-((y-267)/35)**2)+3*math.exp(-((x+82)/31)**2-((y-242)/37)**2)
    r=radius(x,y);oasis=1-smooth((r-1.15)/1.1)
    basin=3.0+3.3*smooth((r-.45)/.66)
    h=h*(1-oasis)+basin*oasis
    if 175<y<200:
        d=abs(x-streamx(y));weight=(1-smooth((d-1.5)/3.2))*smooth((y-175)/3)
        bed=4.8+.03*(y-190)
        h=h*(1-weight)+bed*weight
    # Leveled cabin pads and an unobstructed walk to the pier.
    for hx,hy,_,s in HUTS:
        t=1-smooth((math.hypot(x-hx,y-hy)-5*s)/3)
        h=h*(1-t)+6.7*t
    if 26<x<43:
        t=(1-smooth((abs(y-213)-1.6)/3))*smooth((x-26)/4)*(1-smooth((x-38)/5))
        h=h*(1-t)+6.3*t
    a=smooth((y-168)/22)
    return edgeheight(x)*(1-a)+h*a

def palm(x,y,s,angle,c):
    z=height(x,y)-.08;lean=Vector((math.cos(angle),math.sin(angle),0))*1.1*s
    pts=[Vector((x,y,z))+lean*(t*t)+Vector((0,0,t*7.5*s)) for t in [i/9 for i in range(10)]]
    for i in range(9):
        beam('Palmier / tronc annele-col',pts[i],pts[i+1],(.28-.012*i)*s,c,M['bark'],(.27-.012*i)*s)
        beam('Palmier / cicatrice',pts[i],pts[i]+Vector((0,0,.075*s)),(.30-.012*i)*s,c,M['barklight'])
    top=pts[-1]
    for k in range(11):
        a=angle+k*math.tau/11;d=Vector((math.cos(a),math.sin(a),0));side=Vector((-d.y,d.x,0));length=rng.uniform(3.0,4.5)*s
        vs=[];fs=[]
        for j in range(9):
            t=j/8;center=top+d*length*t+Vector((0,0,(1.25*math.sin(t*math.pi)-.95*t)*s))
            width=math.sin(math.pi*t)*.48*s
            vs.extend([tuple(center-side*width),tuple(center+Vector((0,0,.1*s))),tuple(center+side*width)])
        for j in range(8):
            q=j*3;fs.extend([(q,q+3,q+4,q+1),(q+1,q+4,q+5,q+2)])
        mesh('Palmier / palme pliee',vs,fs,c,[M['leaf'],M['leaflight']],[j%2 for j in range(len(fs))])
        # Split leaflets create a feathered silhouette.
        for j in range(2,8):
            t=j/9;center=top+d*length*t+Vector((0,0,(1.25*math.sin(t*math.pi)-.95*t)*s))
            for sign in [-1,1]:
                tip=center+side*sign*(.75*math.sin(math.pi*t)*s)+d*.48*s+Vector((0,0,-.20*s))
                mesh('Palmier / foliole',[tuple(center),tuple(center+d*.36*s),tuple(tip)],[(0,1,2),(2,1,0)],c,[M['leaflight'] if j%3==0 else M['leaf']])
    for k in range(3):
        a=k*2.1;rock('Palmier / noix',top.x+.2*math.cos(a),top.y+.2*math.sin(a),top.z-.35*s,(.16*s,.18*s,.22*s),c,M['bark'])

def fern(x,y,s,c):
    z=height(x,y);v=[];f=[]
    for k in range(7):
        a=k*math.tau/7+rng.random()*.2;d=Vector((math.cos(a),math.sin(a),0));side=Vector((-d.y,d.x,0));base=Vector((x,y,z))
        for j in range(1,7):
            t=j/7;p=base+d*(t*1.1*s)+Vector((0,0,math.sin(t*2.4)*.75*s))
            for sign in [-1,1]:
                q=len(v);tip=p+side*sign*(.32*(1-t)*s)+d*.23*s
                v.extend([tuple(p),tuple(p+d*.18*s),tuple(tip)]);f.extend([(q,q+1,q+2),(q+2,q+1,q)])
    return mesh('Fougere / frondes',v,f,c,[M['fern'],M['leaflight']],[i%5==0 for i in range(len(f))])

def hut(hx,hy,a,s,index,parent):
    c=col(f'Cabane {index} • refuge solitaire',parent);z=6.7
    def pt(x,y,h):return (hx+s*(x*math.cos(a)-y*math.sin(a)),hy+s*(x*math.sin(a)+y*math.cos(a)),z+h*s)
    def bx(n,p,size,m):return box(f'Cabane {index} / '+n,pt(*p),tuple(v*s for v in size),c,m,a)
    bx('socle de gres-col',(0,0,.16),(5.6,4.7,.32),M['stone'])
    bx('torchis ocre-col',(0,0,1.6),(4.9,4.1,2.8),M['plaster' if index!=2 else 'plaster2'])
    for xx in [-2.47,2.47]:
        for yy in [-2.08,2.08]:beam('Cabane / poteau-col',pt(xx,yy,.25),pt(xx,yy,3.1),.13*s,c,M['wood'])
    # Unequal weathered plank roof with readable overhang and exposed ridge.
    for side in [-1,1]:
        for k in range(15):
            yy=-2.55+k*.35
            verts=[pt(0,yy,4.25),pt(side*2.92,yy,2.85),pt(side*2.92,yy+.34,2.85),pt(0,yy+.34,4.25)]
            mesh('Cabane / planche de toit-col',verts,[(0,1,2,3),(3,2,1,0)],c,[M['rooflight'] if k%4==0 else M['roof']])
    beam('Cabane / faitiere-col',pt(0,-2.7,4.24),pt(0,2.7,4.24),.14*s,c,M['wood'])
    bx('porte ancienne',(0,-2.065,1.3),(1.04,.09,2.05),M['wood'])
    for xx in [-.55,.55]:bx('cadre porte',(xx,-2.14,1.35),(.12,.16,2.3),M['barklight'])
    bx('linteau',(0,-2.14,2.51),(1.22,.17,.15),M['barklight'])
    for xx in [-1.5,1.5]:
        bx('fenetre sombre',(xx,-2.075,1.83),(.60,.08,.65),M['dark'])
        bx('volet',(xx+.38,-2.15,1.83),(.24,.12,.7),M['rooflight'])
        bx('appui',(xx,-2.20,1.46),(.80,.34,.12),M['wood'])
    bx('marche-col',(0,-2.60,.12),(1.8,.9,.24),M['stone'])
    # A small shaded porch, patched linen, bench and useful lived-in objects.
    for xx in [-1.75,1.75]:beam('Cabane / auvent poteau-col',pt(xx,-4.1,0),pt(xx,-4.1,2.65),.08*s,c,M['wood'])
    mesh('Cabane / toile patinee',[pt(-1.9,-2.15,2.95),pt(1.9,-2.15,2.95),pt(1.9,-4.3,2.60),pt(0,-4.3,2.4),pt(-1.9,-4.3,2.60)],[(0,1,2,3,4),(4,3,2,1,0)],c,[M['linen']])
    bx('banc-col',(-1.9,-2.9,.52),(1.35,.46,.15),M['rooflight'])
    for xx in [-2.35,-1.45]:bx('pied banc-col',(xx,-2.9,.25),(.13,.30,.5),M['wood'])
    for k in range(3):
        p=pt(2.9,1+k*.4,.26);beam('Cabane / buches',p,Vector(p)+Vector((.9*s,0,0)),.17*s,c,M['bark'])
    for xx,yy in [(3,-1.5),(2.9,-2.25)]:
        p=pt(xx,yy,.26);rock('Cabane / jarre en terre',*p,(.28*s,.28*s,.6*s),c,M['clay'])
    return c

def build():
    global M
    assert bpy.context.scene.name=='Scene' and bpy.data.filepath.endswith('Foret_des_lueurs12.blend')
    assert not bpy.data.collections.get(LABEL),'Already built; edit saved result instead'
    setup();root=col(LABEL,bpy.context.scene.collection)
    M={k:mat('Oasis • '+k,v) for k,v in {'sand':(.63,.45,.25),'stone':(.44,.32,.22),'gray':(.27,.31,.29),'bark':(.23,.12,.055),'barklight':(.43,.29,.14),'leaf':(.16,.29,.075),'leaflight':(.33,.43,.11),'fern':(.19,.37,.14),'wood':(.23,.16,.105),'roof':(.33,.25,.15),'rooflight':(.48,.39,.24),'plaster':(.64,.49,.29),'plaster2':(.54,.41,.26),'dark':(.065,.075,.058),'linen':(.68,.59,.40),'clay':(.51,.25,.12),'water':(.035,.31,.29)}.items()}
    terrainmat=M['sand'];vc=terrainmat.node_tree.nodes.new('ShaderNodeVertexColor');vc.layer_name='Biome';terrainmat.node_tree.links.new(vc.outputs['Color'],terrainmat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
    tc=col('01 • Seize tuiles de terrain',root);records=[]
    for row in range(2):
        for ix in range(8):
            x0=-288+ix*64;y0=168+row*64;idx=48+row*8+ix;name=f'Terrain_{idx:02d}_Nord_oasis-col'
            v=[(x0+i*64/N,y0+j*64/N,height(x0+i*64/N,y0+j*64/N)) for j in range(N+1) for i in range(N+1)];f=[]
            for j in range(N):
                for i in range(N):
                    q=j*(N+1)+i;f.extend([(q,q+1,q+N+2),(q,q+N+2,q+N+1)])
            o=mesh(name,v,f,tc,[terrainmat]);colors=o.data.color_attributes.new(name='Biome',type='FLOAT_COLOR',domain='POINT');rgba=[]
            for x,y,z in v:
                n=.5+.18*math.sin(x*.8)*math.cos(y*.7);west=1-smooth((x+210)/120);sand=(.52+n*.18,.37+n*.15,.19+n*.11);grass=(.24,.32,.11)
                rgba.extend([sand[k]*(1-west)+grass[k]*west for k in range(3)]+[1])
            colors.data.foreach_set('color',rgba)
            for p in o.data.polygons:p.use_smooth=True
            normals=[Vector((height(x-.05,y)-height(x+.05,y),height(x,y-.05)-height(x,y+.05),.1)).normalized() for x,y,z in v]
            o.data.normals_split_custom_set_from_vertices(normals)
            records.append({'object':name,'bounds':[x0,y0,x0+64,y0+64]})
    wc=col('02 • Reservoir et exutoire',root)
    v=[(CX,CY,W)];f=[];S=128;R=20
    for j in range(1,R+1):
        for i in range(S):
            a=i*math.tau/S;rad=(1+.085*math.sin(3*a+.5)+.045*math.cos(5*a))*.93*j/R
            v.append((CX+24*math.cos(a)*rad,CY+18*math.sin(a)*rad,W))
    for i in range(S):f.append((0,1+i,1+(i+1)%S))
    for j in range(R-1):
        for i in range(S):a=1+j*S+i;b=1+j*S+(i+1)%S;f.append((a,a+S,b+S,b))
    mesh('Water_Oasis_Reservoir',v,f,wc,[M['water']])
    for label,y0,y1,xfn,zfn,width in [('Exutoire',177,199,streamx,lambda y:5.15+.35*smooth((y-177)/20),1.45),('Source',101,109,lambda y:6.4,lambda y:.045+.02*(y-101),3.9)]:
        v=[];f=[]
        for j in range(81):
            y=y0+(y1-y0)*j/80
            for side in [-1,1]:v.append((xfn(y)+side*width,y,zfn(y)))
        for j in range(80):q=j*2;f.append((q,q+1,q+3,q+2))
        mesh('Water_Oasis_'+label,v,f,wc,[M['water']])
    rc=col('03 • Rochers de source et gres',root)
    for x,y,z,s in [(1.3,105.5,.1,(2.2,2.7,3.2)),(11.5,105.8,.1,(2.7,2.8,3.8)),(4.1,108,1.1,(3.0,2.0,3.1)),(8.9,109,1.7,(3.4,2.2,3.6)),(6.7,110,3.7,(3.1,2.4,2.0))]:rock('Source / chaos rocheux-col',x,y,z,s,rc,M['gray'])
    for x,y,s in [(3.0,179,(2.7,3.2,2.5)),(10.8,179,(2.8,3.0,2.9)),(7.0,176.8,(3.8,2.1,2.4))]:rock('Exutoire / perte sous la montagne-col',x,y,height(x,y),s,rc,M['stone'])
    for i in range(120):
        x=rng.uniform(-270,212);y=rng.uniform(176,286)
        if radius(x,y)<1.25 or any(math.hypot(x-hx,y-hy)<9 for hx,hy,_,_ in HUTS) or (abs(x-34)<6 and y<216):continue
        s=rng.uniform(.35,1.7);rock('Gres / bloc erode-col',x,y,height(x,y), (s,s*rng.uniform(.6,1.3),s*.8),rc,M['stone'])
    pc=col('04 • Palmeraie et fougeres',root)
    palms=[(-20,202,.92),(-24,207,1.13),(-12,233,1.05),(-4,240,.87),(24,235,.95),(32,223,1.05),(39,217,.92),(22,190,.85),(-15,191,1.1),(-34,231,.84),(48,246,.9),(1,253,1.04),(58,229,.8)]
    for x,y,s in palms:palm(x,y,s,rng.random()*math.tau,pc)
    for i in range(110):
        a=rng.random()*math.tau;r=rng.uniform(1.05,1.38);x=CX+26*math.cos(a)*r;y=CY+20*math.sin(a)*r
        if (abs(y-213)<3 and x>23) or any(math.hypot(x-hx,y-hy)<6 for hx,hy,_,_ in HUTS) or (abs(x-6)<6 and y<200):continue
        fern(x,y,rng.uniform(.45,1.1),pc)
    hc=col('05 • Habitations eparses',root)
    for i,(x,y,a,s) in enumerate(HUTS):hut(x,y,a,s,i+1,hc)
    dc=col('06 • Ponton de peche',root)
    for i in range(37):
        x=18+i*.43;box('Ponton / planche-col',(x,213,6.38),(.41,2.25,.18),dc,M['rooflight'] if i%5==0 else M['wood'])
    for y in [212.2,213.8]:beam('Ponton / longeron-col',(17.8,y,6.1),(34,y,6.1),.15,dc,M['bark'])
    for x in [18,22,26,30,33.5]:
        for y in [211.95,214.05]:beam('Ponton / pilotis-col',(x,y,3.7),(x,y,6.7),.14,dc,M['wood'])
    # Broad fishing end and open water edge.
    for i in range(9):box('Ponton / plateforme-col',(18+i*.43,213,6.38),(.41,3.8,.18),dc,M['rooflight'])
    box('Ponton / banc-col',(20.2,214.2,6.92),(1.5,.45,.16),dc,M['wood'])
    for x in [19.6,20.8]:box('Ponton / pied banc-col',(x,214.2,6.66),(.12,.28,.48),dc,M['wood'])
    # A gently graded threshold rather than a raised step at the bank.
    mesh('Ponton / raccord-col',[(33.5,211.87,6.47),(36,211.87,6.31),(36,214.13,6.31),(33.5,214.13,6.47)],[(0,1,2,3)],dc,[M['wood']])
    report={'source':bpy.data.filepath,'tiles':records,'total_world_tiles':64,'bounds_godot_xz':[-288,-296,224,216],'lake_center_blender':[CX,CY,W],'lake_radii':[24,18],'river_source_blender':[6.4,104,.045],'flow':'Reservoir > visible outlet > underground beneath ridge > rocky spring > existing river','huts':HUTS,'palms':len(palms),'pier_godot':[20,6.47,-213]}
    (ROOT/'oasis_v12_manifest.json').write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding='utf8')
    return report

def export_all():
    # Group only temporary copies for the game. Source assets remain individually editable.
    scope={'__file__':str(ROOT/'expand_castle_west.py')};exec(compile((ROOT/'expand_castle_west.py').read_text(encoding='utf8'),str(ROOT/'expand_castle_west.py'),'exec'),scope)
    root=bpy.data.collections[LABEL];tmp=col('99 • Export oasis temporaire',bpy.context.scene.collection);targets=[]
    try:
        groups={}
        for c in root.children:
            if c.name.startswith('01'):
                targets.extend(c.objects);continue
            for o in c.all_objects:
                if o.type!='MESH':continue
                if o.name.startswith('Water'):targets.append(o);continue
                if c.name.startswith('04'):tag='OasisPalmWood-col' if '-col' in o.name else 'OasisFoliage'
                elif c.name.startswith('03'):tag='OasisRocks-col'
                elif c.name.startswith('05'):tag='OasisCabins-col' if '-col' in o.name else 'OasisCabinDetails'
                else:tag='OasisPier-col'
                groups.setdefault(tag,[]).append(o)
        for tag,obs in groups.items():targets.append(scope['merged'](tag,obs,tmp))
        for o in bpy.context.selected_objects:o.select_set(False)
        for o in targets:o.select_set(True)
        bpy.context.view_layer.objects.active=targets[0]
        dest=OUT/'oasis_du_nord.glb'
        bpy.ops.export_scene.gltf(filepath=str(dest),export_format='GLB',use_selection=True,use_active_scene=True,export_animations=False,export_cameras=False,export_lights=False,export_yup=True)
        return {'file':str(dest),'bytes':dest.stat().st_size,'objects':len(targets)}
    finally:
        for o in list(tmp.objects):
            me=o.data;bpy.data.objects.remove(o,do_unlink=True)
            if me.users==0:bpy.data.meshes.remove(me)
        bpy.data.collections.remove(tmp)
