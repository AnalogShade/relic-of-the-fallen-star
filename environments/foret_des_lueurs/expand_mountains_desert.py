"""Add eleven editable 64m tiles to the saved version 4; export selected additions.
Run through blender_bridge.py in the open Blender session. Existing terrain is sampled,
never regenerated. Blender XY maps to Godot X/-Z. Deterministic construction.
"""
import bpy, math, json
from pathlib import Path
from mathutils import Vector

ROOT = Path(bpy.data.filepath).parent
PROJECT = ROOT.parents[1] / 'godot'
LABEL = '30 • Extension — cols et désert'
N = 180
TILES = [(2,-1,'09_Piemont_du_levant'),(2,0,'10_Col_des_cendres'),(2,1,'11_Aiguilles_grises'),
         (3,-1,'12_Mer_de_sable'),(3,0,'13_Dunes_du_passage'),(3,1,'14_Mesas_dorees'),
         (-1,2,'15_Cretes_du_nord'),(0,2,'16_Porte_des_sources'),(1,2,'17_Hauts_plateaux'),
         (2,2,'18_Marches_arides'),(3,2,'19_Horizon_ocre')]
PATHS = [[(61,66),(80,59),(96,58),(111,64),(128,77),(145,81),(162,72),(184,62),(217,66)],
         [(22,99),(22,112),(30,128),(48,143),(74,148),(103,145),(132,139),(164,133),(211,132)]]

def smooth(t):
    t=max(0,min(1,t)); return t*t*(3-2*t)

def old_height(x,y):
    x=max(-96,min(96,x)); y=max(-88,min(104,y))
    tx=min(1,math.floor((x+32)/64)); ty=min(1,math.floor((y+24)/64))
    obj=old[(tx,ty)]; x0=-32+64*tx; y0=-24+64*ty
    u=max(0,min(180,(x-x0)*180/64)); v=max(0,min(180,(y-y0)*180/64))
    i=min(179,int(u)); j=min(179,int(v)); a=u-i; b=v-j
    z=old_verts[(tx,ty)]
    return (z[j*181+i]*(1-a)+z[j*181+i+1]*a)*(1-b)+(z[(j+1)*181+i]*(1-a)+z[(j+1)*181+i+1]*a)*b

def path_sample(x,y):
    best=1e9; height=0
    for path,levels in zip(PATHS,PATH_LEVELS):
        for k,(a,b) in enumerate(zip(path,path[1:])):
            dx=b[0]-a[0];dy=b[1]-a[1]
            t=max(0,min(1,((x-a[0])*dx+(y-a[1])*dy)/(dx*dx+dy*dy)))
            d=math.hypot(x-a[0]-t*dx,y-a[1]-t*dy)
            if d<best:best=d;height=levels[k]*(1-t)+levels[k+1]*t
    return best,height

def height(x,y):
    d=math.hypot(max(0,x-96),max(0,y-104))
    if d==0:return old_height(x,y)
    desert=smooth((max(x-96,y-104)-39)/54)
    h=9+2.4*math.sin(x*.055+y*.032)
    # Staggered ridges with a deliberately open pass between the eastern peaks.
    for px,py,amp,sx,sy in [(122,-62,29,24,26),(128,-9,43,22,28),(125,37,45,23,23),
                           (130,109,51,22,24),(-67,128,36,24,19),(-17,132,31,22,18),
                           (59,124,40,25,19),(179,108,14,20,19),(186,-44,9,27,22)]:
        h+=amp*math.exp(-((x-px)/sx)**2-((y-py)/sy)**2)
    rugged=(math.sin(x*.24+y*.12)*math.sin(y*.21-x*.08)*1.8+math.sin(x*.69+y*.4)*.32)
    h+=rugged*(1-desert*.8)
    dunes=7+3.1*math.sin(x*.105+y*.048+1.2*math.sin(y*.035))+1.2*math.sin(x*.22-y*.062)
    h=h*(1-desert*.87)+dunes*desert*.87
    pd,ph=path_sample(x,y)
    cut=(1-smooth((pd-2.0)/12.0))*(1-desert)
    h=h*(1-cut)+min(h,ph+.07*math.sin(x*.8+y*.6))*cut
    # Match the saved boundary exactly and ease into new relief over 22 metres.
    a=smooth(d/22)
    return old_height(x,y)*(1-a)+h*a

def color(x,y,h):
    d=max(x-96,y-104)
    rock=smooth(d/26); sand=smooth((d-39)/54)
    n=.5+.25*math.sin(x*1.5+y*.8)*math.sin(y*1.8)+.13*math.sin(x*7-y*5)
    grass=(.20,.28,.08); gray=(.27+n*.13,.28+n*.13,.29+n*.13); ochre=(.48+n*.19,.32+n*.17,.15+n*.12)
    c=[(grass[i]*(1-rock)+gray[i]*rock)*(1-sand)+ochre[i]*sand for i in range(3)]
    pd,_=path_sample(x,y); trail=(1-smooth((pd-.7)/1.0))*.8
    return tuple(c[i]*(1-trail)+(.36,.30,.21)[i]*trail for i in range(3))+(1,)

def build(update=False):
    global old,old_verts,PATH_LEVELS
    assert Path(bpy.data.filepath).name=='Foret_des_lueurs4.blend'
    assert update or bpy.data.collections.get(LABEL) is None, 'Extension already exists; do not duplicate'
    bpy.context.window.scene=bpy.data.scenes['Scene']
    old={}
    for o in bpy.context.scene.objects:
        if o.type=='MESH' and (o.name.startswith('Terrain_') or o.name.startswith('Terrain •')) and '-col' not in o.name:
            p=o.matrix_world@o.data.vertices[0].co
            old[(round((p.x+32)/64),round((p.y+24)/64))]=o
    assert len(old)==9, list(old)
    old_verts={k:[(o.matrix_world@v.co).z for v in o.data.vertices] for k,o in old.items()}
    PATH_LEVELS=[[old_height(61,66),old_height(80,59),old_height(96,58),12,16,9,7,8,8],
                 [old_height(22,99),7,11,12,8,8,12,10,9]]
    parent=bpy.data.collections.get(LABEL)
    if parent is None:
        parent=bpy.data.collections.new(LABEL);bpy.context.scene.collection.children.link(parent)
    mat=bpy.data.materials.get('Extension • roche et sable — couleur de terrain') or bpy.data.materials.new('Extension • roche et sable — couleur de terrain')
    mat.use_nodes=True; nodes=mat.node_tree.nodes
    attr=next((n for n in nodes if n.type=='VERTEX_COLOR'),None) or nodes.new('ShaderNodeVertexColor');attr.layer_name='Biome'
    bsdf=nodes.get('Principled BSDF');bsdf.inputs['Roughness'].default_value=.94
    mat.node_tree.links.new(attr.outputs['Color'],bsdf.inputs['Base Color'])
    records=[]
    for tx,ty,name in TILES:
        c=bpy.data.collections.get(name)
        if c is None:
            c=bpy.data.collections.new(name);parent.children.link(c)
        x0=-32+64*tx;y0=-24+64*ty
        verts=[(x0+64*i/N,y0+64*j/N,height(x0+64*i/N,y0+64*j/N)) for j in range(N+1) for i in range(N+1)]
        faces=[]
        for j in range(N):
            for i in range(N):
                a=j*(N+1)+i;faces.extend([(a,a+1,a+N+2),(a,a+N+2,a+N+1)])
        me=bpy.data.meshes.new('Terrain_'+name);me.from_pydata(verts,[],faces);me.update();me.materials.append(mat)
        for p in me.polygons:p.use_smooth=True
        colors=me.color_attributes.new(name='Biome',type='FLOAT_COLOR',domain='POINT')
        colors.data.foreach_set('color',[a for v in verts for a in color(*v)])
        # Global derivative normals: neighboring tiles share the same edge lighting.
        normals=[]
        for x,y,z in verts:
            normals.append(Vector((height(x-.12,y)-height(x+.12,y),height(x,y-.12)-height(x,y+.12),.24)).normalized())
        me.normals_split_custom_set_from_vertices(normals)
        obj=bpy.data.objects.get('Terrain_'+name+'-col')
        if obj is None:
            obj=bpy.data.objects.new('Terrain_'+name+'-col',me);c.objects.link(obj)
        else:
            previous=obj.data;obj.data=me
            if previous.users==0:bpy.data.meshes.remove(previous)
        for o in bpy.context.selected_objects:o.select_set(False)
        obj.select_set(True);bpy.context.view_layer.objects.active=obj
        target=PROJECT/'assets/environment/world'/('tile_'+name.lower()+'.glb')
        bpy.ops.export_scene.gltf(filepath=str(target),export_format='GLB',use_selection=True,use_active_scene=True,export_animations=False,export_cameras=False,export_lights=False,export_yup=True)
        records.append({'name':name,'tile':[tx,ty],'file':str(target),'vertices':len(verts),'min_height':min(v[2] for v in verts),'max_height':max(v[2] for v in verts)})
        print('EXPORTED',name,flush=True)
    # Preserve an editable overview of the complete extension in the open session.
    for o in bpy.context.selected_objects:o.select_set(False)
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.region_3d.view_location=Vector((60,40,8))
            area.spaces.active.region_3d.view_distance=420
            area.spaces.active.clip_end=1800
    bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
    report={'source':bpy.data.filepath,'tiles':records,'bounds_blender':[-96,-88,224,168],'paths':PATHS,'path_levels':PATH_LEVELS,'total_tiles':20}
    (ROOT/'mountains_desert_manifest.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    print('EXTENSION_COMPLETE',len(records))

build()
