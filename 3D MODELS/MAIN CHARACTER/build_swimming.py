import bpy, math, pathlib, hashlib, json
from mathutils import Matrix, Vector
R = bpy.data.objects['Armature']
S = bpy.context.scene
folder = pathlib.Path(bpy.data.filepath).parent

def curves(a):
    return [f for l in a.layers for s in l.strips for b in s.channelbags for f in b.fcurves]

def digest(a):
    return hashlib.sha256(repr([(f.data_path,f.array_index,[(tuple(k.co),tuple(k.handle_left),tuple(k.handle_right),k.interpolation) for k in f.keyframe_points]) for f in curves(a)]).encode()).hexdigest()

def aim(name, direction):
    p=R.pose.bones[name]
    q=(p.tail-p.head).rotation_difference(Vector(direction).normalized())
    m=p.matrix.copy(); h=m.translation.copy()
    m=q.to_matrix().to_4x4()@m; m.translation=h; p.matrix=m
    bpy.context.view_layer.update()

original={a.name:digest(a) for a in bpy.data.actions}
assert not any(n in bpy.data.actions for n in ['Nael_Float_Loop','Nael_Swim_Loop'])
for name, duration in [('Nael_Float_Loop',72),('Nael_Swim_Loop',48)]:
    action=bpy.data.actions.new(name);action.use_fake_user=True
    action['description']='Tread water: gentle hand sculling and alternating leg paddles' if duration==72 else 'Head-up breaststroke arm sweep with alternating flutter kicks'
    action['loop']=True
    R.animation_data.action=action
    previous={}
    for frame in range(1,duration+2,3):
        t=(frame-1)/duration*math.tau
        for p in R.pose.bones:
            p.rotation_mode='QUATERNION';p.matrix_basis=Matrix.Identity(4)
        bpy.context.view_layer.update()
        hip=R.pose.bones['Hips'];h=hip.head.copy()
        angle=math.radians(7+2*math.sin(t)) if duration==72 else math.radians(65+3*math.sin(t))
        hip.matrix=Matrix.Translation(h+Vector((0,0,.12*math.sin(t))))@Matrix.Rotation(angle,4,'X')@Matrix.Translation(-h)@hip.matrix
        bpy.context.view_layer.update()
        if duration==48:
            aim('Spine02',(0,-.82,.57));aim('Spine01',(0,-.65,.76));aim('Spine',(0,-.45,.89))
            aim('neck',(0,-.15,1));aim('Head',(0,-.23,1))
        else:
            aim('neck',(0,-.02,1));aim('Head',(0,-.24,1))
        for side,sign in [('Left',1),('Right',-1)]:
            if duration==72:
                aim(side+'Arm',(sign*(.66+.10*math.cos(t)),-.20,-.72))
                aim(side+'ForeArm',(sign*(.6+.28*math.cos(t)),-.72+.3*math.sin(t),.04+.12*math.cos(t)))
                aim(side+'Hand',(sign*.6,-.65+.35*math.sin(t),-.20))
                kick=math.sin(t+(0 if sign==1 else math.pi))
                aim(side+'UpLeg',(sign*.14,-.15-.17*kick,-1))
                aim(side+'Leg',(sign*.12,.30+.20*kick,-1))
                aim(side+'Foot',(sign*.08,-.60,-.8))
            else:
                # Elliptical symmetric sweep: reach forward, open, pull back, recover.
                reach=math.cos(t);opening=math.sin(t)
                aim(side+'Arm',(sign*(.48+.38*opening),-.25-.72*reach,-.30))
                aim(side+'ForeArm',(sign*(.36+.50*opening),-.48-.50*reach,-.12+.20*opening))
                aim(side+'Hand',(sign*(.18+.30*opening),-.80-.15*reach,-.15))
                kick=math.sin(2*t+(0 if sign==1 else math.pi))
                aim(side+'UpLeg',(sign*.10,.90,-.30+.20*kick))
                aim(side+'Leg',(sign*.08,.90,-.28-.28*kick))
                aim(side+'Foot',(sign*.08,.72,-.65))
            aim(side+'ToeBase',R.pose.bones[side+'Foot'].tail-R.pose.bones[side+'Foot'].head)
        for p in R.pose.bones:
            q=p.rotation_quaternion
            if p.name in previous and q.dot(previous[p.name])<0:q.negate()
            previous[p.name]=q.copy()
            for prop in ['location','rotation_quaternion','scale']:p.keyframe_insert(prop,frame=frame,group=p.name)
    for f in curves(action):
        for k in f.keyframe_points:k.interpolation='BEZIER';k.handle_left_type='AUTO_CLAMPED';k.handle_right_type='AUTO_CLAMPED'
        f.modifiers.new('CYCLES')
    action.pose_markers.new('Cycle start').frame=1
    action.pose_markers.new('Cycle end').frame=duration+1
assert all(digest(bpy.data.actions[n])==h for n,h in original.items())
R.animation_data.action=bpy.data.actions['Nael_Float_Loop']
S.frame_start=1;S.frame_end=72;S.frame_set(1)
report={'actions':[{'name':n,'frames':list(bpy.data.actions[n].frame_range),'curves':len(curves(bpy.data.actions[n]))} for n in ['Nael_Float_Loop','Nael_Swim_Loop']],'existing_actions_unchanged':True}
(folder/'swimming_validation.json').write_text(json.dumps(report,indent=2))
bpy.ops.wm.save_as_mainfile(filepath=str(folder/'nael_low_poly_with_animations_011.blend'))
result=report
