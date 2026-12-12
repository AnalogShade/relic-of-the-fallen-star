"""Two southern rows sampled from the saved terrain, plus a coastal ocean.
Run build() once in the live Blender scene. Existing meshes remain untouched.
"""
import bpy, math, json, bisect
from pathlib import Path
from mathutils import Vector

ROOT = Path(__file__).resolve().parent
PROJECT = ROOT.parents[1] / 'godot'
N = 180
LABEL = '40 • Littoral — plage et océan'
NAMES = ['20_Lisiere_des_dunes','21_Descente_des_marees','22_Cote_des_pins','23_Criques_du_levant','24_Sables_du_soleil',
         '25_Plage_des_brises','26_Baie_des_lueurs','27_Rivage_nacre','28_Lagon_du_levant','29_Plage_doree']

def smooth(a):
    a=max(0,min(1,a)); return a*a*(3-2*a)

def shore(x): return 151+6*math.sin(x*.035)+3*math.sin(x*.079+.8)

def river(z): return .1474023+6*math.sin((z-88)*.045)*smooth((z-88)/12)

def river_width(z): return 5.077569+8*smooth((z-102)/60)

def edge(x):
    k=min(len(BOUND)-2,max(0,bisect.bisect_right(XS,x)-1))
    a,b=BOUND[k:k+2]; t=(x-a[0])/(b[0]-a[0])
    return a[1]*(1-t)+b[1]*t

def height(x,z):
    s=shore(x); t=max(0,min(1,(z-88)/(s-88)))
    if z<=s:
        h=edge(x)*(1-smooth(t))
        h+=2.2*math.sin(math.pi*t)**2*(.65+.35*math.sin(x*.09+z*.07))
        channel=(1-smooth((abs(x-river(z))-river_width(z)+1.2)/4))*smooth((z-88)/7)
        return h*(1-channel)+min(h,-.6)*channel
    return -min(8,(z-s)*.14)

def build():
    global BOUND,XS
    assert bpy.data.collections.get(LABEL) is None, 'Coast already exists'
    assert bpy.context.scene.name=='Scene'
    boundary={}
    for o in bpy.context.scene.objects:
        if o.type=='MESH' and o.name.startswith('Terrain'):
            for v in o.data.vertices:
                p=o.matrix_world@v.co
                if abs(p.y+88)<.001: boundary[round(p.x,5)]=p.z
    BOUND=sorted(boundary.items()); XS=[p[0] for p in BOUND]
    assert len(BOUND)>800 and XS[0]==-96 and XS[-1]==224
    parent=bpy.data.collections.new(LABEL); bpy.context.scene.collection.children.link(parent)
    mat=bpy.data.materials.new('Littoral • herbe, sable sec et sable humide'); mat.use_nodes=True
    attr=mat.node_tree.nodes.new('ShaderNodeVertexColor'); attr.layer_name='Biome'
    bsdf=mat.node_tree.nodes.get('Principled BSDF'); bsdf.inputs['Roughness'].default_value=.9
    mat.node_tree.links.new(attr.outputs['Color'],bsdf.inputs['Base Color'])
    records=[]
    for index,name in enumerate(NAMES):
        x0=-96+(index%5)*64; z0=88+(index//5)*64
        verts=[(x0+64*i/N,-(z0+64*j/N),height(x0+64*i/N,z0+64*j/N)) for j in range(N+1) for i in range(N+1)]
        faces=[]
        for j in range(N):
            for i in range(N):
                a=j*(N+1)+i; faces.extend([(a,a+N+2,a+1),(a,a+N+1,a+N+2)])
        me=bpy.data.meshes.new('Terrain_'+name); me.from_pydata(verts,[],faces); me.materials.append(mat); me.update()
        colors=me.color_attributes.new(name='Biome',type='FLOAT_COLOR',domain='POINT')
        rgba=[]
        for x,y,h in verts:
            n=.5+.25*math.sin(x*1.5-y*.8)*math.sin(y*1.8)
            t=smooth((-y-92)/43); wet=1-smooth((h-.05)/1.5)
            grass=(.20,.28,.08); sand=(.68+n*.1,.52+n*.1,.29+n*.09)
            rgba.extend([((grass[k]*(1-t)+sand[k]*t)*(1-wet*.27)) for k in range(3)]+[1])
        colors.data.foreach_set('color',rgba)
        for p in me.polygons:p.use_smooth=True
        obj=bpy.data.objects.new('Terrain_'+name+'-col',me); parent.objects.link(obj)
        for o in bpy.data.objects:o.select_set(False)
        obj.select_set(True); bpy.context.view_layer.objects.active=obj
        target=PROJECT/'assets/environment/world'/('tile_'+name.lower()+'.glb')
        bpy.ops.export_scene.gltf(filepath=str(target),export_format='GLB',use_selection=True,use_active_scene=True,export_animations=False,export_yup=True)
        records.append({'name':name,'file':str(target),'bounds':[x0,z0,x0+64,z0+64]})
    me=ocean_mesh()
    water=bpy.data.materials.new('Ocean • turquoise'); water.diffuse_color=(.025,.28,.32,1); water.use_nodes=True
    bsdf=water.node_tree.nodes.get('Principled BSDF'); bsdf.inputs['Base Color'].default_value=(.025,.28,.32,1); bsdf.inputs['Roughness'].default_value=.22
    me.materials.append(water)
    obj=bpy.data.objects.new('Ocean',me); parent.objects.link(obj)
    for o in bpy.data.objects:o.select_set(False)
    obj.select_set(True); bpy.context.view_layer.objects.active=obj
    bpy.ops.export_scene.gltf(filepath=str(PROJECT/'assets/environment/world/ocean.glb'),export_format='GLB',use_selection=True,use_active_scene=True,export_animations=False,export_yup=True)
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.shading.color_type='MATERIAL'
            area.spaces.active.region_3d.view_location=Vector((64,-24,0)); area.spaces.active.region_3d.view_distance=530
            area.spaces.active.clip_end=6000
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'Foret_des_lueurs6.blend'))
    report={'source':bpy.data.filepath,'tiles':records,'total_tiles':30,'bounds_godot_xz':[-96,-168,224,216],'sea_level':.045,'boundary_samples':len(BOUND)}
    (ROOT/'coast_manifest.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    return report



def ocean_mesh():
    verts=[]; faces=[]
    xs=[-3000,-2000,-1000,-500,-200]+list(range(-96,225))+[350,600,1100,2100,3100]
    distances=[j*.5 for j in range(65)]+[40+j*30 for j in range(100)]
    stride=len(xs)
    for d in distances:
        for x in xs:
            verts.append((x,-(shore(x)-.6+d),.045))
    for j in range(len(distances)-1):
        for i in range(stride-1):
            a=j*stride+i; faces.append((a,a+stride,a+stride+1,a+1))
    start=len(verts)
    for j in range(169):
        t=j/168
        for i in range(25):
            u=i/12-1
            z=88+t*65
            for k in range(6):
                x=river(z)+river_width(z)*u
                z=88+t*(shore(x)-.6-88)
            verts.append((x,-z,.045))
    for j in range(168):
        for i in range(24):
            a=start+j*25+i; faces.append((a,a+25,a+26,a+1))
    me=bpy.data.meshes.new('Ocean_surface'); me.from_pydata(verts,[],faces); me.update()
    for p in me.polygons:p.use_smooth=True
    return me
