"""Build the legacy Blender cave scene and export its architecture.
The chest and relic here are preview proxies. Their game models are now
exported by environments/grotte1_interieur/echo_chest/build.py.
Run inside the open version 9. Existing forest and entrance meshes are preserved.
Blender coordinates are Z-up; positive Y becomes negative Z in Godot.
"""
import bpy, math, random, pathlib
from mathutils import Vector

ROOT = pathlib.Path(bpy.data.filepath).parents[2]
OUT = ROOT / 'godot/assets/environment/world'
rng = random.Random(914)

def build():
    assert bpy.context.mode == 'OBJECT'
    assert bpy.data.scenes.get('Grotte • Premier Écho') is None, 'Already built; edit existing scene.'
    previous = bpy.context.window.scene
    scene = bpy.data.scenes.new('Grotte • Premier Écho')
    bpy.context.window.scene = scene
    def collection(name):
        c = bpy.data.collections.new(name); scene.collection.children.link(c); return c
    room = collection('Grotte / 01 Roche et chemin')
    chest = collection('Grotte / 02 Coffre ancien')
    lid = collection('Grotte / 03 Couvercle pivot arrière')
    relic = collection('Grotte / 04 Éclat du Premier Écho')
    def mat(name, color, metal=0, emission=0):
        m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
        p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1)
        p.inputs['Metallic'].default_value=metal;p.inputs['Roughness'].default_value=.72
        p.inputs['Emission Color'].default_value=(*color,1);p.inputs['Emission Strength'].default_value=emission
        return m
    stone=[mat('Écho • schiste '+str(i),c) for i,c in enumerate([(.16,.22,.23),(.22,.29,.28),(.28,.34,.31),(.12,.17,.20),(.32,.36,.32)])]
    wood=mat('Écho • bois pétrifié',(.13,.085,.09)); dark=mat('Écho • creux du coffre',(.018,.022,.027))
    gold=mat('Écho • bronze patiné',(.46,.30,.12),.65)
    aqua=mat('Écho • lueur turquoise',(.13,.72,.64),.15,1.8)
    purple=mat('Écho • croûte violette',(.24,.12,.32),.3)
    pearl=mat('Écho • nacre',(.47,.69,.65),.4)
    def mesh(name,verts,faces,m,c):
        data=bpy.data.meshes.new(name);data.from_pydata(verts,[],faces);data.materials.append(m);data.update()
        o=bpy.data.objects.new(name,data);c.objects.link(o);return o
    def relocate(o,c):
        for old in list(o.users_collection):old.objects.unlink(o)
        c.objects.link(o)
    def box(name,p,s,m,c):
        bpy.ops.mesh.primitive_cube_add(size=1,location=p);o=bpy.context.object;o.name=name;o.scale=s
        bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
        o.data.materials.append(m);relocate(o,c);return o
    def rock(name,p,s,m,c,sub=1):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub,radius=1,location=p)
        o=bpy.context.object;o.name=name;o.scale=s;o.rotation_euler=(rng.uniform(-.2,.2),rng.uniform(-.2,.2),rng.uniform(0,6.28))
        o.data.materials.append(m);relocate(o,c);return o
    # Fully enclosed faceted vault; inner faces form the playable space.
    profiles=[(-3,3.0,4.8),(-.5,4.0,5.8),(3,5.0,6.8),(6.5,5.5,7.0),(10,5.0,6.3),(13.5,3.6,5.4)]
    verts=[]; segments=12
    for y,w,h in profiles:
        for i in range(segments+1):
            a=math.pi*i/segments
            verts.append((math.cos(a)*w,y,math.sin(a)*h-.12))
    faces=[]
    for j in range(len(profiles)-1):
        for i in range(segments):
            a=j*(segments+1)+i;b=a+segments+1
            faces.extend([(a,b,a+1),(a+1,b,b+1)])
    shell=mesh('Echo_Voute-col',verts,faces,stone[0],room)
    for m in stone[1:]:shell.data.materials.append(m)
    for f in shell.data.polygons:f.material_index=rng.randrange(len(stone))
    box('Echo_Sol-col',(0,5.2,-.25),(11.6,17.2,.5),stone[1],room)
    box('Echo_Fond-col',(0,13.6,2.9),(8,.6,6.2),stone[0],room)
    for x in [-2.3,2.3]:box('Echo_EntreePilier-col',(x,-3,2.2),(2.5,.8,4.4),stone[0],room)
    box('Echo_EntreeLinteau-col',(0,-3,4.0),(6,.8,1.5),stone[2],room)
    # Shattered strata at the edges keep a broad readable path to the chest.
    for side in [-1,1]:
        for i in range(12):
            y=-1+i*1.18; width=3.6+1.0*math.sin((y+1)/14*math.pi)
            rock('Echo_Strate', (side*width,y,rng.uniform(.25,1.4)),(rng.uniform(.7,1.35),rng.uniform(.8,1.5),rng.uniform(.6,1.8)),rng.choice(stone),room)
        for i in range(11):
            y=rng.uniform(-.4,12); x=side*rng.uniform(2.8,3.3)
            rock('Echo_Galet',(x,y,.08),(rng.uniform(.13,.38),rng.uniform(.18,.43),.13),rng.choice(stone),room)
        for y in [1.5,6.0,10.5]:
            for j in range(4):
                x=side*(3.1+j*.21);z=.18+j*.04
                rock('Echo_Cristal',(x,y+j*.24,z),(.11,.13,.32+j*.07),aqua,room)
    for i in range(18):
        x=rng.uniform(-3.2,3.2);y=rng.uniform(0,12)
        bpy.ops.mesh.primitive_cone_add(vertices=5,radius1=0,radius2=rng.uniform(.14,.35),depth=rng.uniform(.4,1.2),location=(x,y,5.8))
        o=bpy.context.object;o.name='Echo_Stalactite';o.data.materials.append(stone[0]);relocate(o,room)
        for (ya,wa,ha),(yb,wb,hb) in zip(profiles,profiles[1:]):
            if ya<=y<=yb:
                t=(y-ya)/(yb-ya);w=wa+(wb-wa)*t;h=ha+(hb-ha)*t
                o.location.z=h*math.sqrt(max(0,1-(x/w)**2))-o.dimensions.z/2
                break
    # Broken concentric stone rings draw the eye to the unopened chest.
    for rad in [1.6,2.0]:
        for i in range(18):
            a=i*math.tau/18
            if rng.random()<.14:continue
            o=box('Echo_Dalle_rituelle',(math.cos(a)*rad,10.7+math.sin(a)*rad,.035),(.43,.26,.07),stone[2],room);o.rotation_euler.z=a+math.pi/2
    # Chest parts stay independent. Lid coordinates are relative to its rear hinge.
    box('Coffre_Fond',(0,0,.19),(1.65,.95,.22),dark,chest)
    for x in [-.81,.81]:box('Coffre_Flanc',(x,0,.5),(.16,1,.65),wood,chest)
    for y in [-.46,.46]:
        for i in range(7):box('Coffre_Lame',(-.69+i*.23,y,.48),(.218,.14,.65),wood,chest)
        for z in [.25,.72]:box('Coffre_Cerclage',(0,y*1.18,z),(1.82,.075,.09),gold,chest)
    for x in [-.68,.68]:
        for y in [-.4,.4]:box('Coffre_Pied',(x,y,.12),(.23,.23,.24),gold,chest)
    box('Coffre_Serrure',(0,-.56,.59),(.24,.08,.29),gold,chest)
    # Barrel-vault lid extends toward the player (negative Blender Y).
    lv=[]
    for x in [-.89,.89]:
        for i in range(9):
            a=math.pi*i/8;lv.append((x,-.5+.52*math.cos(a),.05+.30*math.sin(a)))
    lf=[tuple(range(8,-1,-1)),tuple(range(9,18))]
    for i in range(8):lf.append((i,i+1,i+10,i+9))
    lf.append((0,9,17,8));mesh('Coffre_Couvercle',lv,lf,wood,lid)
    for x in [-.65,.65]:
        for i in range(8):
            a=(i+.5)*math.pi/8
            o=box('Coffre_Ferrure_couvercle',(x,-.5+.533*math.cos(a),.05+.312*math.sin(a)),(.10,.218,.055),gold,lid);o.rotation_euler.x=a-math.pi/2
    # An ambiguous nacreous fragment, split around a luminous inner seed.
    rock('Relique_Noyau',(0,0,0),(.16,.13,.23),aqua,relic,2)
    for p,s in [((-.15,.015,.13),(.15,.15,.28)),((.12,.035,-.08),(.15,.14,.24)),((.055,.04,.24),(.075,.09,.17))]:
        rock('Relique_Ecorce',p,s,purple,relic,1)
    for p in [(-.15,-.095,.19),(.12,-.09,-.03),(.06,-.08,.29)]:rock('Relique_Nacre',p,(.065,.033,.11),pearl,relic)
    # Export only the relevant collection; hidden preview state cannot leak in.
    paths=[]
    bpy.ops.object.select_all(action='DESELECT')
    for o in room.objects:o.select_set(True)
    bpy.context.view_layer.objects.active=next(iter(room.objects))
    path=OUT/'cave_interior.glb'
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,use_active_scene=True,export_yup=True,export_animations=False)
    paths.append(str(path))
    # Display the movable objects in their intended locations in the editable scene.
    for o in chest.objects:o.location.y+=10.7
    for o in lid.objects:o.location+=Vector((0,11.2,.82))
    for o in relic.objects:o.location+=Vector((0,10.7,.6))
    scene.world=bpy.data.worlds.new('Écho • pénombre');scene.world.color=(.04,.055,.06)
    scene['export_note']='Chest and relic are previews only. See grotte1_interieur/echo_chest/build.py.'
    bpy.data.libraries.write(str(ROOT/'environments/foret_des_lueurs/Grotte_Premier_Echo.blend'),{scene})
    bpy.context.window.scene=previous
    bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
    return {'scene':scene.name,'exports':paths,'objects':len(scene.objects)}

result=build()
