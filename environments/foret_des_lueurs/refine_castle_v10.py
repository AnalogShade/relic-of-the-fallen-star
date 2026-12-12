"""Additive castle refinement in the versioned world file, executed through Blender MCP."""
import bpy, math, random
from mathutils import Vector
from math import sin, cos, pi

scene = bpy.context.scene
assert scene.name == 'Château • Douves et cité'
assert '50 • Château — raffinements' not in bpy.data.collections
random.seed(19)
root = bpy.data.collections.new('50 • Château — raffinements')
scene.collection.children.link(root)
def collection(name):
    c = bpy.data.collections.new(name); root.children.link(c); return c
land = collection('01 • Îlot, berges et douves')
bridge = collection('02 • Pont de la porte sud')
stone = collection('03 • Maçonnerie et couronnements')
village = collection('04 • Colombages, fenêtres et toitures')
decor = collection('05 • Bannières et végétation')
views = collection('06 • Présentation')
def mat(name, color, rough=.7, metal=0):
    m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF'); p.inputs['Base Color'].default_value=(*color,1)
    p.inputs['Roughness'].default_value=rough; p.inputs['Metallic'].default_value=metal
    return m
limestone=mat('Château • Calcaire clair',(.55,.52,.43))
darkstone=mat('Château • Pierre patinée',(.28,.31,.29))
grass=mat('Château • Prairie des berges',(.19,.29,.13))
earth=mat('Château • Terre des berges',(.19,.16,.105))
wood=mat('Château • Chêne sombre',(.12,.065,.031))
plank=mat('Château • Planches du pont',(.31,.19,.085))
iron=mat('Château • Fer forgé',(.07,.095,.10),.38,.7)
gold=mat('Château • Laiton vieilli',(.62,.39,.10),.3,.7)
blue=mat('Château • Bannière bleu pétrole',(.025,.18,.23))
glass=mat('Château • Verre ambré',(.8,.38,.08),.3)
glass.node_tree.nodes.get('Principled BSDF').inputs['Emission Color'].default_value=(.85,.33,.045,1)
glass.node_tree.nodes.get('Principled BSDF').inputs['Emission Strength'].default_value=.3
water=mat('Château • Eau des douves',(.025,.18,.19),.2,.22)
p=water.node_tree.nodes.get('Principled BSDF')
noise=water.node_tree.nodes.new('ShaderNodeTexNoise'); noise.inputs['Scale'].default_value=1.8
bump=water.node_tree.nodes.new('ShaderNodeBump'); bump.inputs['Strength'].default_value=.16; bump.inputs['Distance'].default_value=.1
water.node_tree.links.new(noise.outputs['Fac'],bump.inputs['Height']); water.node_tree.links.new(bump.outputs['Normal'],p.inputs['Normal'])
def mesh(name, verts, faces, material, col):
    d=bpy.data.meshes.new(name); d.from_pydata(verts,[],faces); d.update()
    o=bpy.data.objects.new(name,d); col.objects.link(o); d.materials.append(material); return o
def box(name, loc, dim, material, col, rot=0, bevel=0):
    x,y,z=[v/2 for v in dim]
    o=mesh(name,[(-x,-y,-z),(x,-y,-z),(x,y,-z),(-x,y,-z),(-x,-y,z),(x,-y,z),(x,y,z),(-x,y,z)],[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],material,col)
    o.location=loc; o.rotation_euler.z=rot
    if bevel:
        mod=o.modifiers.new('Arêtes adoucies','BEVEL'); mod.width=bevel; mod.segments=2
    return o
def beam(name,a,b,width,depth,material,col):
    a,b=Vector(a),Vector(b); o=box(name,(a+b)/2,(width,depth,(b-a).length),material,col)
    o.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler(); return o
def ring(name,xy,r,z,h,material,col,n=16):
    verts=[(xy[0]+r*cos(i*2*pi/n),xy[1]+r*sin(i*2*pi/n),zz) for zz in [z-h/2,z+h/2] for i in range(n)]
    faces=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    return mesh(name,verts,faces,material,col)

# Preserve the original square ground in a hidden collection; the new terrain has a real basin.
old=bpy.data.objects['Terrain_Base']
archive=bpy.data.collections.new('00 • Sol carré original — conservé masqué'); scene.collection.children.link(archive)
for c in list(old.users_collection): c.objects.unlink(old)
archive.objects.link(old); archive.hide_render=True; archive.hide_viewport=True
poly=[(-30,-20),(5,-32),(32,-18),(38,12),(18,38),(-18,32),(-32,10)]
center=Vector((2,4))
def outline(scale,z):
    return [tuple(center+(Vector(p)-center)*scale)+(z,) for p in poly]
def ribbon(name,a,b,material):
    n=len(a); return mesh(name,a+b,[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],material,land)
island=outline(1.12,-.055)
mesh('Terre-plein de la cité-col',island,[tuple(range(len(poly)))],grass,land)
ribbon('Escarpe intérieure-col',island,outline(1.16,-3),darkstone)
ribbon('Fond des douves-col',outline(1.16,-3),outline(1.44,-3),earth)
ribbon('Eau • Douves continues',outline(1.135,-1.1),outline(1.52,-1.1),water)
ribbon('Contrescarpe-col',outline(1.44,-3),outline(1.53,-.1),earth)
ribbon('Berge herbeuse-col',outline(1.53,-.1),outline(1.88,-.4),grass)
ribbon('Talus périphérique-col',outline(1.88,-.4),outline(1.96,-3.2),earth)
for scale in [1.12,1.53]:
    pts=outline(scale,-.02)
    for i,a in enumerate(pts):
        b=pts[(i+1)%len(pts)]; a,b=Vector(a),Vector(b); length=(b-a).length
        for j in range(math.ceil(length/1.7)):
            t=(j+.5)/math.ceil(length/1.7); q=a.lerp(b,t)
            # No raised coping across the bridge approach.
            if scale==1.12 and i==0: continue
            box('Douve • Couronnement de pierre',q,(length/math.ceil(length/1.7)-.045,.5,.22),limestone,land,math.atan2(b.y-a.y,b.x-a.x),.035)

# Bridge follows the existing gate axis, with a clear 3.6 m walking surface.
angle=.35; gate=Vector((-12.5,-26,0)); side=Vector((cos(angle),sin(angle),0)); forward=Vector((sin(angle),-cos(angle),0))
def bp(x,t,z): return gate+side*x+forward*t+Vector((0,0,z))
box('Pont • Tablier continu-col',bp(0,13,-.06),(3.65,28,.08),wood,bridge,angle)
for j in range(70):
    t=-1+(j+.5)*.4
    box('Pont • Platelage',bp(0,t,.08),(3.65,.375,.22),plank if j%4 else wood,bridge,angle,.025)
for x in [-1.65,1.65]:
    beam('Pont • Poutre maîtresse',bp(x,-1,-.25),bp(x,27,-.25),.28,.38,wood,bridge)
for t in [5,12,19,25.8]:
    for x in [-1.6,1.6]:
        box('Pont • Pile de maçonnerie-col',bp(x,t,-1.55),(.7,1,3.0),darkstone,bridge,angle,.06)
    beam('Pont • Traverse',bp(-2,t,-.35),bp(2,t,-.35),.3,.35,wood,bridge)
for x in [-2,2]:
    for t in range(2,28,2):
        box('Pont • Poteau',bp(x,t,.65),(.19,.19,1.4),wood,bridge,angle,.025)
        box('Pont • Coiffe',bp(x,t,1.4),(.26,.26,.14),gold,bridge,angle,.025)
    for z in [.65,1.22]: beam('Pont • Main courante',bp(x,1,z),bp(x,27,z),.13,.15,wood,bridge)
    for t in range(2,26,2):
        beam('Pont • Contreventement',bp(x,t,.32),bp(x,t+2,1.15),.09,.09,wood,bridge)
box('Pont • Seuil de pierre-col',bp(0,27.6,-.06),(4.8,1.4,.3),limestone,bridge,angle,.08)

# Cornices, buttresses and masonry courses preserve every original wall and tower.
original=list(scene.objects)
for o in original:
    if o.name.startswith(('Tour_Muraille_','Chateau_Tour_','Chatelet_Bas_Tour_')):
        x,y,z=o.location; r=max(o.dimensions.x,o.dimensions.y)/2; h=o.dimensions.z; base=z-h/2
        for zz,rr,hh in [(base+.35,r+.22,.7),(z,r+.07,.19),(base+h-.2,r+.24,.38)]:
            ring('Tour • Bandeau de calcaire',(x,y),rr,zz,hh,limestone,stone)
        for zz in [base+h*.33,base+h*.67]:
            for i in range(12):
                a=i*2*pi/12; q=(x+(r+.025)*cos(a),y+(r+.025)*sin(a),zz)
                box('Tour • Pierre de parement',q,(.58,.1,.28),limestone,stone,a+pi/2,.025)
    if o.name.startswith('Mur_Segment_') and 'Merlon' not in o.name:
        x,y,z=o.location; length=o.dimensions.x; a=o.rotation_euler.z
        for zz in [.4,4.7]: box('Courtine • Bandeau',(x,y,zz),(length,1.38,.22),limestone,stone,a,.04)
        for t in range(2,int(length)-1,5):
            u=t-length/2; q=(x+u*cos(a)+.72*sin(a),y+u*sin(a)-.72*cos(a),2.05)
            box('Courtine • Contrefort',q,(.7,.7,4.1),darkstone,stone,a,.08)
        for row in range(5):
            for j in range(int(length/2.5)):
                u=-length/2+1.2+j*2.5+(row%2)*.6
                q=(x+u*cos(a)+.615*sin(a),y+u*sin(a)-.615*cos(a),.9+row*.68)
                box('Courtine • Appareil irrégulier',q,(.8,.08,.26),limestone,stone,a,.02)
for z in [13,18.3,23,28.35]:
    for x,y,dx,dy in [(14,9.65,9.1,.24),(14,18.35,9.1,.24),(9.65,14,.24,8.5),(18.35,14,.24,8.5)]:
        box('Donjon • Cordon mouluré',(x,y,z),(dx,dy,.24),limestone,stone,bevel=.05)
for sideidx in range(4):
    a=sideidx*pi/2
    for u in [-3,-1.5,0,1.5,3]:
        q=Vector((14,14,28.1))+Vector((u*cos(a)-4.4*sin(a),u*sin(a)+4.4*cos(a),0))
        box('Donjon • Console sous mâchicoulis',q,(.45,.8,.9),darkstone,stone,a,.08)

# Each house gets timber framing, glazed windows, shutters and individual roof battens.
for o in original:
    if not o.name.endswith('_Etage') or not o.name.startswith('Maison_'): continue
    x,y,z=o.location; w,d,h=o.dimensions; a=o.rotation_euler.z
    def hp(u,v,zz): return Vector((x+u*cos(a)-v*sin(a),y+u*sin(a)+v*cos(a),zz))
    lo=z-h/2; hi=z+h/2
    for v in [-d/2-.04,d/2+.04]:
        for u in [-w/2,0,w/2]: beam('Maison • Poteau de colombage',hp(u,v,lo),hp(u,v,hi),.15,.14,wood,village)
        beam('Maison • Sablière',hp(-w/2,v,hi-.08),hp(w/2,v,hi-.08),.18,.18,wood,village)
        for sign in [-1,1]:
            beam('Maison • Écharpe',hp(sign*w*.45,v,lo+.12),hp(sign*.18,v,hi-.18),.1,.12,wood,village)
        for u in [-w*.24,w*.24]:
            box('Maison • Encadrement',hp(u,v,z),(.72,.13,1.03),wood,village,a,.025)
            vv=v+(.09 if v>0 else -.09)
            box('Maison • Vitrage',hp(u,vv,z),(.56,.05,.83),glass,village,a)
            box('Maison • Meneau',hp(u,vv*1.002,z),(.055,.08,.86),wood,village,a)
            for s in [-1,1]: box('Maison • Volet',hp(u+s*.49,vv,z),(.22,.10,.92),blue,village,a,.02)
    for u in [-w/2-.035,w/2+.035]:
        for v in [-d/2,0,d/2]: beam('Maison • Poteau latéral',hp(u,v,lo),hp(u,v,hi),.14,.15,wood,village)
    roof=bpy.data.objects.get(o.name.replace('_Etage','_Toit'))
    if roof:
        rw,rd,rh=roof.dimensions; bottom=roof.location.z-rh/2
        beam('Maison • Faîtière',hp(0,-rd/2,bottom+rh+.03),hp(0,rd/2,bottom+rh+.03),.15,.16,wood,village)
        for sign in [-1,1]:
            for k in range(1,6):
                u=sign*rw/2*k/6; zz=bottom+rh*(1-k/6)+.035
                beam('Maison • Rang de couverture',hp(u,-rd/2,zz),hp(u,rd/2,zz),.055,.065,darkstone,village)

for x,y,z in [(11,9.5,25.8),(17,9.5,25.8),(-16.3,-29.9,7),(-8.7,-27.2,7)]:
    verts=[(x-.5,y,z),(x+.5,y,z),(x+.48,y-.06,z-2),(x,y-.12,z-2.45),(x-.48,y-.06,z-2)]
    mesh('Bannière • Étendard à pointe',verts,[(0,1,2,3,4)],blue,decor)
    beam('Bannière • Traverse',(x-.65,y,z+.05),(x+.65,y,z+.05),.09,.09,gold,decor)
    # A small four-point star echoes the game's relic.
    star=[(x+(.28 if i%2==0 else .075)*sin(i*pi/4),y-.14,z-.9+(.34 if i%2==0 else .075)*cos(i*pi/4)) for i in range(8)]
    mesh('Bannière • Étoile de la relique',star,[tuple(range(7,-1,-1))],gold,decor)
for i in range(80):
    edge=random.randrange(len(poly)); t=random.random(); a=Vector(poly[edge]); b=Vector(poly[(edge+1)%len(poly)])
    xy=center+(a.lerp(b,t)-center)*random.uniform(1.49,1.52)
    for k in range(3):
        xx,yy=xy.x+random.uniform(-.22,.22),xy.y+random.uniform(-.22,.22)
        beam('Berge • Roseau',(xx,yy,-.7),(xx+.1,yy,.25+random.random()*.6),.045,.045,grass,decor)

# Material swatches in solid mode now match actual materials.
for o in scene.objects:
    if o.type=='MESH':
        for m in o.data.materials:
            if m and m.use_nodes:
                p=next((n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED'),None)
                if p: m.diffuse_color=p.inputs['Base Color'].default_value
camdata=bpy.data.cameras.new('Château • Vue des douves'); cam=bpy.data.objects.new('Château • Vue des douves',camdata); views.objects.link(cam)
cam.location=(-103,-133,102); target=Vector((2,3,8)); cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler(); camdata.type='ORTHO'; camdata.ortho_scale=157
scene.camera=cam
scene.render.engine='CYCLES'; scene.cycles.samples=24
scene.render.resolution_x=1500; scene.render.resolution_y=1200; scene.render.resolution_percentage=100
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        area.spaces.active.shading.type='SOLID'; area.spaces.active.shading.color_type='MATERIAL'
        area.spaces.active.overlay.show_overlays=False
        area.spaces.active.region_3d.view_perspective='CAMERA'
scene['castle_source']='chateau_mcp_gemini_003.blend — preserved'
scene['integration_status']='Refined castle in dedicated scene; map placement and Godot export pending.'
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
result={'scene':scene.name,'added_objects':len(root.all_objects),'total_objects':len(scene.objects),'filepath':bpy.data.filepath}
