"""Run stages through the live Blender MCP connection, never a background scene."""
import bpy, math, random
from mathutils import Vector, Quaternion
from pathlib import Path
ROOT = Path(__file__).parent
random.seed(27)

def material(name, color, metal=0, rough=.6, emission=0):
    m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF'); p.inputs['Base Color'].default_value=(*color,1)
    p.inputs['Metallic'].default_value=metal; p.inputs['Roughness'].default_value=rough
    if emission:
        p.inputs['Emission Color'].default_value=(*color,1); p.inputs['Emission Strength'].default_value=emission
    return m

def mesh(name, vs, fs, mats, bone='spine', indices=None):
    me=bpy.data.meshes.new(name); me.from_pydata(vs,[],fs); me.update()
    ob=bpy.data.objects.new(name,me); G['model'].objects.link(ob)
    for m in mats: me.materials.append(m)
    if indices:
        for p,i in zip(me.polygons,indices): p.material_index=i
    G['parts'].append((ob,bone)); return ob

def ico(name, loc, scale, mat, bone='head', sub=1):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub,radius=1,location=loc)
    ob=bpy.context.object; ob.name=name
    for c in list(ob.users_collection): c.objects.unlink(ob)
    G['model'].objects.link(ob)
    ob.scale=scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    ob.data.materials.append(mat); G['parts'].append((ob,bone)); return ob

def rod(name,a,b,r1,r2,mat,bone='head',n=7):
    a,b=Vector(a),Vector(b); axis=(b-a).normalized()
    u=axis.cross(Vector((0,0,1)))
    if u.length<.01:u=axis.cross(Vector((0,1,0)))
    u.normalize(); v=axis.cross(u).normalized()
    vs=[tuple(p+r*(u*math.cos(i*math.tau/n)+v*math.sin(i*math.tau/n))) for p,r in [(a,r1),(b,r2)] for i in range(n)]
    fs=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    return mesh(name,vs,fs,[mat],bone)

def fin(name,base,tips,mat,bone):
    # A tapered, closed membrane with individual raised rays.
    vs=[]
    for off in [-.09,.09]:vs += [(x,y+off,z) for x,y,z in base+tips]
    n=len(base); k=n*2; fs=[]; ids=[]
    for j in range(n-1):
        for offset,reverse in [(0,False),(k,True)]:
            f=(j+offset,j+1+offset,n+j+1+offset,n+j+offset)
            fs.append(tuple(reversed(f)) if reverse else f); ids.append(j%2)
        fs += [(j,j+k,j+1+k,j+1),(n+j,n+j+1,n+j+1+k,n+j+k)];ids += [1,1]
    fs += [(0,n,n+k,k),(n-1,n-1+k,2*n-1+k,2*n-1)];ids += [1,1]
    ob=mesh(name,vs,fs,[mat,G['m']['fin_dark']],bone,ids)
    for j,(a,b) in enumerate(zip(base,tips)):rod(name+'_ray_%02d'%j,a,b,.13,.025,G['m']['ray'],bone,5)
    return ob

def stage1():
    global G
    if bpy.context.object and bpy.context.object.mode!='OBJECT':bpy.ops.object.mode_set(mode='OBJECT')
    # Preserve the original starter objects; save the work as a separate version.
    for o in list(bpy.context.scene.objects):o.hide_set(True);o.hide_render=True
    G={'parts':[]}
    G['model']=bpy.data.collections.new('01 • LE DEVOREUR DU LAC — modèle')
    bpy.context.scene.collection.children.link(G['model'])
    colors={'back':(.105,.19,.16),'flank':(.28,.39,.28),'belly':(.66,.68,.43),'stripe':(.47,.22,.27),'fin':(.30,.40,.29),'fin_dark':(.12,.23,.21),'ray':(.53,.59,.35),'spot':(.038,.085,.075),'lip':(.39,.44,.27),'mouth':(.055,.012,.035),'flesh':(.30,.055,.13),'tooth':(.87,.85,.58),'socket':(.025,.045,.04),'iris':(.87,.41,.065),'pupil':(.006,.012,.015),'glint':(.8,.98,.87),'crystal':(.27,.07,.46),'glow':(.61,.16,1.0),'core':(1,.30,.075)}
    G['m']={k:material('ML • '+k,v,.18 if k=='crystal' else .03,.35 if k in ['iris','crystal'] else .65,3 if k in ['glow','core'] else 0) for k,v in colors.items()}
    m=G['m']; N=24
    # Mouth faces -X, broad shoulder, deep belly, narrow caudal peduncle.
    rings=[(-11.8,2.45,2.2,7.0),(-10.2,3.3,3.1,7.35),(-8,4.0,4.25,7.4),(-5.5,4.7,5.1,7.0),(-2.5,5.0,5.6,6.7),(0.5,4.6,5.1,6.5),(3.5,3.7,4.0,6.2),(6,2.5,2.8,6.0),(8.5,1.3,1.65,5.9),(10.5,.7,.95,5.8),(11.8,.55,.7,5.8)]
    G['rings']=rings;vs=[]
    for x,ry,rz,z in rings:
        for j in range(N):
            a=j*math.tau/N; vs.append((x,ry*math.sin(a),z+rz*math.cos(a)))
    fs=[];ids=[]
    for i in range(len(rings)-1):
        for j in range(N):
            a=i*N+j;b=i*N+(j+1)%N;c=(i+1)*N+(j+1)%N;d=(i+1)*N+j
            fs += [(a,b,c),(a,c,d)]
            z=math.cos((j+.5)*math.tau/N)
            idx=0 if z>.45 else 2 if z<-.5 else 3 if -.13<z<.22 else 1
            ids += [idx,idx]
    fs.append(tuple(range((len(rings)-1)*N,len(rings)*N)));ids.append(0)
    body=mesh('Truite • corps continu à facettes',vs,fs,[m['back'],m['flank'],m['belly'],m['stripe']],'BODY',ids);G['body']=body
    # Recessed oral cavity, open geometry at the mouth opening.
    vv=[]
    for x,ry,rz,z in [rings[0],(-9.0,1.9,1.7,7),(-7.4,.8,.8,7)]:
        vv += [(x+.06,ry*math.sin(j*math.tau/N),z+rz*math.cos(j*math.tau/N)) for j in range(N)]
    ff=[(i*N+j,(i+1)*N+j,(i+1)*N+(j+1)%N,i*N+(j+1)%N) for i in range(2) for j in range(N)]
    ff.append(tuple(range(2*N,3*N)));mesh('Gueule • cavité profonde',vv,ff,[m['mouth']],'head')
    # Mobile lower jaw, substantial chin rather than a floating lip.
    ico('Mandibule • menton massif',(-10.3,0,4.9),(2.6,2.55,.9),m['belly'],'jaw',2)
    for j in range(N):
        a=j*math.tau/N;b=(j+1)*math.tau/N
        p=(-11.88,2.47*math.sin(a),7+2.22*math.cos(a));q=(-11.88,2.47*math.sin(b),7+2.22*math.cos(b))
        rod('Lèvre_%02d'%j,p,q,.22,.22,m['lip'],'jaw' if math.cos(a)<-.05 else 'head')
    # Very large dorsal sail and forked trout caudal fin.
    fin('Dorsale • voile déchirée',[(-4,0,11.9),(-2.5,0,12.2),(-1,0,12),(.5,0,11.6),(2,0,10.7),(3.4,0,9.9)], [(-3.8,0,15.4),(-2.1,0,17),(-.3,0,15.3),(1.0,0,15.5),(2.7,0,12.6),(3.8,0,10.2)],m['fin'],'dorsal')
    fin('Queue • fourche de truite',[(10.5,0,5.2),(11,0,5.5),(11.5,0,5.8),(11,0,6.1),(10.5,0,6.4)],[(15.9,0,.7),(15.4,0,2.5),(13.1,0,5.8),(15.4,0,9.4),(15.9,0,11.5)],m['fin'],'tail_tip')
    for s,label in [(-1,'L'),(1,'R')]:
        fin('Pectorale '+label,[(-6,s*3.7,6.2),(-5.3,s*4.2,5.8),(-4.5,s*4.3,5.2),(-3.6,s*4.1,4.8)], [(-4.8,s*9.3,4.6),(-3.8,s*9.8,3.8),(-2.6,s*9.1,2.8),(-1.2,s*7.4,2.5)],m['fin'],'fin_'+label)
        fin('Pelvienne '+label,[(1,s*2,2.2),(2,s*2.3,2.4),(3,s*2.3,2.7)],[(2.7,s*5.6,.3),(4.3,s*5.4,.5),(5.1,s*4.5,1.1)],m['fin'],'pelvic_'+label)
    bpy.context.scene.unit_settings.system='METRIC'
    for a in bpy.context.screen.areas:
        if a.type=='VIEW_3D':
            a.spaces.active.shading.type='MATERIAL';a.spaces.active.overlay.show_overlays=False
            a.spaces.active.region_3d.view_rotation=Vector((-1,-1,.45)).to_track_quat('Z','Y')
            a.spaces.active.region_3d.view_distance=43;a.spaces.active.region_3d.view_location=(1,0,7)
    bpy.app.driver_namespace['lake_monster']=G
    return {'stage':1,'parts':len(G['parts'])}

def stage2():
    global G
    G=bpy.app.driver_namespace['lake_monster'];m=G['m']
    # Angular sockets, amber eyes and predator brows; both sides are finished.
    for s,label in [(-1,'L'),(1,'R')]:
        ico('Orbite '+label,(-8.9,s*3.18,9.0),(1.2,.7,1.15),m['socket'],'head',2)
        ico('Iris ambre '+label,(-9.05,s*3.72,9.0),(.70,.25,.72),m['iris'],'head',2)
        ico('Pupille '+label,(-9.15,s*3.94,9.0),(.27,.12,.53),m['pupil'],'head',2)
        ico('Reflet '+label,(-9.38,s*4.02,9.28),(.13,.06,.15),m['glint'],'head',1)
        rod('Arcade menaçante '+label,(-10.3,s*2.9,10.0),(-7.6,s*3.4,9.75),.42,.65,m['back'],'head')
        # Gill cover layered and dark slits.
        for i in range(3):
            x=-6.3+i*.63;y=s*(4.12+i*.13)
            rod('Ouïe '+label+str(i),(x,y,9.4),(x+.7,y+s*.36,5.3),.26,.18,m['socket'],'gill_'+label)
            rod('Opercule '+label+str(i),(x-.25,y+s*.08,9.5),(x+.42,y+s*.49,5.35),.23,.18,m['ray'],'gill_'+label)
    # Irregular interlocking teeth around the open mouth, each anchored to its jaw.
    for j in range(22):
        a=(j+.35)*math.tau/22;co,si=math.cos(a),math.sin(a)
        base=(-12,2.37*si,7+2.13*co)
        length=random.uniform(.65,1.25)
        tip=(-12.22,si*(2.37-length*.65),7+co*(2.13-length))
        rod('Croc_%02d'%j,base,tip,.20,0,m['tooth'],'jaw' if co<-.05 else 'head',6)
    ico('Palais • organe thermique',(-9.3,0,7),(1.0,.92,.92),m['core'],'throat',2)
    # Spots lie directly on the body shell; no scattering outside the silhouette.
    rings=G['rings']
    for i in range(115):
        x=random.uniform(-6.9,9.6)
        for j in range(len(rings)-1):
            if rings[j][0]<=x<=rings[j+1][0]:
                t=(x-rings[j][0])/(rings[j+1][0]-rings[j][0]);r=[rings[j][k]*(1-t)+rings[j+1][k]*t for k in range(1,4)];break
        a=random.uniform(.3,math.pi*2-.3)
        if math.cos(a)<-.65:continue
        # Polygon shell interpolation, matching the 24-sided body.
        u=a/math.tau*24;k=int(u);f=u-k
        y=r[0]*((1-f)*math.sin(k*math.tau/24)+f*math.sin((k+1)*math.tau/24))
        z=r[2]+r[1]*((1-f)*math.cos(k*math.tau/24)+f*math.cos((k+1)*math.tau/24))
        normal=Vector((0,y/(r[0]**2),(z-r[2])/(r[1]**2))).normalized()
        center=Vector((x,y,z))+normal*.035
        tangent=Vector((1,0,0));v=normal.cross(tangent).normalized();rad=random.uniform(.12,.32)
        verts=[tuple(center)]+[tuple(center+tangent*math.cos(q*math.tau/7)*rad*1.3+v*math.sin(q*math.tau/7)*rad) for q in range(7)]
        mesh('Tache_%03d'%i,verts,[(0,q+1,(q+1)%7+1) for q in range(7)],[m['spot']],'BODY')
    # Asymmetric mineral contamination, rooted in shoulder and spine.
    for i,(x,y,z,size) in enumerate([(-5,1.8,11.1,2.8),(-3.3,2.7,11,3.7),(-1.6,2.3,11,2.1),(-5.8,-2.4,10.8,1.7),(1.3,1.4,10.8,2),(3.8,.9,9.7,1.3)]):
        ico('Mutation • socle %02d'%i,(x,y,z),(.9,.85,.6),m['socket'],'spine',1)
        top=(x+.45,y+.45,z+size)
        rod('Fragment céleste %02d'%i,(x,y,z),top,.72,0,m['crystal'],'spine',5)
        rod('Fissure lumineuse %02d'%i,(x-.3,y-.4,z+.35),(top[0]-.1,top[1]-.1,top[2]-.35),.085,.025,m['glow'],'spine',5)
    for s in [-1,1]:
        for i in range(6):
            x=-4+i*1.15;y=s*(4.7-.16*i);z=8.3+.28*math.sin(i)
            rod('Veine de contamination', (x,y,z),(x+.75,y+s*.02,z+.4),.065,.025,m['glow'],'spine',5)
    bpy.app.driver_namespace['lake_monster']=G
    return {'stage':2,'parts':len(G['parts'])}

def stage3():
    global G
    G=bpy.app.driver_namespace['lake_monster'];m=G['m'];sc=bpy.context.scene
    bpy.ops.object.select_all(action='DESELECT')
    arm=bpy.data.armatures.new('ML • squelette');rig=bpy.data.objects.new('RIG • Dévoreur du lac',arm)
    G['model'].objects.link(rig);bpy.context.view_layer.objects.active=rig;rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    definitions=[('root',(0,0,0),(0,0,2),None),('spine',(0,0,6),(-4,0,7),'root'),('head',(-4,0,7),(-10,0,7),'spine'),('jaw',(-8,0,5.7),(-11.8,0,5),'head'),('throat',(-7.5,0,7),(-9.6,0,7),'head'),('tail_base',(0,0,6),(6,0,6),'spine'),('tail_tip',(6,0,6),(12,0,5.8),'tail_base'),('dorsal',(-2,0,11),(-1,0,15),'spine')]
    for s,label in [(-1,'L'),(1,'R')]:
        definitions += [('fin_'+label,(-5,s*3.7,5.5),(-3,s*8,3.7),'spine'),('pelvic_'+label,(1,s*2,2.5),(4,s*5,1),'tail_base'),('gill_'+label,(-6,s*3.8,9),(-5.5,s*4.3,5.5),'head')]
    for name,h,t,parent in definitions:
        b=arm.edit_bones.new(name);b.head=h;b.tail=t
        if parent:b.parent=arm.edit_bones[parent]
    bpy.ops.object.mode_set(mode='OBJECT');rig.show_in_front=True
    # Real armature modifiers and normalized weights, including the caudal gradient.
    for ob,bone in G['parts']:
        mod=ob.modifiers.new('ML • déformation squelette','ARMATURE');mod.object=rig;ob.parent=rig
        if bone=='BODY':
            groups={n:ob.vertex_groups.new(name=n) for n in ['head','spine','tail_base','tail_tip']}
            for v in ob.data.vertices:
                x=(ob.matrix_world@v.co).x
                if x<-5:
                    t=max(0,min(1,(-x-5)/2));weights={'head':t,'spine':1-t}
                elif x<2:
                    t=max(0,min(1,x/2));weights={'spine':1-t,'tail_base':t}
                else:
                    t=max(0,min(1,(x-5)/5));weights={'tail_base':1-t,'tail_tip':t}
                for n,w in weights.items():
                    if w>0:groups[n].add([v.index],w,'REPLACE')
        else:
            group=ob.vertex_groups.new(name=bone);group.add(list(range(len(ob.data.vertices))),1,'REPLACE')
    rig['longueur_modele_m']=27.7;rig['regle_combat']='Carapace: griffes 0; organe exposé: boule de feu seulement. Voir README.'
    rig['orientation']='Avant = -X Blender; hauteur = +Z. Conversion Godot à traiter à l’intégration.'
    rig['projectile_socket']='Muzzle • départ projectile';rig['release_frame']=57
    # A bone-bound socket, no game-side behavior.
    socket=bpy.data.objects.new('Muzzle • départ projectile',None);G['model'].objects.link(socket)
    socket.empty_display_type='ARROWS';socket.empty_display_size=.65;socket.location=(-12.7,0,7)
    socket.parent=rig;con=socket.constraints.new('CHILD_OF');con.target=rig;con.subtarget='head'
    con.inverse_matrix=rig.pose.bones['head'].matrix.inverted()
    # All clips are retained as NLA tracks, one enabled for preview at a time.
    rig.animation_data_create()
    def clip(name,end,frames,pose):
        for b in rig.pose.bones:b.rotation_mode='XYZ';b.rotation_euler=(0,0,0);b.location=(0,0,0);b.scale=(1,1,1)
        act=bpy.data.actions.new(name);act.use_fake_user=True;rig.animation_data.action=act
        for frame in frames:
            for b in rig.pose.bones:b.rotation_euler=(0,0,0);b.location=(0,0,0);b.scale=(1,1,1)
            pose(frame)
            for b in rig.pose.bones:
                b.keyframe_insert(data_path='rotation_euler',frame=frame,group=b.name)
                b.keyframe_insert(data_path='location',frame=frame,group=b.name)
                b.keyframe_insert(data_path='scale',frame=frame,group=b.name)
        slot=rig.animation_data.action_slot
        track=rig.animation_data.nla_tracks.new();track.name=name
        strip=track.strips.new(name,1,act)
        if slot:strip.action_slot=slot
        strip.action_frame_start=1;strip.action_frame_end=end;strip.extrapolation='NOTHING'
        track.mute=True;rig.animation_data.action=None
        return track,act
    pb=rig.pose.bones
    def idle(f):
        t=(f-1)/96*math.tau
        pb['root'].location.z=.15*math.sin(t)
        pb['tail_base'].rotation_euler.x=.06*math.sin(t)
        pb['tail_tip'].rotation_euler.x=.13*math.sin(t-.5)
        pb['jaw'].rotation_euler.x=.035+.025*math.sin(t)
        for side,sign in [('L',1),('R',-1)]:
            pb['fin_'+side].rotation_euler.y=sign*.09*math.sin(t)
            pb['gill_'+side].rotation_euler.y=.06*math.sin(t)
    idle_track,_=clip('ML_01 • Veille à la surface',97,[1,13,25,37,49,61,73,85,97],idle)
    def emerge(f):
        t=(f-1)/95;rise= min(1,t/.7);rise=rise*rise*(3-2*rise)
        pb['root'].location.z=-18*(1-rise)
        pb['spine'].rotation_euler.x=.15*math.sin(t*math.pi)
        pb['jaw'].rotation_euler.x=.25*math.sin(t*math.pi)
        pb['tail_tip'].rotation_euler.x=.20*math.sin(t*math.tau)
        for side,sign in [('L',1),('R',-1)]:pb['fin_'+side].rotation_euler.y=sign*.30*math.sin(t*math.pi)
    clip('ML_02 • Surgissement du lac',96,[1,13,25,37,49,61,73,85,96],emerge)
    def attack(f):
        charge=max(0,min(1,(f-12)/31));recovery=max(0,min(1,(f-62)/34));envelope=charge*(1-recovery)
        recoil=max(0,1-abs(f-60)/8)
        pb['jaw'].rotation_euler.x=.32*envelope
        pb['head'].rotation_euler.z=-.055*envelope+.10*recoil
        pb['spine'].location.y=.55*envelope-1.25*recoil
        pb['throat'].scale=(1+.6*envelope,)*3
        pb['gill_L'].rotation_euler.y=.20*envelope;pb['gill_R'].rotation_euler.y=-.20*envelope
        pb['tail_base'].rotation_euler.x=.08*envelope
        pb['tail_tip'].rotation_euler.x=-.15*envelope
        pb['fin_L'].rotation_euler.y=.22*envelope;pb['fin_R'].rotation_euler.y=-.22*envelope
    attack_track,attack_action=clip('ML_03 • Tir — charge, crachat, recul',108,[1,12,24,36,43,52,56,57,60,64,72,84,96,108],attack)
    for label,fr in [('Anticipation',12),('Point faible exposé',24),('Charge maximale',43),('RELEASE — créer le projectile',57),('Recul',60),('Fin vulnérabilité',72),('Retour veille',108)]:attack_action.pose_markers.new(label).frame=fr
    G['rig']=rig;G['attack_track']=attack_track;G['idle_track']=idle_track
    attack_track.mute=False
    sc.render.fps=24;sc.frame_start=1;sc.frame_end=108
    for label,fr in [('CHARGE',12),('POINT FAIBLE',24),('TIR',57),('RECUL',60),('RECUPERATION',84)]:sc.timeline_markers.new(label,frame=fr)
    # Dedicated, optional projectile preview collection.
    fx=bpy.data.collections.new('02 • APERÇU tir — hors export');sc.collection.children.link(fx)
    projectile=ico('Projectile • noyau aqueux corrompu',(-13,0,7),(.7,.7,.7),m['glow'],'head',2)
    G['parts'].pop()
    for c in list(projectile.users_collection):c.objects.unlink(projectile)
    fx.objects.link(projectile)
    for f,loc,scale in [(1,(-13,0,7),.001),(43,(-13,0,7),.001),(55,(-13,0,7),.6),(56,(-13,0,7),1),(57,(-13,0,7),1),(70,(-27,0,7),1),(77,(-35,0,7),.001),(108,(-35,0,7),.001)]:
        projectile.location=loc;projectile.scale=(scale,)*3
        projectile.keyframe_insert(data_path='location',frame=f);projectile.keyframe_insert(data_path='scale',frame=f)
    # Neutral presentation scene keeps the sculpt readable, with lake-size floor guide.
    stage=bpy.data.collections.new('03 • STUDIO — hors export');sc.collection.children.link(stage)
    def stage_link(ob):
        for c in list(ob.users_collection):c.objects.unlink(ob)
        stage.objects.link(ob)
    floor_mat=material('Studio • ardoise',(.035,.060,.065),0,.9)
    bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-1.1));floor=bpy.context.object;floor.name='Studio • sol';floor.data.materials.append(floor_mat);stage_link(floor)
    for name,loc,energy,color,size in [('Key',(-14,-15,24),5200,(.84,.94,1),13),('Rim',(7,10,21),6800,(.38,.74,.68),11),('Face',(-22,7,12),3000,(1,.66,.36),9)]:
        bpy.ops.object.light_add(type='AREA',location=loc);light=bpy.context.object;stage_link(light);light.name='Studio • '+name;light.data.energy=energy;light.data.color=color;light.data.shape='DISK';light.data.size=size
        light.rotation_euler=(Vector((0,0,7))-light.location).to_track_quat('-Z','Y').to_euler()
    bpy.ops.object.camera_add(location=(-34,-44,25));cam=bpy.context.object;stage_link(cam);cam.name='Caméra • trois quarts';cam.rotation_euler=(Vector((1,0,7.5))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=39;sc.camera=cam
    sc.world.color=(.16,.16,.16)
    sc.render.engine='CYCLES';sc.cycles.samples=24
    sc.render.resolution_x=1500;sc.render.resolution_y=1000;sc.render.resolution_percentage=100
    sc.view_settings.view_transform='AgX'
    sc.frame_set(43)
    bpy.ops.object.select_all(action='DESELECT');rig.select_set(True);bpy.context.view_layer.objects.active=rig
    for a in bpy.context.screen.areas:
        if a.type=='VIEW_3D':
            a.spaces.active.region_3d.view_rotation=cam.rotation_euler.to_quaternion();a.spaces.active.region_3d.view_location=(1,0,7.5);a.spaces.active.region_3d.view_distance=45
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'monstre_lac_v001.blend'))
    return {'stage':3,'bones':len(arm.bones),'parts':len(G['parts']),'actions':[t.name for t in rig.animation_data.nla_tracks],'file':bpy.data.filepath}

if __name__=='__main__':
    result=stage1()
