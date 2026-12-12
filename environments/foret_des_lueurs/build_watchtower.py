"""Additive, one-shot construction for Foret_des_lueurs3.blend, via Blender MCP.
Original environment meshes/materials are read only. Refuses duplicate construction.
"""
import bpy, math, random, json
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parent
LABEL = '20 • Ruines de la vigie'
R = random.Random(311)

def collection(name, parent):
    c = bpy.data.collections.new(name)
    parent.children.link(c)
    return c

def mesh(name, verts, faces, col, mats, indices=None):
    m = bpy.data.meshes.new(name)
    m.from_pydata(verts, [], faces)
    m.update()
    for mat in mats: m.materials.append(mat)
    if indices:
        for p, i in zip(m.polygons, indices): p.material_index = i
    o = bpy.data.objects.new(name, m)
    col.objects.link(o)
    return o

def slab(name, x, y, top, width, depth, thick, angle, col, mats):
    # Chamfered irregular outline, broad genuinely flat top; no rounded landing.
    ring = [(-.38,-.5),(.34,-.5),(.5,-.32),(.5,.3),(.33,.5),(-.35,.5),(-.5,.31),(-.5,-.29)]
    ring = [(a*width*R.uniform(.97,1.03), b*depth*R.uniform(.97,1.03)) for a,b in ring]
    v=[]
    for z,s in [(top-thick,.91),(top-.09,1),(top,.88)]:
        for a,b in ring:
            v.append((x+s*(a*math.cos(angle)-b*math.sin(angle)),y+s*(a*math.sin(angle)+b*math.cos(angle)),z))
    f=[tuple(reversed(range(8))),tuple(range(16,24))]
    for k in range(2):
        for i in range(8): f.append((8*k+i,8*k+(i+1)%8,8*(k+1)+(i+1)%8,8*(k+1)+i))
    return mesh(name,v,f,col,mats,[2,1]+[R.randrange(len(mats)) for _ in range(16)])

def block(name, loc, size, angle, col, mat):
    x,y,z=loc; a,b,h=size
    v=[]
    for dz in [-h/2,h/2]:
        for dx,dy in [(-a/2,-b/2),(a/2,-b/2),(a/2,b/2),(-a/2,b/2)]:
            v.append((x+dx*math.cos(angle)-dy*math.sin(angle),y+dx*math.sin(angle)+dy*math.cos(angle),z+dz))
    o=mesh(name,v,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],col,[mat])
    bevel=o.modifiers.new('Arêtes usées','BEVEL'); bevel.width=.045; bevel.segments=1
    return o

def build():
    assert Path(bpy.data.filepath).name=='Foret_des_lueurs3.blend', 'Open the version 3 first'
    assert LABEL not in bpy.data.collections, 'Already built: edit existing assets, do not duplicate'
    scene=bpy.data.scenes['Scene']
    bpy.context.window.scene=scene
    if bpy.context.mode!='OBJECT': bpy.ops.object.mode_set(mode='OBJECT')
    before={o.name for o in bpy.data.objects}
    top=collection(LABEL,scene.collection)
    tower=collection('21 • Tour — maçonnerie et arche',top)
    floors=collection('22 • Tour — fondations et belvédère',top)
    detail=collection('23 • Tour — éboulis et mousse',top)
    path=collection('24 • Ascension — marches en schiste',top)
    marks=collection('25 • Ascension — bornes et paliers',top)
    stones=[bpy.data.materials['Schiste • '+str(i)] for i in range(3)]
    moss=bpy.data.materials['Mousse velours']
    terrain=bpy.data.objects['Terrain_03_Monts_de_schiste']
    bv=BVHTree.FromPolygons([terrain.matrix_world@v.co for v in terrain.data.vertices],[list(p.vertices) for p in terrain.data.polygons])
    def ground(x,y):
        p,_,_,_=bv.ray_cast(Vector((x,y,150)),Vector((0,0,-1)))
        assert p is not None
        return p.z
    cx,cy=64.0,75.0
    base=max(ground(cx+math.cos(i*math.tau/32)*4.1,cy+math.sin(i*math.tau/32)*4.1) for i in range(32))+.3
    # Massive bedrock plinth settles into the existing summit without moving it.
    for i in range(3):
        slab('Vigie_Fondation_%02d'%i,cx,cy,base-i*.48,9-i*.12,8.5-i*.15,1.3,.09*i,floors,stones)
    # Radial courses: complete base and arch, a tall surviving rear wall, broken west flank.
    n=24; ro=3.65; ri=2.94; course=.55
    for row in range(15):
        for i in range(n):
            a=(i+(row%2)*.5)*math.tau/n
            # angle -90 is front; west wall deliberately low and collapsed.
            aa=(a+math.pi)%(math.tau)-math.pi
            limit=14 if math.sin(a)>.1 else 9
            if math.cos(a)<-.55: limit=4+int(2*(math.sin(a)+1))
            limit += (i*7%3)-1
            if row>limit: continue
            if abs(aa+math.pi/2)<.38 and row<7: continue
            # Open arrow slit in surviving eastern wall.
            if abs(aa)<.15 and 6<=row<=9: continue
            half=math.pi/n-.009
            z0=base+row*course+.025; z1=z0+course-.05
            v=[]
            for z in [z0,z1]:
                for rad,t in [(ri,a-half),(ro,a-half),(ro,a+half),(ri,a+half)]:
                    v.append((cx+rad*math.cos(t),cy+rad*math.sin(t),z))
            o=mesh('Vigie_Mur_%02d_%02d'%(row,i),v,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],tower,[stones[R.choices([0,1,2],[5,3,2])[0]]])
            b=o.modifiers.new('Joints érodés','BEVEL');b.width=.035;b.segments=1
    # Clearly legible dressed-stone portal, 2.1m clear opening.
    for side in [-1,1]:
        for j in range(4):
            block('Vigie_Porte_Pied_%s_%s'%(side,j),(cx+side*1.34,cy-3.35,base+.275+j*.55),(.55,1.05,.52),0,tower,stones[1 if j%3 else 0])
    for i in range(11):
        a0=i*math.pi/11+.014;a1=(i+1)*math.pi/11-.014
        v=[]
        for y in [cy-3.91,cy-2.88]:
            for rad,a in [(1.07,a0),(1.64,a0),(1.64,a1),(1.07,a1)]:
                v.append((cx+rad*math.cos(a),y,base+2.2+rad*math.sin(a)))
        mesh('Vigie_Porte_Voussoir_%02d'%i,v,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],tower,[stones[1 if i%3 else 0]])
    # Three buttresses anchor the silhouette, away from the entry.
    for a in [0,.8,2.1]:
        for j in range(6):
            rad=3.75+(5-j)*.055
            block('Vigie_Contrefort', (cx+rad*math.cos(a),cy+rad*math.sin(a),base+.27+j*.55),(1.15,.8,.53),a,tower,stones[j%3])
    for ix in range(-2,3):
        for iy in range(-2,3):
            if math.hypot(ix,iy)>2.5: continue
            slab('Vigie_Dallage',cx+ix*1.02,cy+iy*1.02,base+.12,1.04,1.04,.2,0,floors,stones)
    # A low overlook reached from the courtyard by broad flat steps.
    for j in range(8):
        slab('Vigie_Escalier_%02d'%j,cx-1.5,cy-1.9+j*.44,base+.12+(j+1)*.28,1.65,.68,.5,0,floors,stones)
    slab('Vigie_Belvedere',cx-1.5,cy+1.68,base+2.36,2.5,1.65,.5,0,floors,stones)
    # Surface moss kept to ledge margins and broken wall edges.
    for j in range(28):
        a=R.uniform(0,math.tau); rad=R.uniform(3.5,4.05)
        slab('Vigie_Mousse_Fondation',cx+rad*math.cos(a),cy+rad*math.sin(a),base+.025,R.uniform(.3,.85),R.uniform(.2,.6),.08,a,detail,[moss,moss,moss])
    for j in range(18):
        a=R.uniform(.2,2.8); rad=R.uniform(4.3,6.1)
        x,y=cx+rad*math.cos(a),cy+rad*math.sin(a)
        slab('Vigie_Eboulis_%02d'%j,x,y,ground(x,y)+R.uniform(.25,.65),R.uniform(.45,1.2),R.uniform(.45,.85),.6,R.uniform(0,6),detail,stones)
    # Mountain route avoiding existing trunks and major rocks. Each step's entire
    # footprint is above terrain; adaptive samples cap the vertical transition.
    way=[(49,49),(50,54),(54,59),(57,63),(55,66),(56,69),(59,71),(61,72),(64,71.7)]
    dense=[]
    for a,b in zip(way,way[1:]):
        length=math.dist(a,b); count=math.ceil(length/.28)
        for j in range(count):
            t=j/count;dense.append((a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t,math.atan2(b[1]-a[1],b[0]-a[0])-math.pi/2))
    dense.append((*way[-1],0))
    samples=[]
    for x,y,a in dense:
        footprint=[]
        for dx in [-1.05,0,1.05]:
            for dy in [-.5,0,.5]:
                footprint.append(ground(x+dx*math.cos(a)-dy*math.sin(a),y+dx*math.sin(a)+dy*math.cos(a)))
        z=max(footprint)+.16
        # Ease into raised summit foundation and its doorway.
        distance_to_entry=math.hypot(64-x,71.7-y)
        if distance_to_entry<3:
            z=max(z,base+.12-distance_to_entry)
        if not samples or abs(z-samples[-1][2])>.36 or math.dist((x,y),samples[-1][:2])>.83:
            samples.append((x,y,z,a))
    if math.dist(samples[-1][:2],way[-1])>.12: samples.append((64,71.7,base+.12,0))
    samples=[list(s) for s in samples]
    for i in range(len(samples)-2,-1,-1): samples[i][2]=max(samples[i][2],samples[i+1][2]-.52)
    for i in range(1,len(samples)): samples[i][2]=max(samples[i][2],samples[i-1][2]-.52)
    for i,(x,y,z,a) in enumerate(samples):
        slab('Ascension_Marche_%03d'%i,x,y,z,2.65,1.35,max(.65,z-ground(x,y)+.35),a,path,stones)
        if i%9==4:
            # Edge moss never obscures the usable center of the tread.
            slab('Ascension_Mousse_%03d'%i,x+.95*math.cos(a),y+.95*math.sin(a),z+.02,.32,.52,.05,a,marks,[moss,moss,moss])
    # Widen selected landings, keeping same top height and path continuity.
    for i in range(9,len(samples)-2,16):
        x,y,z,a=samples[i]
        slab('Ascension_Palier_%03d'%i,x,y,z,3.3,1.35,max(.8,z-ground(x,y)+.5),a,marks,stones)
    new=[o for o in bpy.data.objects if o.name not in before]
    # Independent reusable scene sharing just tower meshes with the full world.
    preview=bpy.data.scenes.new('Vigie • Modèle isolé')
    for c in [tower,floors,detail]: preview.collection.children.link(c)
    camdata=bpy.data.cameras.new('Vigie • Présentation')
    camera=bpy.data.objects.new('Vigie • Présentation',camdata)
    preview.collection.objects.link(camera)
    camera.location=(cx+14,cy-20,base+13)
    camera.rotation_euler=(Vector((cx,cy,base+3))-camera.location).to_track_quat('-Z','Y').to_euler()
    camdata.type='ORTHO';camdata.ortho_scale=18
    preview.camera=camera
    preview.render.engine='BLENDER_WORKBENCH'
    preview.render.resolution_x=1100;preview.render.resolution_y=1100;preview.render.resolution_percentage=100
    sh=preview.display.shading;sh.light='STUDIO';sh.color_type='MATERIAL';sh.show_shadows=True;sh.show_cavity=True;sh.cavity_type='BOTH';sh.background_type='WORLD';sh.show_specular_highlight=True
    preview.world=bpy.data.worlds.new('Vigie • Fond ardoise');preview.world.color=(.075,.095,.105)
    preview.view_settings.view_transform='Standard'
    preview.render.image_settings.file_format='PNG';preview.render.filepath=str(ROOT/'vigie_modele.png')
    scene['vigie_position']=[cx,cy,base]
    top['description']='Tour de garde en ruine et ascension en pierres plates. Ajout version 3.'
    report={'blend':bpy.data.filepath,'collection':LABEL,'tower_center':[cx,cy,base],'new_objects':len(new),'faces':sum(len(o.data.polygons) for o in new if o.type=='MESH'),'steps':len(samples),'max_step_rise':max(abs(b[2]-a[2]) for a,b in zip(samples,samples[1:])),'route':samples,'original_objects_preserved':all(n in bpy.data.objects for n in before),'note':'Blender asset only. Game collision/playtest pending export.'}
    (ROOT/'vigie_validation.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    bpy.context.window.scene=preview
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.region_3d.view_perspective='CAMERA'
            area.spaces.active.shading.type='SOLID'
            area.spaces.active.shading.color_type='MATERIAL'
    bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
    return report

if __name__=='__main__':
    result=build()
