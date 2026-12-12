"""Live Blender MCP workflow for the imported Meshy Crystalmaw. No Godot writes."""
import bpy, math, json
from pathlib import Path
from mathutils import Vector, Quaternion
ROOT=Path(__file__).parent
MESH='V3 • Crystalmaw • maillage animé'
RIG='V3 • RIG Crystalmaw'

def build_rig():
    ob=bpy.data.objects[MESH];col=ob.users_collection[0]
    bpy.context.scene.frame_set(1)
    bpy.ops.object.select_all(action='DESELECT')
    data=bpy.data.armatures.new('V3 • squelette anatomique');rig=bpy.data.objects.new(RIG,data);col.objects.link(rig)
    bpy.context.view_layer.objects.active=rig;rig.select_set(True);bpy.ops.object.mode_set(mode='EDIT')
    definitions=[
        ('root',(0,0,0),(0,0,1.5),None,False),
        ('pelvis',(0,-1.0,3.0),(0,-3.0,4.2),'root',True),
        ('spine',(0,-3.0,4.2),(0,-4.5,5.5),'pelvis',True),
        ('chest',(0,-4.5,5.5),(0,-5.8,6.6),'spine',True),
        ('head',(0,-5.8,6.6),(0,-8.8,7.1),'chest',True),
        ('jaw',(0,-7.1,5.9),(0,-10.0,5.3),'head',True),
        ('throat',(0,-8.0,6.2),(0,-9.0,6.2),'head',True),
        ('tail_01',(0,-1.0,3.0),(-.35,4.4,1.6),'pelvis',True),
        ('tail_02',(-.35,4.4,1.6),(-.85,8.2,1.4),'tail_01',True),
        ('tail_03',(-.85,8.2,1.4),(-1.0,12.0,2.5),'tail_02',True),
    ]
    for side,s in [('L',1),('R',-1)]:
        shoulder=(s*2.6,-4.7,6.2);elbow=(s*4.8,-7.1,4.9);wrist=(s*5.0,-9.6,3.7);fingers=(s*5.0,-11.8,3.4)
        hip=(s*1.7,-1.0,2.7)
        knee=(2.5,-.6,1.8) if side=='L' else (-3.0,0,1.9)
        ankle=(2.6,-1.9,.7) if side=='L' else (-3.4,-1.4,.7)
        toe=(2.8,-3.2,.2) if side=='L' else (-3.6,-2.7,.2)
        definitions += [
            ('upper_arm.'+side,shoulder,elbow,'chest',True),
            ('forearm.'+side,elbow,wrist,'upper_arm.'+side,True),
            ('hand.'+side,wrist,fingers,'forearm.'+side,True),
            ('thigh.'+side,hip,knee,'pelvis',True),
            ('shin.'+side,knee,ankle,'thigh.'+side,True),
            ('foot.'+side,ankle,toe,'shin.'+side,True),
            ('CTRL_foot.'+side,ankle,toe,'root',False),
            ('CTRL_knee.'+side,(s*4,-3.5,1.6),(s*4,-3.5,2.3),'root',False),
        ]
    for name,h,t,parent,deform in definitions:
        b=data.edit_bones.new(name);b.head=h;b.tail=t;b.use_deform=deform
        if parent:b.parent=data.edit_bones[parent]
    bpy.ops.object.mode_set(mode='OBJECT')
    rig.show_in_front=True;data.display_type='OCTAHEDRAL'
    bpy.ops.object.select_all(action='DESELECT');ob.select_set(True);rig.select_set(True);bpy.context.view_layer.objects.active=rig
    outcome='heat'
    try:bpy.ops.object.parent_set(type='ARMATURE_AUTO')
    except RuntimeError as e:outcome='fallback: '+str(e)
    # Fill only vertices missed by the heat solver. Use spatially restricted chains.
    segments={n:(Vector(h),Vector(t)) for n,h,t,_,d in definitions if d}
    def candidates(p):
        side='L' if p.x>=0 else 'R'
        if p.y>4:return ['tail_01','tail_02','tail_03']
        if abs(p.x)>3.3 and p.y<-5:return ['upper_arm.'+side,'forearm.'+side,'hand.'+side]
        if abs(p.x)>1.5 and -4.5<p.y<1.8 and p.z<2.2:return ['thigh.'+side,'shin.'+side,'foot.'+side]
        if p.y<-6 and abs(p.x)<3.5:return ['head','jaw','chest']
        return ['pelvis','spine','chest','head','tail_01','upper_arm.'+side,'thigh.'+side]
    def dist(p,a,b):
        t=max(0,min(1,(p-a).dot(b-a)/(b-a).length_squared));return (p-(a+t*(b-a))).length
    filled=0
    for v in ob.data.vertices:
        total=sum(g.weight for g in v.groups)
        if total>.00001:continue
        filled+=1;vals=sorted([(dist(v.co,*segments[n]),n) for n in candidates(v.co)])[:3]
        ws=[1/max(.08,d)**4 for d,n in vals];total=sum(ws)
        for (d,n),w in zip(vals,ws):
            group=ob.vertex_groups.get(n) or ob.vertex_groups.new(name=n);group.add([v.index],w/total,'REPLACE')
    # Crown and eyes are firm; avoid accidental jaw influences over the upper face.
    for v in ob.data.vertices:
        p=v.co
        if p.y<-6.1 and abs(p.x)<2.8 and p.z>7.0:
            for group in ob.vertex_groups:group.remove([v.index])
            ob.vertex_groups['head'].add([v.index],1,'REPLACE')
    # Normalize all deform weights and limit to four influences for a future export.
    bpy.ops.object.select_all(action='DESELECT');ob.select_set(True);bpy.context.view_layer.objects.active=ob
    bpy.ops.object.vertex_group_limit_total(limit=4)
    bpy.ops.object.vertex_group_normalize_all(lock_active=False)
    # Two hind-leg IK controls, with poles calibrated to preserve rest knee positions.
    for side,s in [('L',1),('R',-1)]:
        shin=rig.pose.bones['shin.'+side];ik=shin.constraints.new('IK');ik.name='Patte arrière • appui au sol';ik.target=rig;ik.subtarget='CTRL_foot.'+side;ik.chain_count=2
        ik.pole_target=rig;ik.pole_subtarget='CTRL_knee.'+side
        desired=rig.data.bones['shin.'+side].head_local.copy()
        best=(1e9,0)
        for i in range(73):
            angle=-math.pi+i*math.tau/72;ik.pole_angle=angle;bpy.context.view_layer.update()
            error=(shin.head-desired).length_squared
            if error<best[0]:best=(error,angle)
        ik.pole_angle=best[1]
        foot=rig.pose.bones['foot.'+side];con=foot.constraints.new('COPY_ROTATION');con.name='Pied • orientation appui';con.target=rig;con.subtarget='CTRL_foot.'+side;con.owner_space='POSE';con.target_space='POSE'
    # Display only the controls when desired, with deform bones in their own collection.
    controls=data.collections.new('Contrôles • pieds et racine');deform=data.collections.new('Déformation • anatomie')
    for b in data.bones:
        (deform if b.use_deform else controls).assign(b)
    rig['source_mesh']=MESH;rig['front']='-Y Blender';rig['ground_z']=0.0
    rig['note']='Prototype Blender uniquement. Contrôles des pattes arrière IK, poids normalisés, textures originales conservées.'
    bpy.context.view_layer.update()
    bpy.app.driver_namespace['crystalmaw_v3']={'rig':rig,'mesh':ob}
    return {'rig':rig.name,'bones':len(data.bones),'weighting':outcome,'filled_vertices':filled,'verts':len(ob.data.vertices)}

def animate():
    rig=bpy.data.objects[RIG];ob=bpy.data.objects[MESH];sc=bpy.context.scene;pb=rig.pose.bones
    sc.render.fps=24
    def reset():
        for b in pb:b.rotation_mode='XYZ';b.rotation_euler=(0,0,0);b.location=(0,0,0);b.scale=(1,1,1)
    def rotate(name,axis,angle):
        local=rig.data.bones[name].matrix_local.to_3x3().inverted()@Vector(axis)
        pb[name].rotation_euler=Quaternion(local,angle).to_euler()
    def move(name,xyz):pb[name].location=rig.data.bones[name].matrix_local.to_3x3().inverted()@Vector(xyz)
    def idle(t):
        a=t*math.tau
        move('pelvis',(0,0,.035*math.sin(a)))
        rotate('chest',(1,0,0),.012*math.sin(a));rotate('head',(1,0,0),-.012*math.sin(a))
        rotate('jaw',(1,0,0),-.025+.015*math.sin(a))
        for i in range(1,4):rotate('tail_%02d'%i,(0,0,1),.018*math.sin(a-i*.55))
        for side,s in [('L',1),('R',-1)]:rotate('forearm.'+side,(1,0,0),.02*math.sin(a+s*.25))
    def walk(t,travel=0):
        a=t*math.tau
        move('root',(0,-travel,0));move('pelvis',(.07*math.sin(a),0,.045*math.cos(2*a)))
        rotate('pelvis',(0,0,1),.025*math.sin(a));rotate('chest',(0,1,0),.018*math.sin(a));rotate('head',(0,1,0),-.012*math.sin(a))
        for side,s in [('L',1),('R',-1)]:
            p=(t+(0 if side=='L' else .5))%1
            if p<.65:y=-.585+1.17*p/.65;z=0
            else:
                u=(p-.65)/.35;u=u*u*(3-2*u);y=.585-1.17*u;z=.40*math.sin(math.pi*u)
            move('CTRL_foot.'+side,(0,y,z))
            rotate('upper_arm.'+side,(1,0,0),.055*s*math.sin(a))
            rotate('forearm.'+side,(0,0,1),.03*s*math.sin(a+.5))
            rotate('hand.'+side,(1,0,0),.025*s*math.cos(a))
        for i in range(1,4):rotate('tail_%02d'%i,(0,0,1),.028*math.sin(a-i*.55))
        rotate('jaw',(1,0,0),-.04)
    def emerge(t):
        u=min(1,t/.85);u=u*u*(3-2*u)
        move('root',(0,0,-13*(1-u)))
        rotate('chest',(1,0,0),-.05*math.sin(t*math.pi));rotate('head',(1,0,0),-.09*math.sin(t*math.pi))
        rotate('jaw',(1,0,0),.10*math.sin(t*math.pi))
        for side,s in [('L',1),('R',-1)]:rotate('upper_arm.'+side,(0,1,0),s*.12*math.sin(t*math.pi))
        for i in range(1,4):rotate('tail_%02d'%i,(0,0,1),.06*math.sin(t*math.tau-i*.5))
    def attack(t):
        f=t*108
        e=max(0,min(1,(f-12)/30))*(1-max(0,min(1,(f-62)/34)))
        recoil=max(0,1-abs(f-60)/9)
        rotate('jaw',(1,0,0),-.04+.20*e)
        rotate('head',(1,0,0),-.045*e+.065*recoil)
        rotate('chest',(1,0,0),-.025*e+.035*recoil)
        move('pelvis',(0,.16*recoil,.02*e))
        pb['throat'].scale=(1+.16*e,)*3
        for side,s in [('L',1),('R',-1)]:rotate('forearm.'+side,(0,1,0),s*.06*e)
    def returning(t):
        f=t*288
        if f<60:
            idle(f/96);u=f/60;u=u*u*(3-2*u)
            rotate('root',(0,0,1),math.pi*u)
            # Foot lift while pivoting, rather than sliding both planted feet.
            for side,s in [('L',1),('R',-1)]:move('CTRL_foot.'+side,(0,0,.25*max(0,math.sin(f/60*math.tau+(0 if s==1 else math.pi)))))
        elif f<240:
            walk((f-60)/96,0);rotate('root',(0,0,1),math.pi)
            move('root',(0,(f-60)/24*.45,0))
        else:
            idle(f/96);rotate('root',(0,0,1),math.pi)
            u=(f-240)/48;u=u*u*(3-2*u)
            move('root',(0,3.375,-13*u))
    def demo(t):
        f=t*756
        if f<=120:emerge(f/120)
        elif f<=168:idle((f-120)/96)
        elif f<=276:attack((f-168)/108)
        elif f<=468:walk((f-276)/96,(f-276)/24*.45)
        else:
            returning((f-468)/288)
            # Begin return from the end of the approach, preserve its position.
            root_world=rig.data.bones['root'].matrix_local.to_3x3()@pb['root'].location
            move('root',root_world+Vector((0,-3.6,0)))
    reset();rig.animation_data_create()
    specs=[('V3_01_Idle',97,idle),('V3_02_Emerge',121,emerge),('V3_03_Spit',109,attack),('V3_04_WalkSlow_InPlace',97,lambda t:walk(t)),('V3_05_WalkSlow_Forward',193,lambda t:walk(t*2,t*3.6)),('V3_06_ReturnToLake',289,returning),('V3_07_Demo_Complete',757,demo)]
    tracks={}
    for name,end,fn in specs:
        action=bpy.data.actions.new(name);action.use_fake_user=True;rig.animation_data.action=action
        frames=sorted(set([1,end]+list(range(1,end+1,4))+([57,61,73] if 'Spit' in name else [])))
        for f in frames:
            reset();fn((f-1)/(end-1))
            for b in pb:
                for path in ['rotation_euler','location','scale']:b.keyframe_insert(data_path=path,frame=f,group=b.name)
        slot=rig.animation_data.action_slot
        for layer in action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    for fc in bag.fcurves:
                        for k in fc.keyframe_points:
                            # Sampling keeps the plant phase of each IK foot predictable.
                            k.interpolation='LINEAR'
        track=rig.animation_data.nla_tracks.new();track.name=name;strip=track.strips.new(name,1,action)
        if slot:strip.action_slot=slot
        strip.action_frame_start=1;strip.action_frame_end=end;strip.extrapolation='NOTHING';track.mute=True
        rig.animation_data.action=None;tracks[name]=track
        if 'Spit' in name:
            for label,f in [('Anticipation',13),('Charge / gueule exposée',25),('TIR',57),('Recul',61),('Récupération',85)]:action.pose_markers.new(label).frame=f
    reset();tracks['V3_05_WalkSlow_Forward'].mute=False
    sc.frame_start=1;sc.frame_end=193;sc.frame_set(25)
    rig['clips']='7 pistes NLA : veille, surgissement, tir, marche sur place, marche avec déplacement, retour au lac, démonstration complète.'
    rig['marche_vitesse_m_s']=.45
    rig['instructions']='Une seule piste NLA active à la fois. Marche : 1–193; démo complète : 1–757. Espace pour lire.'
    return {'actions':[s[0] for s in specs],'default':'V3_05_WalkSlow_Forward','frames':[1,193]}

def studio():
    sc=bpy.context.scene;col=bpy.data.collections.new('V3 • STUDIO — hors modèle');sc.collection.children.link(col)
    def link(o):
        for c in list(o.users_collection):c.objects.unlink(o)
        col.objects.link(o)
    def mat(name,color):
        m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True;p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Roughness'].default_value=.85;return m
    ground=mat('V3 • sol de contrôle',(.055,.085,.095))
    bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.12));o=bpy.context.object;o.name='V3 • sol — repère appui pattes';o.data.materials.append(ground);link(o)
    for name,loc,power,color,size in [('Key',(14,-18,22),6200,(.84,.94,1),12),('Fill',(-14,-10,13),3800,(1,.83,.65),10),('Rim',(0,14,19),7500,(.48,.70,1),10)]:
        bpy.ops.object.light_add(type='AREA',location=loc);o=bpy.context.object;link(o);o.name='V3 • lumière '+name;o.data.energy=power;o.data.color=color;o.data.shape='DISK';o.data.size=size;o.rotation_euler=(Vector((0,-1,4))-o.location).to_track_quat('-Z','Y').to_euler()
    bpy.ops.object.camera_add(location=(27,-35,21));cam=bpy.context.object;link(cam);cam.name='V3 • caméra présentation';cam.rotation_euler=(Vector((0,-1,4))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=34;sc.camera=cam
    # Previous studio remains preserved but its lighting is excluded from V3 renders.
    for c in bpy.data.collections:
        if c.name=='03 • STUDIO — hors export':
            c.hide_render=True
            lc=bpy.context.view_layer.layer_collection.children.get(c.name)
            if lc:lc.exclude=True
    sc.render.engine='CYCLES';sc.cycles.samples=32;sc.render.resolution_x=1500;sc.render.resolution_y=1000;sc.render.resolution_percentage=100
    sc.render.image_settings.file_format='PNG';sc.view_settings.view_transform='AgX';sc.render.filepath=str(ROOT/'crystalmaw_v003_apercu.png')
    for a in bpy.context.screen.areas:
        if a.type=='VIEW_3D':
            a.spaces.active.region_3d.view_rotation=cam.rotation_euler.to_quaternion();a.spaces.active.region_3d.view_location=(0,-1,4);a.spaces.active.region_3d.view_distance=35;a.spaces.active.region_3d.view_perspective='PERSP';a.spaces.active.overlay.show_overlays=False;a.spaces.active.shading.type='MATERIAL'
    bpy.ops.object.select_all(action='DESELECT');rig=bpy.data.objects[RIG];rig.select_set(True);bpy.context.view_layer.objects.active=rig
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'monstre_lac_v003.blend'))
    return {'file':bpy.data.filepath,'camera':cam.name}

def validate():
    rig=bpy.data.objects[RIG];ob=bpy.data.objects[MESH];sc=bpy.context.scene
    source=bpy.data.objects['V3 • Crystalmaw • surface texturée']
    tracks=rig.animation_data.nla_tracks
    report={'file':bpy.data.filepath,'vertices':len(ob.data.vertices),'triangles':len(ob.data.polygons),'bones':len(rig.data.bones),'unweighted_vertices':sum(not v.groups for v in ob.data.vertices),'bad_weight_sums':sum(abs(sum(x.weight for x in v.groups)-1)>.001 for v in ob.data.vertices),'max_influences':max(len(v.groups) for v in ob.data.vertices),'uv_preserved':all((a.uv-b.uv).length<1e-7 for a,b in zip(source.data.uv_layers.active.data,ob.data.uv_layers.active.data)),'source_topology_preserved':len(source.data.vertices)==len(ob.data.vertices) and len(source.data.polygons)==len(ob.data.polygons),'images':[],'clips':[]}
    for n in ob.data.materials[0].node_tree.nodes:
        if n.type=='TEX_IMAGE' and n.image:report['images'].append({'name':n.image.name,'size':list(n.image.size),'packed':bool(n.image.packed_file)})
    lengths=[(ob.data.vertices[e.vertices[0]].co-ob.data.vertices[e.vertices[1]].co).length for e in ob.data.edges]
    for t in tracks:t.mute=True
    for t in tracks:
        t.mute=False;end=int(t.strips[0].action_frame_end);samples=[]
        for f in sorted(set([1,end,max(1,end//4),max(1,end//2),max(1,3*end//4)])):
            sc.frame_set(f);bpy.context.view_layer.update();ev=ob.evaluated_get(bpy.context.evaluated_depsgraph_get());me=ev.to_mesh()
            ratios=sorted((me.vertices[e.vertices[0]].co-me.vertices[e.vertices[1]].co).length/max(.001,lengths[i]) for i,e in enumerate(ob.data.edges))
            samples.append({'frame':f,'finite':all(math.isfinite(c) for v in me.vertices for c in v.co),'edge_stretch_p99':round(ratios[int(len(ratios)*.99)],3),'max_edge_stretch':round(ratios[-1],3),'root_world_position':[round(v,4) for v in (rig.matrix_world@rig.pose.bones['root'].matrix).translation]})
            ev.to_mesh_clear()
        report['clips'].append({'name':t.name,'frames':[1,end],'samples':samples});t.mute=True
    tracks['V3_04_WalkSlow_InPlace'].mute=False
    sole={s:[v.index for v in ob.data.vertices if v.co.z<.6 and any(g.weight>.3 and ob.vertex_groups[g.group].name=='foot.'+s for g in v.groups)] for s in ['L','R']}
    report['feet_samples']=[]
    for f in [1,13,25,37,49,61,73,85,97]:
        sc.frame_set(f);bpy.context.view_layer.update();ev=ob.evaluated_get(bpy.context.evaluated_depsgraph_get());me=ev.to_mesh()
        report['feet_samples'].append({'frame':f,'sole_min_z':{s:round(min(me.vertices[i].co.z for i in ids),3) for s,ids in sole.items()},'control_z':{s:round(rig.pose.bones['CTRL_foot.'+s].head.z,3) for s in sole}});ev.to_mesh_clear()
    for t in tracks:t.mute=t.name!='V3_07_Demo_Complete'
    sc.frame_start=1;sc.frame_end=757;sc.frame_step=1;sc.frame_set(145)
    (ROOT/'validation_crystalmaw_v003.json').write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding='utf-8')
    return report

if __name__=='__main__':
    result=build_rig()
