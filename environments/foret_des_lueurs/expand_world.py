"""World extension. Run functions in the open Blender copy through Blender MCP.
Original meshes/materials are never edited. Export copies are temporary.
Coordinates here are Blender Z-up; Godot maps (x,y,z) to (x,z,-y).
"""
import bpy, math, random, json, pathlib, hashlib
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

ROOT = pathlib.Path(bpy.data.filepath).parents[2]
OUT = ROOT / 'environments/foret_des_lueurs'
TILES = [(-1,1,'01_Cretes_des_brumes'),(0,1,'02_Vallee_des_sources'),(1,1,'03_Monts_de_schiste'),
         (-1,0,'04_Bois_du_foyer'),(1,0,'05_Collines_du_levant'),
         (-1,-1,'06_Vallons_des_fougeres'),(0,-1,'07_Meandres_du_sud'),(1,-1,'08_Hauts_pres')]

def col(name,parent=None):
    c=bpy.data.collections.get(name)
    if c is None:
        c=bpy.data.collections.new(name)
        (parent or bpy.context.scene.collection).children.link(c)
    return c

def mesh(name,v,f,mats,c,indices=None,smooth=False):
    me=bpy.data.meshes.new(name);me.from_pydata(v,[],f);me.update()
    for m in mats:me.materials.append(m)
    for p in me.polygons:
        p.use_smooth=smooth
        if indices is not None:p.material_index=indices[p.index]
    o=bpy.data.objects.new(name,me);c.objects.link(o);return o

def merged(name,objects,c,origin=Vector((0,0,0)),filter_fn=None):
    verts=[];faces=[];indices=[];mats=[];lookup={}
    for o in objects:
        coords=[o.matrix_world@v.co-origin for v in o.data.vertices]
        base=len(verts);verts.extend(coords)
        slots=[]
        for m in o.data.materials:
            if m.name not in lookup:lookup[m.name]=len(mats);mats.append(m)
            slots.append(lookup[m.name])
        for p in o.data.polygons:
            if filter_fn and not filter_fn(o,p,coords):continue
            faces.append(tuple(base+i for i in p.vertices));indices.append(slots[p.material_index] if slots else 0)
    return mesh(name,verts,faces,mats,c,indices)

def progress(stage,**kw):
    p=OUT/'world_expansion_state.json';state=json.loads(p.read_text(encoding='utf-8'))
    state.update(stage=stage,**kw);p.write_text(json.dumps(state,indent=2,ensure_ascii=False),encoding='utf-8')
    (OUT/'WORLD_EXPANSION_PROGRESS.md').write_text('# Extension du monde — reprise\n\n'+
        'Source : Foret_des_lueurs1.blend. Exécuter expand_world.py via MCP Blender.\n'+
        'Zone originale conservée ; seuls son ancien décor de fond et le volume de brume sont masqués dans la copie étendue.\n\n'+
        '```json\n'+json.dumps(state,indent=2,ensure_ascii=False)+'\n```\n',encoding='utf-8')

def init():
    assert bpy.data.filepath.endswith('Foret_des_lueurs1.blend'), 'Open the authorized environment copy'
    original=col('00 • Zone originale — finale')
    for c in list(bpy.context.scene.collection.children):
        if c!=original and c.name[:2] in ['01','02','03','04','05','06','07','08']:
            original.children.link(c);bpy.context.scene.collection.children.unlink(c)
    col('10 • Monde — huit secteurs')
    library=col('90 • Bibliothèque — assets réutilisés')
    library.hide_render=True;library.hide_viewport=True
    bpy.data.objects['Relief • arrière-plan'].hide_render=True
    bpy.data.objects['Relief • arrière-plan'].hide_set(True)
    bpy.data.objects['Atmosphère • brume de sous-bois'].hide_render=True
    bpy.data.objects['Atmosphère • brume de sous-bois'].hide_set(True)
    trunks=[o for o in bpy.data.collections['03 • Arbres et racines'].objects if o.name.startswith('Tronc')]
    bases=[sum((o.matrix_world@v.co for v in list(o.data.vertices)[:11]),Vector())/11 for o in trunks]
    def nearest(o):
        if o.name.startswith(('Tronc','Racine','Branche')):pt=o.matrix_world@o.data.vertices[0].co
        else:pt=o.matrix_world@(sum((v.co for v in o.data.vertices),Vector())/len(o.data.vertices))
        return min(range(len(bases)),key=lambda i:(pt.x-bases[i].x)**2+(pt.y-bases[i].y)**2)
    wood=list(bpy.data.collections['03 • Arbres et racines'].objects)
    crowns=[o for o in bpy.data.collections['04 • Canopée'].objects if o.name.startswith('Couronne')]
    for j,i in enumerate([0,2,4,5]):
        merged('Library_Wood_%d'%j,[o for o in wood if o.name.startswith(('Tronc','Racine','Branche')) and nearest(o)==i],library,bases[i])
        merged('Library_Leaves_%d'%j,[o for o in crowns if nearest(o)==i],library,bases[i])
    rocks=[o for o in bpy.data.collections['05 • Roches et mousse'].objects if o.name.startswith('Bloc ancien')][:4]
    for i,o in enumerate(rocks):
        center=o.matrix_world.translation.copy()
        merged('Library_Rock_%d'%i,[o],library,center)
    # Extract a small patch of the existing grass instead of copying an entire tile.
    grass=bpy.data.objects['Herbes • tapis de lames effilées'];v=[];f=[];mp={}
    center=Vector((-8,-4,0));center.z=original_height(-8,-4)
    for p in grass.data.polygons:
        co=grass.matrix_world@grass.data.vertices[p.vertices[0]].co
        if (co.x+8)**2+(co.y+4)**2<2.5**2:
            ids=[]
            for k in p.vertices:
                if k not in mp:mp[k]=len(v);v.append(grass.matrix_world@grass.data.vertices[k].co-center)
                ids.append(mp[k])
            f.append(tuple(ids))
    mesh('Library_Grass',v,f,list(grass.data.materials),library)
    bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
    progress('library_ready')
    return {'tree_prototypes':4,'rock_prototypes':len(rocks),'grass_faces':len(f)}

_bvh=None
def original_height(x,y):
    # Sample the actual regular source grid. A ray exactly on the perimeter can
    # miss; nearest-surface fallback then slides sideways up the river bank.
    verts=bpy.data.objects['Terrain • vallée sculptée'].data.vertices
    u=max(0,min(180,(x+32)*180/64));v=max(0,min(180,(y+24)*180/64))
    i=min(179,int(u));j=min(179,int(v));fx=u-i;fy=v-j
    a=verts[j*181+i].co.z*(1-fx)+verts[j*181+i+1].co.z*fx
    b=verts[(j+1)*181+i].co.z*(1-fx)+verts[(j+1)*181+i+1].co.z*fx
    return a*(1-fy)+b*fy

def smooth(t):
    t=max(0,min(1,t));return t*t*(3-2*t)
def cx(y):
    return 1.9*math.sin(y*.19)+.065*y+5*math.sin((y-40)*.055)*smooth((y-40)/20) if y>40 else 1.9*math.sin(y*.19)+.065*y+5*math.sin((y+24)*.065)*smooth((-24-y)/20)
def width(y):return 2.05+.35*math.sin(y*.3+1)+2.8*smooth((-24-y)/50)+1.4*smooth((y-40)/50)
def raw_height(x,y):
    h=2.5+1.1*math.sin(x*.08+y*.045)+.8*math.cos(y*.1-x*.04)
    for px,py,amp,sx,sy in [(-66,76,29,24,29),(67,77,40,25,24),(-77,6,17,26,30),(76,8,22,25,29),(-65,-65,13,25,22),(62,-59,18,31,26),(-36,101,16,18,16)]:
        h+=amp*math.exp(-((x-px)/sx)**2-((y-py)/sy)**2)
    h+=.55*math.sin(x*.32+y*.18)*math.sin(y*.23)+.22*math.cos(x*.85+y*.55)
    d=abs(x-cx(y));bank=1-math.exp(-max(0,d-width(y)+.2)*.42)
    return -.48+bank*(h+.48)

CABIN=(-56,1)
def height(x,y):
    d=math.hypot(max(-32-x,0,x-32),max(-24-y,0,y-40))
    if d<1e-6:return original_height(x,y)
    h=raw_height(x,y)
    r=math.hypot(x-CABIN[0],y-CABIN[1])
    h=h*(smooth((r-7)/6))+raw_height(*CABIN)*(1-smooth((r-7)/6))
    if d<16:
        a=smooth(d/16);h=original_height(x,y)*(1-a)+h*a
    return h

PATHS=[ [(-31,1),(-41,0),(-48,-4),(-56,-5)],
        [(-56,-5),(-61,-18),(-68,-31),(-55,-47),(-44,-64)],
        [(-31,21),(-42,30),(-49,47),(-45,63),(-35,81)],
        [(31,9),(42,6),(53,0),(61,-15),(60,-34),(49,-48)],
        [(32,29),(43,35),(49,47),(50,59),(61,66)],
        [(-7,-23),(-12,-35),(-15,-48),(-21,-63),(-23,-82)],
        [(11,39),(14,51),(18,66),(16,80),(22,99)] ]
def path_distance(x,y):
    best=1000
    for path in PATHS:
        for a,b in zip(path,path[1:]):
            vx=b[0]-a[0];vy=b[1]-a[1];t=max(0,min(1,((x-a[0])*vx+(y-a[1])*vy)/(vx*vx+vy*vy)))
            best=min(best,math.hypot(x-a[0]-t*vx,y-a[1]-t*vy))
    return best

def clone(proto,name,c,x,y,z,scale=1,angle=0):
    src=bpy.data.objects[proto];o=bpy.data.objects.new(name,src.data);c.objects.link(o)
    o.location=(x,y,z);o.rotation_euler[2]=angle;o.scale=(scale,scale,scale);return o

def tile(index):
    tx,ty,name=TILES[index];parent=col('10 • Monde — huit secteurs');c=col(name,parent)
    if c.get('complete'):return {'already_complete':name}
    groups={k:col(name+' / '+k,c) for k in ['01 Terrain','02 Eau','03 Arbres','04 Canopée','05 Rochers','06 Sous-bois','07 Sentiers','08 Repères']}
    x0=-32+64*tx;y0=-24+64*ty;N=180;v=[];faces=[]
    for j in range(N+1):
        y=y0+64*j/N
        for i in range(N+1):
            x=x0+64*i/N;v.append((x,y,height(x,y)))
    for j in range(N):
        for i in range(N):
            a=j*(N+1)+i;faces.extend([(a,a+1,a+N+2),(a,a+N+2,a+N+1)])
    mesh('Terrain_'+name,v,faces,[bpy.data.materials['Sol • mousse et terre']],groups['01 Terrain'],smooth=True)
    # Continuous channel, only in the north/south valley tiles.
    if tx==0:
        v=[];faces=[]
        for j in range(241):
            y=y0+64*j/240
            for i in range(13):
                x=cx(y)+(i/12*2-1)*(width(y)+.32);v.append((x,y,.045+.009*math.sin(y*3+x*4)))
        for j in range(240):
            for i in range(12):
                a=j*13+i;faces.append((a,a+1,a+14,a+13))
        mesh('Water_'+name,v,faces,[bpy.data.materials['Eau • turquoise profonde']],groups['02 Eau'],smooth=True)
    rng=random.Random(904+index);positions=[]
    desired=[48,56,36,62,49,53,48,35][index]
    for attempt in range(1800):
        if len(positions)>=desired:break
        x=rng.uniform(x0+2.5,x0+61.5);y=rng.uniform(y0+2.5,y0+61.5);h=height(x,y)
        slope=math.hypot(height(x+.5,y)-height(x-.5,y),height(x,y+.5)-height(x,y-.5))
        if abs(x-cx(y))<width(y)+2.6 or path_distance(x,y)<2.4 or math.hypot(x-CABIN[0],y-CABIN[1])<9:continue
        if slope>1.05 or h>28 or any((x-a)**2+(y-b)**2<28 for a,b in positions):continue
        positions.append((x,y));p=rng.randrange(4);s=rng.uniform(.65,1.12)*(0.85 if h>18 else 1);angle=rng.random()*math.tau
        clone('Library_Wood_%d'%p,'Wood_%s_%03d'%(name,len(positions)),groups['03 Arbres'],x,y,h-.12,s,angle)
        clone('Library_Leaves_%d'%p,'Leaves_%s_%03d'%(name,len(positions)),groups['04 Canopée'],x,y,h-.12,s,angle)
    for i in range(52):
        x=rng.uniform(x0+1,x0+63);y=rng.uniform(y0+1,y0+63)
        if path_distance(x,y)<1.6 or math.hypot(x-CABIN[0],y-CABIN[1])<8:continue
        if abs(x-cx(y))<width(y)+.5:continue
        s=rng.uniform(.25,1.1)*(1.65 if height(x,y)>18 else 1)
        clone('Library_Rock_%d'%(i%4),'Rocks_%s_%03d'%(name,i),groups['05 Rochers'],x,y,height(x,y)-s*.15,s,rng.random()*math.tau)
    for i in range(150):
        x=rng.uniform(x0+2,x0+62);y=rng.uniform(y0+2,y0+62)
        if abs(x-cx(y))<width(y)+1 or height(x,y)>27 or path_distance(x,y)<1.5 or math.hypot(x-CABIN[0],y-CABIN[1])<7:continue
        clone('Library_Grass','Grass_%s_%03d'%(name,i),groups['06 Sous-bois'],x,y,height(x,y),rng.uniform(.65,1.25),rng.random()*math.tau)
    # Narrow footpaths conform to the terrain and continue across tile boundaries.
    pv=[];pf=[]
    for path in PATHS:
        for a,b in zip(path,path[1:]):
            length=math.dist(a,b);steps=math.ceil(length/.4);dx=(b[0]-a[0])/length;dy=(b[1]-a[1])/length
            for j in range(steps):
                points=[]
                for t,side in [(j/steps,-1),(j/steps,1),((j+1)/steps,1),((j+1)/steps,-1)]:
                    x=a[0]+(b[0]-a[0])*t-dy*.75*side;y=a[1]+(b[1]-a[1])*t+dx*.75*side
                    points.append((x,y,height(x,y)+.028))
                mx=sum(p[0] for p in points)/4;my=sum(p[1] for p in points)/4
                if x0<=mx<x0+64 and y0<=my<y0+64 and not(-32<=mx<=32 and -24<=my<=40):
                    k=len(pv);pv.extend(points);pf.extend([(k,k+1,k+2),(k,k+2,k+3)])
    if pf:mesh('Paths_'+name,pv,pf,[bpy.data.materials['Bois de cœur']],groups['07 Sentiers'])
    c['complete']=True;c['tile_grid']=[tx,ty];c['tree_count']=len(positions)
    state=json.loads((OUT/'world_expansion_state.json').read_text(encoding='utf-8'));done=state.get('tiles_completed',[])
    if name not in done:done.append(name)
    bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath);progress('terrain_and_vegetation',tiles_completed=done)
    return {'tile':name,'trees':len(positions),'elevation':[min(p[2] for p in v),max(p[2] for p in v)],'objects':len(c.all_objects)}

def material(name,color):
    m=bpy.data.materials.get(name)
    if m:return m
    m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Roughness'].default_value=.88
    return m

def box(name,loc,size,mat,c,angle=0):
    x,y,z=size;v=[(a*x/2,b*y/2,d*z/2) for a,b,d in [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]]
    o=mesh(name,v,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],[mat],c);o.location=loc;o.rotation_euler[2]=angle;return o

def beam(name,a,b,r,mat,c):
    d=Vector(b)-Vector(a);o=box(name,(Vector(a)+Vector(b))/2,(r,r,d.length),mat,c);o.rotation_euler=d.to_track_quat('Z','Y').to_euler();return o

def cabin():
    parent=bpy.data.collections['04_Bois_du_foyer'];c=col('04_Bois_du_foyer / 09 Cabane du premier foyer',parent)
    if c.get('complete'):return {'already_complete':True}
    x,y=CABIN;z=height(x,y)+.18
    wood=bpy.data.materials['Écorce • 1'];heart=bpy.data.materials['Bois de cœur'];stone=bpy.data.materials['Schiste • 1']
    plaster=material('Cabane • torchis chaud',(.52,.39,.23));dark=material('Cabane • bois ancien',(.12,.075,.044))
    roof=[material('Cabane • bardeaux %d'%i,co) for i,co in enumerate([(.18,.23,.23),(.23,.29,.27),(.29,.31,.25),(.14,.19,.20)])]
    amber=material('Cabane • verre ambré',(.65,.30,.07));p=amber.node_tree.nodes.get('Principled BSDF');p.inputs['Emission Color'].default_value=(1,.40,.09,1);p.inputs['Emission Strength'].default_value=.45
    box('Cabin_Fondation',(x,y,z+.25),(6.4,5.4,.5),stone,c)
    box('Cabin_Torchis',(x,y,z+1.9),(6,5,3.3),plaster,c)
    for xx in [-3,0,3]:
        for yy in [-2.55,2.55]:beam('Cabin_Colombage',(x+xx,y+yy,z+.5),(x+xx,y+yy,z+3.55),.19,dark,c)
    for zz in [.65,2.5,3.5]:
        for yy in [-2.57,2.57]:beam('Cabin_Linteau',(x-3.1,y+yy,z+zz),(x+3.1,y+yy,z+zz),.18,dark,c)
    for xx in [-3.06,3.06]:
        for yy in [-2.5,0,2.5]:beam('Cabin_Poteau',(x+xx,y+yy,z+.5),(x+xx,y+yy,z+3.5),.17,dark,c)
        beam('Cabin_Contreventement',(x+xx,y-2.4,z+.7),(x+xx,y-.1,z+2.45),.14,dark,c)
        beam('Cabin_Contreventement',(x+xx,y+.1,z+2.45),(x+xx,y+2.4,z+.7),.14,dark,c)
    # Pignons and steep overhanging roof, with individually varied wooden shingles.
    for yy in [-2.5,2.5]:
        mesh('Cabin_Pignon',[(x-3,y+yy,z+3.5),(x+3,y+yy,z+3.5),(x,y+yy,z+5.8)],[(0,1,2),(2,1,0)],[plaster],c)
        beam('Cabin_Ferme',(x-3.15,y+yy,z+3.45),(x,y+yy,z+5.85),.2,dark,c)
        beam('Cabin_Ferme',(x,y+yy,z+5.85),(x+3.15,y+yy,z+3.45),.2,dark,c)
    rng=random.Random(88)
    for side in [-1,1]:
        for row in range(10):
            for j in range(13):
                xa=side*(row*.36);xb=side*((row+1)*.36+.075)
                ya=-3.08+j*.48+(.10 if row%2 else 0);yb=ya+.50
                za=5.85-abs(xa)*.69;zb=5.85-abs(xb)*.69
                pts=[(x+xa,y+ya,z+za+.035),(x+xb,y+ya,z+zb+.035),(x+xb,y+yb,z+zb+.035),(x+xa,y+yb,z+za+.035)]
                o=mesh('Cabin_Bardeau',pts,[(0,1,2,3),(3,2,1,0)],[rng.choice(roof)],c)
    beam('Cabin_Faitage',(x,y-3.2,z+5.9),(x,y+3.2,z+5.9),.24,dark,c)
    box('Cabin_Porte_cadre',(x-.55,y-2.66,z+1.55),(1.4,.18,2.3),dark,c)
    for j in range(6):box('Cabin_Porte_planche',(x-1.13+j*.23,y-2.78,z+1.53),(.215,.1,2.1),heart,c)
    for zz in [.9,2.15]:box('Cabin_Porte_ferrure',(x-.55,y-2.85,z+zz),(1.2,.035,.09),dark,c)
    box('Cabin_Poignee',(x-.08,y-2.92,z+1.55),(.1,.09,.17),stone,c)
    for xx in [-2,1.7]:
        box('Cabin_Fenetre_cadre',(x+xx,y-2.64,z+2.05),(1.12,.15,1.15),dark,c)
        box('Cabin_Fenetre_verre',(x+xx,y-2.74,z+2.05),(.9,.06,.93),amber,c)
        box('Cabin_Fenetre_croisillon',(x+xx,y-2.80,z+2.05),(.055,.035,1),dark,c)
        box('Cabin_Fenetre_croisillon',(x+xx,y-2.80,z+2.05),(1,.035,.055),dark,c)
        for sign in [-1,1]:box('Cabin_Volet',(x+xx+sign*.77,y-2.68,z+2.05),(.40,.12,1.1),heart,c,sign*.14)
    for i in range(3):box('Cabin_Marche',(x-.55,y-3.3-i*.42,z+.34-i*.12),(1.7,.65,.24),stone,c)
    # Masonry chimney anchored to the wall, open cap above roof.
    for row in range(15):
        for j in range(2):
            box('Cabin_Cheminee_pierre',(x+2.15+(j-.5)*.5,y+1.25,z+.68+row*.4),(.49,.88,.38),bpy.data.materials['Schiste • '+str((row+j)%3)],c)
    for dx,dy,sx,sy in [(-.62,0,.22,1.18),(.62,0,.22,1.18),(0,-.49,1.05,.20),(0,.49,1.05,.20)]:
        box('Cabin_Cheminee_couronne',(x+2.15+dx,y+1.25+dy,z+6.7),(sx,sy,.26),stone,c)
    box('Cabin_Cheminee_foyer_sombre',(x+2.15,y+1.25,z+6.5),(1,.75,.04),dark,c)
    # Bench, log pile, split-rail fence: a home rather than an isolated prop.
    box('Cabin_Banc',(x+3.9,y-1,z+.55),(.55,2,.16),heart,c)
    for yy in [-1.7,-.3]:box('Cabin_Banc_pied',(x+3.9,y+yy,z+.26),(.4,.18,.5),dark,c)
    for row in range(3):
        for j in range(4-row):beam('Cabin_Buches',(x-3.8+j*.22,y+.5,z+.15+row*.20),(x-3.8+j*.22,y+1.6,z+.15+row*.20),.18,heart,c)
    for xx in [-5,5]:
        for yy in [-4,0,4]:beam('Cabin_Cloture_piquet',(x+xx,y+yy,z-.2),(x+xx,y+yy,z+1.0),.15,dark,c)
        for zz in [.4,.8]:beam('Cabin_Cloture_lisse',(x+xx,y-4,z+zz),(x+xx,y+4,z+zz),.1,heart,c)
    c['complete']=True;c['description']='Cabane d’enfance de Nael — premier foyer'
    bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath);progress('cabin_ready',cabin_blender=[x,y,z])
    return {'cabin_objects':len(c.objects),'position':[x,y,z]}

def export_tile(index):
    name=TILES[index][2];c=bpy.data.collections[name]
    temp=col('99 • Export temporaire');objs=[];materials=[]
    # Static batching on copies only. Keep editable linked instances in source collections.
    mapping={'01 Terrain':'Terrain-col','02 Eau':'Water','03 Arbres':'Wood-col','04 Canopée':'Leaves','05 Rochers':'Rocks-col','06 Sous-bois':'Undergrowth','07 Sentiers':'Paths','08 Repères':'Landmarks-col','09 Cabane du premier foyer':'Cabin-col'}
    selected=list(bpy.context.selected_objects);active=bpy.context.view_layer.objects.active
    try:
        for sub in c.children:
            key=sub.name.split(' / ')[-1]
            if not sub.objects:continue
            o=merged(mapping[key],list(sub.objects),temp);objs.append(o)
            for slot in o.material_slots:
                original=slot.material;m=original.copy();materials.append(m)
                p=original.node_tree.nodes.get('Principled BSDF') if original.use_nodes else None
                color=tuple(p.inputs['Base Color'].default_value) if p else tuple(original.diffuse_color)
                if original.name.startswith('Sol'):color=(.18,.26,.085,1)
                m.use_nodes=True;nodes=m.node_tree.nodes;nodes.clear();out=nodes.new('ShaderNodeOutputMaterial');bs=nodes.new('ShaderNodeBsdfPrincipled')
                bs.inputs['Base Color'].default_value=color;bs.inputs['Roughness'].default_value=.85
                if 'verre ambré' in original.name:bs.inputs['Emission Color'].default_value=(1,.4,.09,1);bs.inputs['Emission Strength'].default_value=.45
                m.node_tree.links.new(bs.outputs['BSDF'],out.inputs['Surface']);slot.material=m
        for o in bpy.context.selected_objects:o.select_set(False)
        for o in objs:o.select_set(True)
        bpy.context.view_layer.objects.active=objs[0]
        dest=ROOT/'godot/assets/environment/world'/('tile_'+name.lower()+'.glb');dest.parent.mkdir(parents=True,exist_ok=True)
        bpy.ops.export_scene.gltf(filepath=str(dest),export_format='GLB',use_selection=True,export_animations=False,export_cameras=False,export_lights=False,export_yup=True)
        info={'file':str(dest),'bytes':dest.stat().st_size,'groups':[(o.name,len(o.data.polygons)) for o in objs]}
    finally:
        for o in objs:
            me=o.data;bpy.data.objects.remove(o,do_unlink=True)
            if me.users==0:bpy.data.meshes.remove(me)
        for m in materials:
            if m.users==0:bpy.data.materials.remove(m)
        bpy.data.collections.remove(temp)
        for o in selected:o.select_set(True)
        bpy.context.view_layer.objects.active=active
    state=json.loads((OUT/'world_expansion_state.json').read_text(encoding='utf-8'));done=state.get('exports_completed',[])
    if name not in done:done.append(name)
    progress('exporting',exports_completed=done)
    return info
