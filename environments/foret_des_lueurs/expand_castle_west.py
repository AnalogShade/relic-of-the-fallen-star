"""Western plains and integrated castle. Run build once in the version 11 world via MCP."""
import bpy, math, random, bisect, json
from pathlib import Path
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
ROOT=Path(__file__).resolve().parent
OUT=ROOT.parents[1]/'godot/assets/environment/world'
N=180
CENTER=Vector((-226,32,12))
ANGLE=math.pi/2-.35
ROT=Matrix.Rotation(ANGLE,4,'Z')
TRANS=Matrix.Translation(CENTER)@ROT@Matrix.Translation(Vector((-2,-4,0)))
POLY=[(-30,-20),(5,-32),(32,-18),(38,12),(18,38),(-18,32),(-32,10)]
LABEL='60 • Ouest — plaines et château'
PATH=[(-56,-5),(-75,2),(-96,8),(-115,15),(-138,18),(-156,13),(-175,8.1)]

def smooth(t):
    t=max(0,min(1,t));return t*t*(3-2*t)
def interp(xs,vals,x):
    i=max(0,min(len(xs)-2,bisect.bisect_right(xs,x)-1));t=(x-xs[i])/(xs[i+1]-xs[i]);return vals[i]*(1-t)+vals[i+1]*t
def makecol(name,parent):
    c=bpy.data.collections.new(name);parent.children.link(c);return c
def mesh(name,v,f,c,materials=()):
    me=bpy.data.meshes.new(name);me.from_pydata(v,[],f);me.update()
    for m in materials:me.materials.append(m)
    o=bpy.data.objects.new(name,me);c.objects.link(o);return o
def ratio(x,y):
    # Convex polygon gauge: exact straight edges matching the castle's moat.
    p=ROT.inverted()@(Vector((x,y,0))-Vector((CENTER.x,CENTER.y,0)))
    out=0
    for i,a in enumerate(POLY):
        b=POLY[(i+1)%len(POLY)];ax,ay=a[0]-2,a[1]-4;dx,dy=b[0]-a[0],b[1]-a[1]
        den=dy*ax-dx*ay
        out=max(out,(dy*p.x-dx*p.y)/den)
    return out
def coast_y(x):return interp(OXS,OYS,x)
def pdist(x,y):
    best=1e6
    for a,b in zip(PATH,PATH[1:]):
        dx,dy=b[0]-a[0],b[1]-a[1]; t=max(0,min(1,((x-a[0])*dx+(y-a[1])*dy)/(dx*dx+dy*dy)))
        best=min(best,math.hypot(x-a[0]-dx*t,y-a[1]-dy*t))
    return best
def height(x,y):
    d=-96-x;edge=interp(YS,HS,y);slope=interp(YS,SS,y)
    plain=9.5+1.3*math.sin(x*.025+y*.027)+.7*math.sin(y*.056-x*.012)
    plain+=3.8*smooth((y-72)/75)*(.65+.35*math.sin(x*.029))
    shore=coast_y(x)
    if y < -88:
        if y>=shore:plain*=1-smooth((-88-y)/(-88-shore))
        else:plain=-min(8,(shore-y)*.14)
    blend=smooth(d/48)
    h=(edge-slope*d*math.exp(-d/10))*(1-blend)+plain*blend
    r=ratio(x,y)
    if r<1.53:
        if r<=1.12: profile=-.16
        elif r<1.16:profile=-.16-(r-1.12)/.04*3
        elif r<=1.44:profile=-3.16
        else:profile=-3.16+(r-1.44)/.09*2.9
        h=12+profile
    elif r<1.95:
        h=(12-.1)*(1-smooth((r-1.53)/.42))+h*smooth((r-1.53)/.42)
    return h
def setup():
    global YS,HS,SS,OXS,OYS
    bd={};inside={}
    for o in bpy.data.scenes['Scene'].objects:
        if o.type!='MESH' or not o.name.startswith('Terrain'):continue
        for v in o.data.vertices:
            p=o.matrix_world@v.co
            if abs(p.x+96)<.0005:bd[round(p.y,5)]=p.z
            if abs(p.x+96-64/N)<.0005:inside[round(p.y,5)]=p.z
    YS=sorted(bd);HS=[bd[y] for y in YS];SS=[(inside.get(y,bd[y])-bd[y])/(64/N) for y in YS]
    assert len(YS)>=1080
    ocean=bpy.data.objects['Ocean']; vals={}
    # First row of existing ocean includes wide X spacing outside the previous map.
    for v in ocean.data.vertices:
        p=ocean.matrix_world@v.co
        vals[p.x]=max(vals.get(p.x,-1e9),p.y)
    OXS=sorted(vals);OYS=[vals[x] for x in OXS]

def clone(name,proto,c,x,y,z,scale,angle):
    o=bpy.data.objects.new(name,proto.data);c.objects.link(o);o.location=(x,y,z);o.scale=scale;o.rotation_euler.z=angle;return o
def build():
    assert bpy.context.scene.name=='Scene' and bpy.data.filepath.endswith('Foret_des_lueurs11.blend')
    assert not bpy.data.collections.get(LABEL),'Extension already built'
    setup();scene=bpy.context.scene;parent=makecol(LABEL,scene.collection)
    mat=bpy.data.materials.new('Prairies • sol continu');mat.use_nodes=True;mat.diffuse_color=(.24,.32,.11,1)
    bs=mat.node_tree.nodes.get('Principled BSDF');bs.inputs['Roughness'].default_value=.94
    vc=mat.node_tree.nodes.new('ShaderNodeVertexColor');vc.layer_name='Biome';mat.node_tree.links.new(vc.outputs['Color'],bs.inputs['Base Color'])
    records=[];rng=random.Random(113)
    for row in range(6):
        y0=-216+row*64
        for col in range(3):
            x0=-288+col*64;index=30+row*3+col
            title=['Rivage_occidental','Dunes_des_pres','Prairies_du_sud','Plaine_du_chateau','Pres_des_hauteurs','Collines_occidentales'][row]
            name=f'{index:02d}_{title}_{col+1}'
            c=makecol(name,parent);tc=makecol(name+' / Terrain',c);trees=makecol(name+' / Arbres',c);leaves=makecol(name+' / Feuillage',c);rocks=makecol(name+' / Rochers',c);grass=makecol(name+' / Herbes',c)
            v=[(x0+i*64/N,y0+j*64/N,height(x0+i*64/N,y0+j*64/N)) for j in range(N+1) for i in range(N+1)]
            f=[]
            for j in range(N):
                for i in range(N):
                    a=j*(N+1)+i;f.extend([(a,a+1,a+N+2),(a,a+N+2,a+N+1)])
            o=mesh('Terrain_'+name+'-col',v,f,tc,[mat]);me=o.data
            colors=me.color_attributes.new(name='Biome',type='FLOAT_COLOR',domain='POINT');rgba=[]
            for x,y,z in v:
                n=.5+.25*math.sin(x*.6)*math.sin(y*.7);coast=smooth((-y-92)/43);dirt=1-smooth((pdist(x,y)-1.2)/1.1)
                base=[.20+n*.07,.28+n*.08,.075+n*.025];sand=[.72,.56,.33]
                color=[(base[k]*(1-coast)+sand[k]*coast)*(1-dirt*.22) for k in range(3)];rgba.extend(color+[1])
            colors.data.foreach_set('color',rgba)
            for p in me.polygons:p.use_smooth=True
            # Normals follow the continuous height field; old-edge normal uses the existing slope.
            normals=[]
            for x,y,z in v:
                e=.05
                dx=interp(YS,SS,y) if abs(x+96)<.001 else (height(x+e,y)-height(x-e,y))/(2*e)
                dy=(height(x,y+e)-height(x,y-e))/(2*e)
                normals.append(Vector((-dx,-dy,1)).normalized())
            me.normals_split_custom_set_from_vertices(normals)
            occupied=[]
            for trial in range(180):
                x=rng.uniform(x0+2,x0+62);y=rng.uniform(y0+2,y0+62);z=height(x,y)
                if z<1.8 or y<-112 or ratio(x,y)<1.7 or pdist(x,y)<(19 if x<-108 else 6):continue
                probability=.45 if x>-125 else (.17 if x>-165 else .08)
                if rng.random()>probability:continue
                if any((x-a)**2+(y-b)**2<22 for a,b in occupied):continue
                occupied.append((x,y));p=rng.randrange(4);s=rng.uniform(.63,1.12);scale=(s*rng.uniform(.85,1.08),s*rng.uniform(.85,1.08),s*rng.uniform(.9,1.15));a=rng.random()*math.tau
                clone('Wood_'+name,bpy.data.objects[f'Library_Wood_{p}'],trees,x,y,z-.12,scale,a)
                clone('Leaves_'+name,bpy.data.objects[f'Library_Leaves_{p}'],leaves,x,y,z-.12,scale,a)
            for k in range(15):
                x=rng.uniform(x0+1,x0+63);y=rng.uniform(y0+1,y0+63);z=height(x,y)
                if z<.4 or ratio(x,y)<1.64 or pdist(x,y)<3.5:continue
                s=rng.uniform(.45,1.45);clone('Rocks_'+name,bpy.data.objects[f'Library_Rock_{k%4}'],rocks,x,y,z-.2*s,(s,s*.8,s*.7),rng.random()*math.tau)
            for k in range(26):
                x=rng.uniform(x0+1,x0+63);y=rng.uniform(y0+1,y0+63);z=height(x,y)
                if z<2 or y<-106 or ratio(x,y)<1.58 or pdist(x,y)<2.6:continue
                s=rng.uniform(.4,.7);clone('Undergrowth_'+name,bpy.data.objects['Library_Grass'],grass,x,y,z-.08,(s,s,s),rng.random()*math.tau)
            records.append({'name':name,'collection':c.name,'bounds_blender':[x0,y0,x0+64,y0+64],'trees':len(trees.objects),'rocks':len(rocks.objects)})
    # Independent object copies preserve the editable isolated castle scene.
    cc=makecol('70 • Château — intégré aux plaines',scene.collection)
    omitted={'Terrain_Base','Berge herbeuse-col','Talus périphérique-col'}
    for o in bpy.data.scenes['Château • Douves et cité'].objects:
        if o.type!='MESH' or o.name in omitted:continue
        n=o.copy();n.name='Citadelle / '+o.name;cc.objects.link(n);n.matrix_world=TRANS@o.matrix_world;n.hide_render=False;n.hide_set(False)
    # Shallow ramp over the raised stone landing prevents the character catching its lip.
    gy=8.092163
    xs=[-177.,-174.7,-172.4];zs=[12.22,12.22,height(-172.4,gy)-.02]
    rv=[(x,y,z) for x,z in zip(xs,zs) for y in [gy-1.84,gy+1.84]]
    mesh('Citadelle / Pont_Raccord_en_pente-col',rv,[(0,2,3,1),(2,4,5,3)],cc,[bpy.data.materials['Château • Calcaire clair']])
    # Presentation camera aligned along the meadow approach.
    cams=makecol('81 • Vues — plaines et château',scene.collection)
    cd=bpy.data.cameras.new('Plaines • Vue vers la citadelle');cam=bpy.data.objects.new(cd.name,cd);cams.objects.link(cam)
    cam.location=(-91,-72,55);target=Vector((-214,28,21));cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler();cd.lens=35;cd.clip_end=3000;scene.camera=cam
    scene.render.resolution_x=1500;scene.render.resolution_y=900;scene.render.resolution_percentage=100
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.clip_end=4000;area.spaces.active.region_3d.view_perspective='CAMERA';area.spaces.active.region_3d.view_camera_offset=(0,0);area.spaces.active.region_3d.view_camera_zoom=10
    report={'source':bpy.data.filepath,'tiles':records,'total_world_tiles':48,'bounds_godot_xz':[-288,-168,224,216],'castle_center_blender':list(CENTER),'castle_angle':ANGLE,'bridge_landing_blender':list(TRANS@Vector((-12.5+math.sin(.35)*27.6,-26-math.cos(.35)*27.6,0))),'path_blender':PATH,'edge_samples':len(YS)}
    (ROOT/'castle_west_manifest.json').write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding='utf8')
    bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
    return report

def merged(name,objects,c):
    v=[];f=[];mats=[];lookup={};indices=[];dg=bpy.context.evaluated_depsgraph_get()
    for o in objects:
        eo=o.evaluated_get(dg);me=eo.to_mesh();off=len(v);v.extend([o.matrix_world@p.co for p in me.vertices]);slots=[]
        for mat in me.materials:
            key=mat.name if mat else 'None'
            if key not in lookup:lookup[key]=len(mats);mats.append(mat)
            slots.append(lookup[key])
        for p in me.polygons:f.append(tuple(off+i for i in p.vertices));indices.append(slots[p.material_index] if slots else 0)
        eo.to_mesh_clear()
    ob=mesh(name,v,f,c,[m for m in mats if m])
    for p,i in zip(ob.data.polygons,indices):p.material_index=i
    return ob
def export_tile(index):
    report=json.loads((ROOT/'castle_west_manifest.json').read_text(encoding='utf8'));rec=report['tiles'][index];c=bpy.data.collections[rec['collection']]
    tmp=makecol('99 • Export ouest temporaire',bpy.context.scene.collection);objs=[]
    try:
        for sub in c.children:
            if not sub.objects:continue
            tag=sub.name.split(' / ')[-1]
            if tag=='Terrain':objs.extend(sub.objects);continue
            name={'Arbres':'Wood-col','Feuillage':'Leaves','Rochers':'Rocks-col','Herbes':'Undergrowth'}[tag]
            objs.append(merged(name,list(sub.objects),tmp))
        for o in bpy.data.objects:o.select_set(False)
        for o in objs:o.select_set(True)
        bpy.context.view_layer.objects.active=objs[0]
        target=OUT/('tile_'+rec['name'].lower()+'.glb')
        bpy.ops.export_scene.gltf(filepath=str(target),export_format='GLB',use_selection=True,use_active_scene=True,export_animations=False,export_cameras=False,export_lights=False,export_yup=True)
        return {'file':target.name,'bytes':target.stat().st_size}
    finally:
        for o in list(tmp.objects):
            me=o.data;bpy.data.objects.remove(o,do_unlink=True)
            if me.users==0:bpy.data.meshes.remove(me)
        bpy.data.collections.remove(tmp)
def export_castle():
    c=bpy.data.collections['70 • Château — intégré aux plaines'];tmp=makecol('99 • Export château temporaire',bpy.context.scene.collection)
    groups={'CastleStructure-col':[],'CastleDetails':[],'Water_Moat':[],'CastleGround-col':[]}
    for o in c.objects:
        n=o.name.split(' / ')[-1]
        if n.startswith('Eau •'):key='Water_Moat'
        elif n in ['Terre-plein de la cité-col','Escarpe intérieure-col','Fond des douves-col','Contrescarpe-col']:key='CastleGround-col'
        elif n.startswith(('Berge •','Bannière','Maison •','Tour •','Courtine •','Donjon •','Douve •')):key='CastleDetails'
        else:key='CastleStructure-col'
        groups[key].append(o)
    objs=[]
    try:
        for name,objects in groups.items():
            if objects:objs.append(merged(name,objects,tmp))
        for o in bpy.data.objects:o.select_set(False)
        for o in objs:o.select_set(True)
        bpy.context.view_layer.objects.active=objs[0]
        dest=OUT/'chateau_des_plaines.glb'
        bpy.ops.export_scene.gltf(filepath=str(dest),export_format='GLB',use_selection=True,use_active_scene=True,export_animations=False,export_cameras=False,export_lights=False,export_yup=True)
        return {'file':dest.name,'bytes':dest.stat().st_size,'groups':[(o.name,len(o.data.polygons)) for o in objs]}
    finally:
        for o in list(tmp.objects):
            me=o.data;bpy.data.objects.remove(o,do_unlink=True)
            if me.users==0:bpy.data.meshes.remove(me)
        bpy.data.collections.remove(tmp)
