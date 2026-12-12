"""Blender 5.1 preparation and visual checks for Maelor_004 (no Godot export)."""
import bpy, math, json, pathlib, collections
from mathutils import Vector, Quaternion, Matrix

BASE = pathlib.Path(__file__).parent
OUT = BASE / 'validation_v4'

def curves(action):
    return [f for l in action.layers for s in l.strips for b in s.channelbags for f in b.fcurves]

def capture(name, angle=0, distance=2.15, center=(0,0,-.02), elevation=0):
    scene=bpy.context.scene
    area=next(a for a in bpy.context.screen.areas if a.type=='VIEW_3D')
    space=area.spaces.active
    space.overlay.show_overlays=False
    space.region_3d.view_perspective='ORTHO'
    space.region_3d.view_rotation=Quaternion((0,0,1), math.radians(angle)) @ Quaternion((1,0,0),math.radians(90-elevation))
    space.region_3d.view_location=center
    space.region_3d.view_distance=distance
    space.shading.type='SOLID'
    space.shading.light='STUDIO'
    space.shading.color_type='TEXTURE'
    scene.render.resolution_x=1000;scene.render.resolution_y=1000;scene.render.resolution_percentage=100
    scene.render.filepath=str(OUT/(name+'.png'))
    bpy.context.view_layer.update()
    with bpy.context.temp_override(area=area,region=next(r for r in area.regions if r.type=='WINDOW')):
        bpy.ops.render.opengl(write_still=True,view_context=True)

def neutral():
    rig=bpy.data.objects['Armature_Maelor']
    rig.animation_data.action=None
    for t in rig.animation_data.nla_tracks:t.mute=True
    for p in rig.pose.bones:p.matrix_basis=Matrix.Identity(4)
    bpy.context.view_layer.update()

def optimize():
    assert pathlib.Path(bpy.data.filepath).name=='Maelor_004.blend'
    if bpy.context.object and bpy.context.object.mode!='OBJECT':bpy.ops.object.mode_set(mode='OBJECT')
    result={}
    for name,ratio in [('Maelor',.04),('Baton',.04)]:
        o=bpy.data.objects[name]
        before=len(o.data.polygons)
        bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
        mod=o.modifiers.new('Optimisation silhouette','DECIMATE');mod.ratio=ratio;mod.use_collapse_triangulate=True
        bpy.ops.object.modifier_move_to_index(modifier=mod.name,index=0)
        bpy.ops.object.modifier_apply(modifier=mod.name)
        result[name]={'before':before,'after':len(o.data.polygons),'vertices':len(o.data.vertices)}
    (OUT/'optimization.json').write_text(json.dumps(result,indent=2))
    print(json.dumps(result))

def smoothstep(a,b,x):
    t=max(0.,min(1.,(x-a)/(b-a)))
    return t*t*(3-2*t)

def setup_rig():
    neutral()
    rig=bpy.data.objects['Armature_Maelor'];mesh=bpy.data.objects['Maelor']
    bpy.ops.object.select_all(action='DESELECT');rig.select_set(True);bpy.context.view_layer.objects.active=rig
    bpy.ops.object.mode_set(mode='EDIT')
    eb=rig.data.edit_bones
    root=eb.new('Root');root.head=(0,0,-.95211);root.tail=(0,0,-.75211);root.use_deform=False
    eb['Hips'].parent=root
    for name,x,y in [('CoatFront.L',.17,-.21),('CoatFront.R',-.14,-.21),('CoatBack',0,.15)]:
        b=eb.new(name);b.head=(x,y,-.04);b.tail=(x,y,-.60);b.parent=eb['Hips']
    bpy.ops.object.mode_set(mode='OBJECT')
    for name in ['CoatFront.L','CoatFront.R','CoatBack']:mesh.vertex_groups.new(name=name)
    original=[{mesh.vertex_groups[g.group].name:g.weight for g in v.groups} for v in mesh.data.vertices]
    (OUT/'weights_before.json').write_text(json.dumps(original))
    repair_weights(original)

def repair_weights(original=None):
    mesh=bpy.data.objects['Maelor']
    if original is None:original=json.loads((OUT/'weights_before.json').read_text())
    # Classify trousers by mesh connectivity, not a centre plane: this asymmetric
    # character's right trouser leg crosses x=0 and must stay wholly on its side.
    remaining={v.index for v in mesh.data.vertices if v.co.z<-.45}
    adj=collections.defaultdict(list)
    for e in mesh.data.edges:
        i,j=e.vertices
        if i in remaining and j in remaining:adj[i].append(j);adj[j].append(i)
    leg_owner={}
    while remaining:
        i=remaining.pop();component=[i];stack=[i]
        while stack:
            for j in adj[stack.pop()]:
                if j in remaining:remaining.remove(j);stack.append(j);component.append(j)
        if min(mesh.data.vertices[i].co.z for i in component)<-.9:
            side='Left' if sum(mesh.data.vertices[i].co.x for i in component)/len(component)>.08 else 'Right'
            leg_owner.update({i:side for i in component})
    for v,old in zip(mesh.data.vertices,original):
        x,y,z=v.co
        w=old.copy()
        if z<-.1:
            # Disallow an opposite leg pulling across the trousers. Keep the central pelvis blended.
            side='Left' if x>.035 else 'Right';other='Right' if side=='Left' else 'Left'
            sidefactor=smoothstep(.001,.012 if z<-.4 else .08,abs(x-.035))
            for suffix in ['UpLeg','Leg','Foot','ToeBase']:
                wrong=other+suffix;right=side+suffix
                move=w.get(wrong,0)*sidefactor
                w[wrong]=w.get(wrong,0)-move;w[right]=w.get(right,0)+move
            # Lower coat panels must not inherit unrelated hands, arms or knee bending.
            coat=max(smoothstep(-.25,-.32,y),smoothstep(.10,.19,y),smoothstep(.27,.40,abs(x-.035)))
            coat*=smoothstep(-.05,-.22,z)*(1-smoothstep(-.60,-.69,z))
            panel='CoatBack' if y>.06 else ('CoatFront.L' if x>.035 else 'CoatFront.R')
            if coat>.001:
                w={n:value*(1-coat) for n,value in w.items()};w[panel]=coat
            if z<-.42:
                forbidden=[n for n in w if any(t in n for t in ['Arm','Hand','Shoulder','Head','neck','Spine'])]
                transfer=sum(w.pop(n) for n in forbidden);w[side+'UpLeg']=w.get(side+'UpLeg',0)+transfer
        # Rigid pack on the back, away from the sleeve and neck.
        backpack=smoothstep(.17,.27,y)*smoothstep(-.07,.05,z)*(1-smoothstep(.38,.5,z))
        if backpack>.001:
            w={n:value*(1-backpack) for n,value in w.items()};w['Spine01']=w.get('Spine01',0)+backpack
        if v.index in leg_owner:
            side=leg_owner[v.index]
            own={side+s:old.get('Left'+s,0)+old.get('Right'+s,0) for s in ['UpLeg','Leg','Foot','ToeBase']}
            total=sum(own.values())
            if total>0:own={n:value/total for n,value in own.items()}
            strength=smoothstep(-.45,-.51,z)
            w={n:value*(1-strength) for n,value in w.items()}
            for n,value in own.items():w[n]=w.get(n,0)+strength*value
        top=sorted(((n,value) for n,value in w.items() if value>.0001),key=lambda a:a[1],reverse=True)[:4]
        total=sum(value for n,value in top)
        for g in list(v.groups):mesh.vertex_groups[g.group].remove([v.index])
        for n,value in top:mesh.vertex_groups[n].add([v.index],value/total,'REPLACE')
    bpy.context.view_layer.update()

def stress_pose():
    neutral();rig=bpy.data.objects['Armature_Maelor']
    for n,deg in [('LeftUpLeg',-24),('LeftLeg',8),('LeftFoot',14),('RightUpLeg',20),('RightLeg',16),('RightFoot',-12)]:
        p=rig.pose.bones[n];p.rotation_mode='XYZ';p.rotation_euler.x=math.radians(deg)
    bpy.context.view_layer.update()

def setup_grip():
    neutral();rig=bpy.data.objects['Armature_Maelor'];mesh=bpy.data.objects['Maelor'];staff=bpy.data.objects['Baton']
    bpy.context.view_layer.objects.active=rig;rig.select_set(True)
    specs={
        'Index':((-.462,-.333,-.027),(-.480,-.341,-.072),(-.490,-.350,-.120)),
        'Middle':((-.459,-.354,-.026),(-.478,-.365,-.074),(-.480,-.378,-.120)),
        'Ring':((-.454,-.376,-.021),(-.471,-.388,-.067),(-.471,-.398,-.108)),
        'Pinky':((-.446,-.394,-.014),(-.458,-.407,-.052),(-.457,-.413,-.083)),
        'Thumb':((-.415,-.306,.009),(-.408,-.331,-.022),(-.420,-.348,-.058))}
    bpy.ops.object.mode_set(mode='EDIT');eb=rig.data.edit_bones
    for digit,(a,b,c) in specs.items():
        n='Right'+digit+'1';p=eb.new(n);p.head=a;p.tail=b;p.parent=eb['RightHand']
        p=eb.new('Right'+digit+'2');p.head=b;p.tail=c;p.parent=eb[n];p.use_connect=True
    b=eb.new('Staff');b.head=(-.43,-.205,-.04);b.tail=(-.43,-.205,.16);b.parent=eb['Root']
    bpy.ops.object.mode_set(mode='OBJECT')
    for digit in specs:
        for k in [1,2]:mesh.vertex_groups.new(name='Right'+digit+str(k))
    for v in mesh.data.vertices:
        x,y,z=v.co
        if not (x<-.38 and y<-.28 and -.15<z<.04):continue
        # Restrict reassignment to the hand, away from adjacent cape and bottles.
        old={mesh.vertex_groups[g.group].name:g.weight for g in v.groups}
        if old.get('RightHand',0)+old.get('RightForeArm',0)<.65:continue
        digit='Thumb' if x>-.438 and y>-.368 else min(['Index','Middle','Ring','Pinky'],key=lambda n:abs(y-specs[n][1][1]))
        a,b,c=map(Vector,specs[digit]);direction=(c-a).normalized();t=(v.co-a).dot(direction)
        strength=smoothstep(-.01,.025,t)
        distal=smoothstep((b-a).length-.013,(b-a).length+.017,t)
        for g in list(v.groups):mesh.vertex_groups[g.group].remove([v.index])
        for n,w in [('RightHand',1-strength),('Right'+digit+'1',strength*(1-distal)),('Right'+digit+'2',strength*distal)]:
            if w>.0001:mesh.vertex_groups[n].add([v.index],w,'REPLACE')
    vg=staff.vertex_groups.new(name='Staff');vg.add(list(range(len(staff.data.vertices))),1,'REPLACE')
    mod=staff.modifiers.new('Armature','ARMATURE');mod.object=rig
    staff.parent=rig;mesh.parent=rig

def set_world_rotation(name,rotation):
    rig=bpy.data.objects['Armature_Maelor'];p=rig.pose.bones[name]
    mat=rotation.to_matrix().to_4x4() if isinstance(rotation,Quaternion) else rotation.to_4x4()
    mat.translation=p.head.copy();p.matrix=mat;bpy.context.view_layer.update()

def aim(name,direction):
    rig=bpy.data.objects['Armature_Maelor'];p=rig.pose.bones[name]
    q=(p.tail-p.head).rotation_difference(Vector(direction).normalized())
    mat=q.to_matrix().to_4x4()@p.matrix;mat.translation=p.head.copy();p.matrix=mat;bpy.context.view_layer.update()

def curl(amount=1):
    rig=bpy.data.objects['Armature_Maelor']
    for digit in ['Index','Middle','Ring','Pinky','Thumb']:
        for k,deg in [(1,42),(2,55)]:
            p=rig.pose.bones['Right'+digit+str(k)]
            # Local rotation axis corresponding to rest-world Y.
            axis=p.bone.matrix_local.to_3x3().inverted()@Vector((0,1,0))
            p.rotation_mode='QUATERNION';p.rotation_quaternion=Quaternion(axis,math.radians(-deg if digit!='Thumb' else 30)*amount)
    bpy.context.view_layer.update()

def grip_pose():
    neutral();rig=bpy.data.objects['Armature_Maelor'];p=rig.pose.bones['RightHand']
    # Establish the grasp by bending the elbow, keeping the wrist aligned with
    # the forearm. Never force a global wrist twist to meet a pre-positioned prop.
    solve_limb('RightArm','RightForeArm',(-.42,-.37,.10),(-.40,-.01,-.10))
    curl(1.05)
    # The staff rests in the curled palm. Same reference is used throughout every clip.
    hand_delta=p.matrix@p.bone.matrix_local.inverted()
    grip=hand_delta@Vector((-.440,-.370,-.058))
    staff=bpy.data.objects['Baton']
    ring=[v.co for v in staff.data.vertices if abs(v.co.z-grip.z)<.035]
    cx=(min(v.x for v in ring)+max(v.x for v in ring))/2;cy=(min(v.y for v in ring)+max(v.y for v in ring))/2
    sp=rig.pose.bones['Staff'];sp.matrix=Matrix.Translation((grip.x-cx,grip.y-cy,0))@sp.bone.matrix_local
    bpy.context.view_layer.update()
    (OUT/'grip_reference.json').write_text(json.dumps({'hand':[list(row) for row in p.matrix],'staff':[list(row) for row in sp.matrix]}))

def refine_grip():
    neutral();rig=bpy.data.objects['Armature_Maelor'];mesh=bpy.data.objects['Maelor']
    bpy.context.view_layer.objects.active=rig;bpy.ops.object.mode_set(mode='EDIT');eb=rig.data.edit_bones
    eb['RightForeArm'].tail=(-.435,-.297,.025)
    eb['RightHand'].head=eb['RightForeArm'].tail;eb['RightHand'].tail=(-.462,-.355,-.027)
    eb['RightThumb1'].head=(-.414,-.365,.005);eb['RightThumb1'].tail=(-.395,-.397,-.020)
    eb['RightThumb2'].head=eb['RightThumb1'].tail;eb['RightThumb2'].tail=(-.395,-.402,-.054)
    bpy.ops.object.mode_set(mode='OBJECT')
    for v in mesh.data.vertices:
        x,y,z=v.co
        if not(x<-.365 and y<-.265 and -.15<z<.09):continue
        old={mesh.vertex_groups[g.group].name:g.weight for g in v.groups}
        wrist=smoothstep(-.275,-.315,y)
        thumb=x>-.433 and y<-.361
        strength=smoothstep(.006,-.04,z) if thumb else smoothstep(-.01,-.055,z)
        weights={'RightHand':wrist*(1-strength),'RightForeArm':1-wrist}
        digit='Thumb' if thumb else min(['Index','Middle','Ring','Pinky'],key=lambda n:abs(y-rig.data.bones['Right'+n+'1'].tail_local.y))
        distal=smoothstep(-.025,-.047,z) if thumb else smoothstep(-.059,-.093,z)
        weights['Right'+digit+'1']=wrist*strength*(1-distal)
        weights['Right'+digit+'2']=wrist*strength*distal
        for g in list(v.groups):mesh.vertex_groups[g.group].remove([v.index])
        for n,w in weights.items():
            if w>.00001:mesh.vertex_groups[n].add([v.index],w,'REPLACE')
    bpy.context.view_layer.update()

def smooth_hand_weights():
    mesh=bpy.data.objects['Maelor']
    region={v.index for v in mesh.data.vertices if v.co.x<-.365 and v.co.y<-.265 and -.15<v.co.z<.09}
    adj=collections.defaultdict(list)
    for e in mesh.data.edges:
        i,j=e.vertices;adj[i].append(j);adj[j].append(i)
    weights=[{g.group:g.weight for g in v.groups} for v in mesh.data.vertices]
    for iteration in range(6):
        nxt=weights.copy()
        for i in region:
            w=collections.defaultdict(float)
            for g,v in weights[i].items():w[g]+=.5*v
            for j in adj[i]:
                for g,v in weights[j].items():w[g]+=.5*v/len(adj[i])
            nxt[i]=dict(w)
        weights=nxt
    for i in region:
        top=sorted(weights[i].items(),key=lambda kv:kv[1],reverse=True)[:4];total=sum(w for g,w in top)
        for g in list(mesh.data.vertices[i].groups):mesh.vertex_groups[g.group].remove([i])
        for g,w in top:mesh.vertex_groups[g].add([i],w/total,'REPLACE')

def coherent_finger_weights():
    neutral();rig=bpy.data.objects['Armature_Maelor'];mesh=bpy.data.objects['Maelor']
    bpy.context.view_layer.objects.active=rig;bpy.ops.object.mode_set(mode='EDIT');eb=rig.data.edit_bones
    for digit,y in [('Index',-.324),('Middle',-.351),('Ring',-.375),('Pinky',-.400)]:
        eb['Right'+digit+'1'].head=(-.460,y,-.022);eb['Right'+digit+'1'].tail=(-.479,y,-.067)
        eb['Right'+digit+'2'].head=eb['Right'+digit+'1'].tail;eb['Right'+digit+'2'].tail=(-.489,y,-.119)
    bpy.ops.object.mode_set(mode='OBJECT')
    for v in mesh.data.vertices:
        x,y,z=v.co
        if not(x<-.365 and y<-.265 and -.15<z<.09):continue
        wrist=smoothstep(-.270,-.317,y)
        thumb=smoothstep(-.445,-.422,x)*smoothstep(-.354,-.377,y)
        proximal=smoothstep(-.008,-.050,z);distal=smoothstep(-.052,-.101,z)
        digit=min(['Index','Middle','Ring','Pinky'],key=lambda n:abs(y-rig.data.bones['Right'+n+'1'].head_local.y))
        tp=smoothstep(.013,-.028,z);td=smoothstep(-.023,-.056,z)
        w={'RightForeArm':1-wrist,'RightHand':wrist*((1-thumb)*(1-proximal)+thumb*(1-tp)),
           'Right'+digit+'1':wrist*(1-thumb)*proximal*(1-distal),'Right'+digit+'2':wrist*(1-thumb)*proximal*distal,
           'RightThumb1':wrist*thumb*tp*(1-td),'RightThumb2':wrist*thumb*tp*td}
        top=sorted(w.items(),key=lambda kv:kv[1],reverse=True)[:4];total=sum(w for n,w in top)
        for g in list(v.groups):mesh.vertex_groups[g.group].remove([v.index])
        for n,w in top:
            if w>.00001:mesh.vertex_groups[n].add([v.index],w/total,'REPLACE')
    bpy.context.view_layer.update()

def clean_arm_weights():
    mesh=bpy.data.objects['Maelor'];rig=bpy.data.objects['Armature_Maelor']
    for v in mesh.data.vertices:
        x,y,z=v.co
        old={mesh.vertex_groups[g.group].name:g.weight for g in v.groups}
        w=old.copy()
        if z>.45 and y<.16:
            strength=smoothstep(.45,.51,z)
            w={n:value*(1-strength) for n,value in w.items()};w['Head']=w.get('Head',0)+strength
        for side,sign in [('Left',1),('Right',-1)]:
            if sign*x<.13 or z<-.07 or z>.40 or y>.16:continue
            if side=='Right' and x<-.365 and y<-.265 and z<.09:continue
            upper=rig.data.bones[side+'Arm'];lower=rig.data.bones[side+'ForeArm']
            elbow=lower.head_local;direction=(lower.tail_local-elbow).normalized()
            along=(v.co-elbow).dot(direction)
            fore=smoothstep(-.065,.075,along)
            shoulder=smoothstep(.22,.32,z)*(1-smoothstep(.18,.29,sign*x))
            body=smoothstep(.14,.26,sign*x)*smoothstep(-.07,.025,z)
            # Preserve the left wrist region and its original hand influence.
            hand=old.get(side+'Hand',0) if side=='Left' else 0.
            desired={side+'Shoulder':shoulder*(1-hand),side+'Arm':(1-shoulder)*(1-fore)*(1-hand),side+'ForeArm':(1-shoulder)*fore*(1-hand),side+'Hand':hand}
            w={n:value*(1-body) for n,value in w.items()}
            for n,value in desired.items():w[n]=w.get(n,0)+body*value
        top=sorted(((n,v) for n,v in w.items() if v>.00001),key=lambda kv:kv[1],reverse=True)[:4];total=sum(v for n,v in top)
        for g in list(v.groups):mesh.vertex_groups[g.group].remove([v.index])
        for n,value in top:mesh.vertex_groups[n].add([v.index],value/total,'REPLACE')
    bpy.context.view_layer.update()

def solve_limb(upper,lower,target,pole):
    rig=bpy.data.objects['Armature_Maelor'];u=rig.pose.bones[upper];lo=rig.pose.bones[lower]
    origin=u.head.copy();delta=Vector(target)-origin
    length=delta.length;d=delta.normalized();l1=u.length;l2=lo.length
    distance=min(l1+l2-.0001,max(abs(l1-l2)+.0001,length))
    projection=(l1*l1-l2*l2+distance*distance)/(2*distance)
    height=math.sqrt(max(0,l1*l1-projection*projection))
    bend=Vector(pole)-origin;bend=(bend-d*bend.dot(d)).normalized()
    joint=origin+d*projection+bend*height
    aim(upper,joint-origin);aim(lower,Vector(target)-rig.pose.bones[lower].head)

def contact_path(phase,stance,travel,lift):
    phase=phase%1
    if phase<stance:return -travel/2+travel*phase/stance,0.,True
    u=(phase-stance)/(1-stance)
    # Cubic swing with matching backward velocity at lift-off and touchdown.
    slope=travel*(1-stance)/stance
    y=(2*u**3-3*u*u+1)*travel/2+(u**3-2*u*u+u)*slope+(-2*u**3+3*u*u)*(-travel/2)+(u**3-u*u)*slope
    return y,lift*math.sin(math.pi*u)**2,False

def build_animation(name,kind,duration):
    rig=bpy.data.objects['Armature_Maelor'];mesh=bpy.data.objects['Maelor'];staff=bpy.data.objects['Baton'];scene=bpy.context.scene
    neutral()
    if name in bpy.data.actions:bpy.data.actions.remove(bpy.data.actions[name])
    a=bpy.data.actions.new(name);a.use_fake_user=True;rig.animation_data.action=a
    ref=json.loads((OUT/'grip_reference.json').read_text());staffbase=Matrix(ref['staff']);handbase=Matrix(ref['hand'])
    relation=staffbase.inverted()@handbase
    floor=-.952149
    sd=staffbase@rig.data.bones['Staff'].matrix_local.inverted()
    tip=min((sd@v.co for v in staff.data.vertices),key=lambda v:v.z)
    staffbase.translation.z+=floor-tip.z
    # Forward placement gives clearance from hanging equipment.
    staffbase.translation.y-=.025
    tip.z=floor;tip.y-=.025
    footprints={side:[v.index for v in mesh.data.vertices if v.co.z<-.87 and (v.co.x>.08)==(side=='Left')] for side in ['Left','Right']}
    max_grip=0.;max_ground=0.
    for f in range(1,duration+2):
        scene.frame_set(f)
        for p in rig.pose.bones:p.rotation_mode='QUATERNION';p.matrix_basis=Matrix.Identity(4)
        t=(f-1)/duration;phase=t%1;wave=math.tau*t
        walking=kind=='walk';take=kind=='take';lean=kind=='lean'
        hip=rig.pose.bones['Hips'];hip.location=(.012*math.cos(wave) if walking else .004*math.sin(wave),-.052+(.009*math.cos(wave*2) if walking else .003*math.sin(wave)),0)
        # Hips local Y points up in this skeleton.
        hip.rotation_quaternion=Quaternion((0,1,0),math.radians(1.3)*math.sin(wave) if walking else 0)
        bpy.context.view_layer.update()
        for n,deg in [('Spine',2.5+(.6*math.sin(wave) if not walking else .7*math.cos(wave*2))),('Spine01',1.2),('Head',-.8+.6*math.sin(wave-.4))]:
            p=rig.pose.bones[n];p.rotation_quaternion=Quaternion((1,0,0),math.radians(deg+(5*math.sin(math.pi*t)**2 if lean and n=='Spine' else 0)))
        bpy.context.view_layer.update()
        targets={};lifts={};contacts={}
        for side,offset in [('Left',0),('Right',.5)]:
            y,lift,contact=contact_path(phase+offset,.6,.48,.07) if walking else (0,0,True)
            rest=rig.data.bones[side+'Foot'].head_local
            targets[side]=Vector((rest.x,rest.y+y,rest.z+lift));lifts[side]=lift;contacts[side]=contact
        for side in ['Left','Right']:
            solve_limb(side+'UpLeg',side+'Leg',targets[side],(targets[side].x,-1,-.45))
            set_world_rotation(side+'Foot',rig.data.bones[side+'Foot'].matrix_local.to_quaternion())
        # Keep the actual boot soles on the floor; verify the evaluated mesh, not only bones.
        for iteration in range(2):
            em=mesh.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
            corrections={side:floor+lifts[side]-min(em.vertices[i].co.z for i in footprints[side]) for side in footprints}
            mesh.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh_clear()
            for side in footprints:
                targets[side].z+=corrections[side]
                solve_limb(side+'UpLeg',side+'Leg',targets[side],(targets[side].x,-1,-.45))
                set_world_rotation(side+'Foot',rig.data.bones[side+'Foot'].matrix_local.to_quaternion())
        sy,sl,sc=contact_path(phase,.4,.32,.065) if walking else (0,0,True)
        tilt=Matrix.Rotation(sy*.9 if walking else 0.,4,'X')
        staffmat=Matrix.Translation(tip)@tilt@Matrix.Translation(-tip)@staffbase
        staffmat.translation+=Vector((0,sy,sl))
        staff_deform=staffmat@rig.data.bones['Staff'].matrix_local.inverted()
        lowest=min((staff_deform@v.co).z for v in staff.data.vertices)
        staffmat.translation.z+=floor+sl-lowest
        # Lift the staff slightly during the taking gesture, after closing the fingers.
        closure=smoothstep(.22,.60,t) if take else 1.
        if take:staffmat.translation.z+=.045*math.sin(math.pi*smoothstep(.6,1,t))
        rig.pose.bones['Staff'].matrix=staffmat;bpy.context.view_layer.update()
        handmat=staffmat@relation
        target=handmat.translation.copy()
        if take:target+=Vector((-.04,-.095,.045))*(1-smoothstep(0,.5,t))
        solve_limb('RightArm','RightForeArm',target,(-.40,-.01,-.10))
        set_world_rotation('RightHand',handmat.to_quaternion());curl(closure*1.05)
        actual=rig.pose.bones['RightHand'].head
        if not take:max_grip=max(max_grip,(actual-target).length)
        # Free arm hangs with a small counter-swing, maintaining the robe silhouette.
        lefttarget=Vector((.52,-.21+(.045*math.sin(wave) if walking else .005*math.sin(wave)),-.105))
        solve_limb('LeftArm','LeftForeArm',lefttarget,(.44,-.04,.10))
        # Mild delayed cloth motion, independent of opposite knees and hands.
        for n,sign in [('CoatFront.L',1),('CoatFront.R',-1),('CoatBack',.4)]:
            p=rig.pose.bones[n];p.rotation_quaternion=Quaternion((1,0,0),math.radians(3.2*sign*math.sin(wave-.3) if walking else .4*math.sin(wave)))
        bpy.context.view_layer.update()
        for p in rig.pose.bones:
            p.keyframe_insert('location',frame=f,group=p.name)
            p.keyframe_insert('rotation_quaternion',frame=f,group=p.name)
        if f%12==1:print(name,f,flush=True)
    for fc in curves(a):
        for k in fc.keyframe_points:k.interpolation='LINEAR'
    a['description']={'walk':'Marche lente avec baton, sur place; vitesse de reference 0.4 m/s.','idle':'Attente avec respiration et baton au sol.','take':'Main ouverte, approche et fermeture sur le baton deja debout.','lean':'Inclinaison calme avec prise du baton maintenue.'}[kind]
    a['reference_speed_m_s']=.4 if walking else 0.
    a['loop']=kind in ['walk','idle']
    return {'name':name,'frames':duration+1,'max_wrist_target_error_m':max_grip}

def build_animations():
    report=[]
    for a in bpy.data.actions:
        if a.name in ['Maelor_Idle','Maelor_Lean','Maelor_Walk']:a.use_fake_user=True
    for name,kind,duration in [('Maelor_Attente_Baton_Loop','idle',96),('Maelor_Marche_Baton_Loop','walk',48),('Maelor_Prendre_Baton','take',72),('Maelor_Appui_Baton','lean',72)]:
        report.append(build_animation(name,kind,duration))
    (OUT/'animation_build.json').write_text(json.dumps(report,indent=2))
    rig=bpy.data.objects['Armature_Maelor'];rig.animation_data.action=bpy.data.actions['Maelor_Marche_Baton_Loop']
    bpy.context.scene.frame_start=1;bpy.context.scene.frame_end=48;bpy.context.scene.frame_set(1)
    print(json.dumps(report))
