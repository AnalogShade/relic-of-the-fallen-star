"""Run in the active Foret_des_lueurs2.blend via Blender MCP only.
Editable collections remain separate from temporary batched GLB exports.
"""
import bpy, pathlib, math, random
from mathutils import Vector
BASE = 11.717393487889662
ROOT = pathlib.Path(bpy.data.filepath).parents[2]
ns = {}
exec(compile((ROOT/'environments/foret_des_lueurs/expand_world.py').read_text(encoding='utf-8'), 'expand_world.py', 'exec'), ns)
col, box, beam, mesh, material, merged = [ns[k] for k in ['col','box','beam','mesh','material','merged']]

def build():
    assert pathlib.Path(bpy.data.filepath).name == 'Foret_des_lueurs2.blend'
    shell = bpy.data.collections['04_Bois_du_foyer / 09 Cabane du premier foyer']
    assert not shell.get('interior_complete'), 'Interior already built; refine existing objects instead.'
    interior = col('10 • Intérieur — sol et charpente', shell)
    hearth = col('11 • Foyer — pierres et bûches', shell)
    furniture = col('12 • Mobilier — coin chaleureux', shell)
    door = col('13 • Porte — battant mobile', shell)
    preview = col('14 • Éclairage — aperçu Blender', shell)
    wood = bpy.data.materials['Cabane • bois ancien']
    heart = bpy.data.materials['Bois de cœur']
    plaster = bpy.data.materials['Cabane • torchis chaud']
    stones = [material('Foyer • grès '+str(i), c) for i,c in enumerate([(.30,.27,.22),(.39,.35,.29),(.45,.40,.33),(.34,.32,.28)])]
    black = material('Foyer • suie',(.027,.020,.016))
    iron = material('Cabane • fer forgé',(.07,.075,.065))
    fabric = material('Fauteuil • laine vert mousse',(.16,.26,.15))
    trim = material('Tissage • or ancien',(.53,.34,.12))
    rug = material('Tapis • terre de Sienne',(.34,.105,.055))
    boards = [material('Plancher • chêne '+str(i),c) for i,c in enumerate([(.30,.18,.085),(.35,.215,.105),(.39,.25,.13),(.32,.20,.10)])]
    def b(name,p,s,m,c=interior,a=0): return box(name,(-56+p[0],1+p[1],BASE+p[2]),s,m,c,a)
    def line(name,a,bp,r,m,c=interior): return beam(name,(-56+a[0],1+a[1],BASE+a[2]),(-56+bp[0],1+bp[1],BASE+bp[2]),r,m,c)
    # Hollow the original solid shell and free the entire doorway.
    for o in list(shell.objects):
        remove = o.name in ['Cabin_Torchis','Cabin_Porte_cadre']
        remove |= o.name.startswith('Cabin_Colombage') and o.location.y < 0 and abs(o.location.x+56)<.1
        remove |= o.name.startswith('Cabin_Linteau') and o.location.y < 0 and o.location.z < BASE+3
        remove |= o.name.startswith('Cabin_Cheminee_pierre') and o.location.z < BASE+2.8
        if remove: bpy.data.objects.remove(o,do_unlink=True)
        elif o.name.startswith(('Cabin_Porte_planche','Cabin_Porte_ferrure','Cabin_Poignee')):
            shell.objects.unlink(o);door.objects.link(o)
            # Reuse the existing door, stretch to fit the taller usable opening.
            for v in o.data.vertices: v.co.z *= 1.16
            o.location.z = BASE+.56+(o.location.z-BASE-.48)*1.16
    for x0,x1 in [(-3,-1.4),(.3,3)]:
        b('Cabin_Mur_facade',((x0+x1)/2,-2.38,2.02),(x1-x0,.24,3.06),plaster,shell)
        for z in [.65,2.5]: b('Cabin_Linteau_ouverture',((x0+x1)/2,-2.57,z),(x1-x0,.18,.18),wood,shell)
    b('Cabin_Mur_au_dessus_porte',(-.55,-2.38,3.32),(1.7,.24,.46),plaster,shell)
    for x in [-2.88,2.88]: b('Cabin_Mur_lateral',(x,0,2.02),(.24,4.76,3.06),plaster,shell)
    b('Cabin_Mur_arriere',(0,2.38,2.02),(6,.24,3.06),plaster,shell)
    for x in [-1.35,.25]: b('Cabin_Jambage_porte',(x,-2.52,1.81),(.10,.36,2.60),wood,shell)
    b('Cabin_Linteau_porte',(-.55,-2.52,3.04),(1.7,.36,.14),wood,shell)
    # Plank floor, exposed posts and roof timbers.
    rng=random.Random(23)
    for i in range(16):
        for j in range(3):
            b('Interior_Lame_de_chene',(-2.66+i*.355,-1.55+j*1.55,.505),(.35,1.545,.03),rng.choice(boards))
    for x in [-2.73,2.73]:
        b('Interior_Plinthe',(x,0,.68),(.10,4.5,.26),wood)
        for y in [-2.2,0,2.2]:line('Interior_Poteau',(x,y,.53),(x,y,3.52),.16,wood)
    b('Interior_Plinthe_arriere',(0,2.22,.68),(5.5,.10,.26),wood)
    for y in [-1.8,.2,2.0]:
        line('Interior_Poutre_traversiere',(-2.82,y,3.46),(2.82,y,3.46),.19,wood)
        for s in [-1,1]:line('Interior_Chevron',(s*2.82,y,3.55),(0,y,5.64),.17,heart)
    # Matching interior window frames and warm amber panes.
    amber=bpy.data.materials['Cabane • verre ambré']
    for x in [-2,1.7]:
        b('Interior_Fenetre_bois',(x,-2.235,2.05),(1.1,.075,1.15),wood)
        b('Interior_Fenetre_ambre',(x,-2.185,2.05),(.88,.03,.93),amber)
        b('Interior_Fenetre_croix',(x,-2.16,2.05),(.05,.025,.94),wood)
        b('Interior_Fenetre_croix',(x,-2.16,2.05),(.91,.025,.05),wood)
        b('Interior_Appui',(x,-2.08,1.48),(1.18,.32,.1),heart)
    # Fireplace aligns with the existing chimney. Open mouth, stone arch, hood.
    b('Hearth_Dalle',(1.93,.92,.60),(1.82,1.75,.16),stones[1],hearth)
    b('Hearth_Fond_noir',(2.10,1.68,1.34),(1.33,.14,1.36),black,hearth)
    b('Hearth_Atre',(2.10,1.15,.72),(1.30,1.00,.08),black,hearth)
    for x in [1.38,2.72]:
        for row in range(4):
            b('Hearth_Pierre_pilier',(x,1.13,.83+row*.29),(.31,1.15,.275),stones[(row+int(x*3))%4],hearth, rng.uniform(-.025,.025))
    # Voussoirs in the X/Z plane, six-sided wedges.
    for i in range(9):
        a=i*math.pi/9+.008;bb=(i+1)*math.pi/9-.008
        v=[]
        for y in [.54,1.65]:
            for r,t in [(.52,a),(.82,a),(.82,bb),(.52,bb)]:
                v.append((-56+2.05+r*math.cos(t),1+y,BASE+1.57+r*math.sin(t)))
        mesh('Hearth_Voussoir',v,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],[stones[i%4]],hearth)
    b('Hearth_Manteau',(2.04,1.08,2.49),(1.81,1.35,.20),stones[2],hearth)
    # Tapered plaster hood meeting masonry flue.
    v=[]
    for z,w,d in [(2.59,1.64,1.20),(3.48,1.02,.90)]:
        for xx,yy in [(-1,-1),(1,-1),(1,1),(-1,1)]:v.append((-56+2.1+xx*w/2,2.22+yy*d/2,BASE+z))
    mesh('Hearth_Hotte',v,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],[plaster],hearth)
    for i in range(4):
        line('Hearth_Buche',(1.62+i*.22,.83,.82),(1.78+i*.22,1.47,.87),.16,wood,hearth)
    for x in [1.57,2.56]:
        line('Hearth_Chenet',(x,.70,.76),(x,.70,1.03),.055,iron,hearth)
    # High-backed carved oak armchair, turned toward the fire.
    chair_origin=Vector((-1.35,.50,0)); angle=1.95
    def chair(name,p,s,m):
        q=Vector((p[0]*math.cos(angle)-p[1]*math.sin(angle),p[0]*math.sin(angle)+p[1]*math.cos(angle),p[2]))+chair_origin
        return b(name,q,s,m,furniture,angle)
    for x in [-.48,.48]:
        for y in [-.38,.38]:chair('Chair_Pied',(x,y,.80),(.14,.14,.57),wood)
        chair('Chair_Montant',(x,.40,1.57),(.13,.14,1.36),heart)
        chair('Chair_Accoudoir',(x,0,1.37),(.18,1.02,.13),heart)
        chair('Chair_Support_bras',(x,-.36,1.13),(.1,.1,.5),wood)
    chair('Chair_Assise_bois',(0,0,1.04),(1.10,.95,.15),heart)
    chair('Chair_Coussin_assise',(0,-.02,1.16),(.88,.79,.18),fabric)
    chair('Chair_Dossier_bois',(0,.41,1.69),(1.02,.15,1.10),heart)
    chair('Chair_Coussin_dossier',(0,.30,1.68),(.80,.12,.88),fabric)
    chair('Chair_Couronne',(0,.40,2.25),(1.12,.21,.13),heart)
    for x in [-.30,0,.30]:chair('Chair_Broderie',(x,.229,1.72),(.027,.013,.55),trim)
    # Woven rug with border and geometric star/diamond motif.
    b('Interior_Tapis',(.15,.25,.537),(2.1,2.15,.018),rug,furniture)
    for x in [-.84,1.14]:b('Interior_Tapis_bord',(x,.25,.55),(.075,2.08,.009),trim,furniture)
    for y in [-.75,1.25]:b('Interior_Tapis_bord',(.15,y,.55),(2.02,.075,.009),trim,furniture)
    for a in [-math.pi/4,math.pi/4]:b('Interior_Tapis_motif',(.15,.25,.552),(.72,.72,.009),fabric if a<0 else trim,furniture,a)
    # Small side table, ceramic mug, books, storage chest along left rear wall.
    for x in [-.37,.17]:
        for y in [1.48,2.02]:b('Table_Pied',(x,y,.81),(.09,.09,.57),wood,furniture)
    b('Table_Plateau',(-.1,1.75,1.12),(.80,.80,.12),heart,furniture)
    for i in range(3):
        cover=material('Livre • couverture '+str(i),[(.23,.11,.065),(.13,.23,.19),(.35,.23,.10)][i])
        b('Table_Livre',(-.17,1.78,1.21+i*.075),(.35,.26,.065),cover,furniture,.12-i*.16)
    b('Chest_Coffre',(-2.13,1.75,.90),(1.04,.78,.74),heart,furniture)
    b('Chest_Couvercle',(-2.13,1.75,1.32),(1.10,.84,.16),boards[1],furniture)
    for x in [-2.48,-1.78]:b('Chest_Ferrure',(x,1.75,1.414),(.055,.82,.018),iron,furniture)
    b('Chest_Serrure',(-2.13,1.345,1.21),(.12,.025,.17),iron,furniture)
    # Mantel candles; flames are animated in Godot.
    wax=material('Bougie • cire miel',(.72,.49,.23))
    for x,z in [(1.50,2.76),(2.59,2.83)]:
        b('Hearth_Bougeoir',(x,.82,2.61),(.16,.16,.045),iron,hearth)
        b('Hearth_Bougie',(x,.82,z),(.09,.09,(z-2.63)*2),wax,hearth)
    ld=bpy.data.lights.new('Foyer • lumière chaude','POINT');ld.energy=190;ld.color=(1,.40,.10);ld.shadow_soft_size=.4
    lo=bpy.data.objects.new(ld.name,ld);preview.objects.link(lo);lo.location=(-53.95,1.85,BASE+1.12)
    ld=bpy.data.lights.new('Intérieur • rebond doux','AREA');ld.energy=100;ld.color=(1,.73,.43);ld.shape='DISK';ld.size=3
    lo=bpy.data.objects.new(ld.name,ld);preview.objects.link(lo);lo.location=(-56,1,BASE+3.2)
    camera_data=bpy.data.cameras.new('Vue intérieur');camera=bpy.data.objects.new('Vue intérieur',camera_data);preview.objects.link(camera)
    camera.location=(-57.75,-.85,BASE+2.1);target=Vector((-54.95,2.0,BASE+1.65));camera.rotation_euler=(target-camera.location).to_track_quat('-Z','Y').to_euler();camera_data.lens=23
    bpy.context.scene.camera=camera
    shell['interior_complete']=True
    bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
    return {'source':bpy.data.filepath,'interior_objects':sum(len(c.objects) for c in [interior,hearth,furniture]),'door_objects':len(door.objects)}

def export_details():
    assert pathlib.Path(bpy.data.filepath).name == 'Foret_des_lueurs2.blend'
    temp=col('99 • Export intérieur temporaire')
    selected=list(bpy.context.selected_objects)
    outputs=[]
    try:
        groups=[('cabin_interior.glb','Interior-col',['10 • Intérieur — sol et charpente','11 • Foyer — pierres et bûches','12 • Mobilier — coin chaleureux'],Vector()),
                ('cabin_door.glb','DoorWood',['13 • Porte — battant mobile'],Vector((-57.25,-1.78,BASE+.54)))]
        for filename,name,collections,origin in groups:
            src=[o for n in collections for o in bpy.data.collections[n].objects if o.type=='MESH']
            o=merged(name,src,temp,origin)
            for obj in bpy.context.selected_objects:obj.select_set(False)
            o.select_set(True);bpy.context.view_layer.objects.active=o
            dest=ROOT/'godot/assets/environment/world'/filename
            bpy.ops.export_scene.gltf(filepath=str(dest),export_format='GLB',use_selection=True,export_animations=False,export_cameras=False,export_lights=False,export_yup=True)
            outputs.append({'file':str(dest),'bytes':dest.stat().st_size})
            me=o.data;bpy.data.objects.remove(o,do_unlink=True);bpy.data.meshes.remove(me)
    finally:
        bpy.data.collections.remove(temp)
        for o in selected:o.select_set(True)
    return {'exports':outputs}

def export_shell():
    assert pathlib.Path(bpy.data.filepath).name == 'Foret_des_lueurs2.blend'
    temp=col('99 • Enveloppe temporaire')
    src=list(bpy.data.collections['Cabane isolée • enveloppe'].objects)
    o=merged('CabinShell-col',src,temp)
    selected=list(bpy.context.selected_objects)
    for obj in selected:obj.select_set(False)
    o.select_set(True);bpy.context.view_layer.objects.active=o
    dest=ROOT/'godot/assets/environment/world/cabin_shell.glb'
    try:
        bpy.ops.export_scene.gltf(filepath=str(dest),export_format='GLB',use_selection=True,export_animations=False,export_cameras=False,export_lights=False)
    finally:
        me=o.data;bpy.data.objects.remove(o,do_unlink=True);bpy.data.meshes.remove(me);bpy.data.collections.remove(temp)
        for obj in selected:obj.select_set(True)
    return {'shell':str(dest),'bytes':dest.stat().st_size}
