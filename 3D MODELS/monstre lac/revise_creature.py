import bpy, runpy, math, random
from mathutils import Vector, Quaternion
from pathlib import Path
ROOT=Path(__file__).parent
ns=runpy.run_path(str(ROOT/'build_monster.py'))
G=bpy.app.driver_namespace['lake_monster']
ns['mesh'].__globals__['G']=G
mesh,ico,rod=ns['mesh'],ns['ico'],ns['rod']
m=G['m'];rig=G['rig'];sc=bpy.context.scene
rig.animation_data.nla_tracks[2].mute=True;sc.frame_set(1)

# V001 is saved; revise only generated geometry. No caudal anatomy in V002.
remove=[o for o,b in G['parts'] if o==G['body'] or o.name.startswith(('Tache_','Queue •','Dorsale •','Pectorale ','Pelvienne '))]
G['parts']=[(o,b) for o,b in G['parts'] if o not in remove]
for o in remove:bpy.data.objects.remove(o,do_unlink=True)
rig.data.bones['tail_base'].name='abdomen_immerge';rig.data.bones['tail_tip'].name='ancrage_immerge'

# Head retained, but continuous torso drops vertically beneath the surface.
rings=[(-11.8,2.45,2.2,7),(-10.2,3.3,3.1,7.35),(-8,4,4.25,7.4),(-5.5,4.9,5.3,6.8),(-3.2,6.3,9.5,3.2),(-.5,6.9,12.2,.3),(2.5,6.2,12,-1),(5,4.2,10,-2),(6.4,1.8,6,-3),(6.9,.1,.4,-3)]
N=32;vs=[]
for x,ry,rz,z in rings:
    for j in range(N):
        a=j*math.tau/N;vs.append((x,ry*math.sin(a),z+rz*math.cos(a)))
fs=[];ids=[]
for i in range(len(rings)-1):
    for j in range(N):
        a=i*N+j;b=i*N+(j+1)%N;c=(i+1)*N+(j+1)%N;d=(i+1)*N+j
        fs.extend([(a,b,c),(a,c,d)])
        z=math.cos((j+.5)*math.tau/N);idx=0 if z>.5 else 2 if z<-.6 else 1
        ids.extend([idx,idx])
fs.append(tuple(range((len(rings)-1)*N,len(rings)*N)));ids.append(0)
body=mesh('Créature • torse colossal vertical sans queue',vs,fs,[m['back'],m['flank'],m['belly']],'TORSO',ids);G['body']=body

# Shoulder carapace and large webbed forelimbs replace fish fins.
for s,label in [(-1,'L'),(1,'R')]:
    ico('Épaule cuirassée '+label,(-3.2,s*5.15,8.2),(3.2,2.7,3.8),m['back'],'spine',2)
    for i in range(3):
        ob=ico('Plaque branchiale '+label+str(i),(-5.3+i*.8,s*(4.5+i*.3),7.8-i*.8),(1.1,.58,2.5-i*.25),m['flank'],'spine',1)
        ob.rotation_euler.x=s*.18;ob.rotation_euler.y=-.25
    a=(-3.7,s*5.1,7.1);b=(-5.7,s*8.4,4.4);c=(-8.4,s*8.6,2.6)
    rod('Bras massif '+label,a,b,1.8,1.35,m['back'],'fin_'+label,8)
    ico('Coude '+label,b,(1.6,1.5,1.45),m['flank'],'fin_'+label,1)
    rod('Avant-bras '+label,b,c,1.35,.95,m['flank'],'fin_'+label,8)
    finger=[]
    for j in range(3):
        start=(-8.4,s*(7.8+j*.8),2.7);end=(-11-j*.5,s*(7.9+j*1.0),1.8-j*.3)
        rod('Doigt palmé '+label+str(j),start,end,.42,.20,m['back'],'fin_'+label,7)
        tip=(end[0]-.9,end[1]-s*.15,end[2]-.8)
        rod('Griffe '+label+str(j),end,tip,.25,0,m['tooth'],'fin_'+label,6)
        finger.append(end)
    mesh('Membrane de main '+label,[c]+finger,[(0,1,2),(0,2,3)],[m['fin']],'fin_'+label)
    # Long hooked cheek spurs make a new monster silhouette.
    rod('Défense de joue '+label,(-8,s*3.1,5.1),(-11,s*3.8,3),.60,.18,m['lip'],'jaw',7)
    rod('Pointe défense '+label,(-11,s*3.8,3),(-12.3,s*3.3,4.1),.19,0,m['tooth'],'jaw',6)
    rod('Corne temporale '+label,(-6.4,s*3.4,10),(-4.7,s*4.6,13.4),.75,.27,m['back'],'head',7)
    rod('Corne crochue '+label,(-4.7,s*4.6,13.4),(-6.0,s*4.7,15),.28,0,m['ray'],'head',6)
    # Mutated sensory barbels, not a normal trout snout.
    pts=[(-10.5,s*2.5,5.7),(-12.3,s*3.3,5.0),(-13.1,s*3.8,3.8),(-12.8,s*4.2,2.7)]
    for j in range(3):rod('Barbillon '+label+str(j),pts[j],pts[j+1],.19-j*.04,.14-j*.04,m['stripe'],'jaw',6)

# Thick crown crest, fractured rock-like scutes rather than a dorsal fish sail.
for i in range(5):
    x=-4+i*1.65;z=12.2-.35*i
    ico('Crête • plaque %02d'%i,(x,0,z),(1.55,1.5,.8),m['back'],'spine',1)
    rod('Crête • épine %02d'%i,(x,0,z),(x+1.5,.1,z+2.7-i*.25),.85,0,m['ray'],'spine',5)

# Sparse trout-derived markings on upper shoulders, not a full fish stripe.
random.seed(12)
for s in [-1,1]:
    for i in range(25):
        x=random.uniform(-4.8,2.4);z=random.uniform(4,9.5)
        # Use shoulder ellipsoid approximation; decorative spots clustered in a patch.
        center=(-3.2,s*7.25,8.2)
        p=(center[0]+random.uniform(-1.1,1.1),center[1]+s*random.uniform(-.07,.04),center[2]+random.uniform(-1.7,1.7))
        ico('Motif ancestral de truite',p,(random.uniform(.1,.24),.035,random.uniform(.10,.23)),m['spot'],'spine',1)

# Rebind every new part; old bound pieces stay intact.
for ob,bone in G['parts']:
    if any(mod.type=='ARMATURE' for mod in ob.modifiers):continue
    mod=ob.modifiers.new('ML • déformation squelette','ARMATURE');mod.object=rig;ob.parent=rig
    if bone=='TORSO':
        groups={n:ob.vertex_groups.new(name=n) for n in ['head','spine','abdomen_immerge']}
        for v in ob.data.vertices:
            x,z=v.co.x,v.co.z
            h=max(0,min(1,(-x-5)/2.5));lower=max(0,min(1,(-z)/9))*(1-h)
            for n,w in [('head',h),('spine',1-h-lower),('abdomen_immerge',lower)]:
                if w>0:groups[n].add([v.index],w,'REPLACE')
    else:ob.vertex_groups.new(name=bone).add(list(range(len(ob.data.vertices))),1,'REPLACE')

# Re-key the three clips in the rest-bone coordinate system.
pb=rig.pose.bones
def rotate(name,axis,angle):
    local=rig.data.bones[name].matrix_local.to_3x3().inverted()@Vector(axis)
    pb[name].rotation_euler=Quaternion(local,angle).to_euler()
def reset():
    for b in pb:b.rotation_euler=(0,0,0);b.location=(0,0,0);b.scale=(1,1,1)
def setworldloc(name,value):
    pb[name].location=rig.data.bones[name].matrix_local.to_3x3().inverted()@Vector(value)
for track in rig.animation_data.nla_tracks:
    track.mute=True
    action=track.strips[0].action
    rig.animation_data.action=action
    frames=([1,13,25,37,49,61,73,85,97] if '01' in track.name else [1,13,25,37,49,61,73,85,96] if '02' in track.name else [1,12,24,36,43,52,56,57,60,64,72,84,96,108])
    for f in frames:
        reset()
        if '01' in track.name:
            t=(f-1)/96*math.tau;setworldloc('root',(0,0,.16*math.sin(t)))
            rotate('jaw',(0,1,0),-.03-.02*math.sin(t))
            rotate('spine',(0,1,0),.012*math.sin(t))
        elif '02' in track.name:
            t=(f-1)/95;rise=min(1,t/.7);rise=rise*rise*(3-2*rise)
            setworldloc('root',(0,0,-20*(1-rise)));rotate('head',(0,1,0),.12*math.sin(t*math.pi));rotate('jaw',(0,1,0),-.22*math.sin(t*math.pi))
        else:
            env=max(0,min(1,(f-12)/31))*(1-max(0,min(1,(f-62)/34)));recoil=max(0,1-abs(f-60)/8)
            rotate('jaw',(0,1,0),-.36*env);rotate('head',(0,1,0),.08*env-.10*recoil)
            setworldloc('spine',(.5*env+1.1*recoil,0,.25*env));pb['throat'].scale=(1+.65*env,)*3
            for label,s in [('L',1),('R',-1)]:rotate('fin_'+label,(1,0,0),s*.10*env);rotate('gill_'+label,(0,0,1),s*.15*env)
        for b in pb:
            for path in ['rotation_euler','location','scale']:b.keyframe_insert(data_path=path,frame=f,group=b.name)
    rig.animation_data.action=None
rig.animation_data.nla_tracks[2].mute=False
# Move the glowing weak organ forwards so it reads inside the mouth.
core=bpy.data.objects.get('Palais • organe thermique');core.location.x=-10.2

# Surface presentation: only the upper half is visible. This is a scale guide, not a Godot asset.
studio=bpy.data.collections['03 • STUDIO — hors export']
floor=bpy.data.objects['Studio • sol'];floor.location.z=-15
watermat=ns['material']('Aperçu • eau du lac',(.025,.21,.22),.15,.28)
bpy.ops.mesh.primitive_cylinder_add(vertices=96,radius=13.5,depth=.15,location=(-1,0,-.075))
water=bpy.context.object;water.name='REPÈRE • surface lac diamètre 27 m — hors export'
for c in list(water.users_collection):c.objects.unlink(water)
studio.objects.link(water);water.data.materials.append(watermat)
cam=sc.camera;cam.location=(-36,-45,26);cam.rotation_euler=(Vector((-2,0,5.2))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.ortho_scale=36
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        area.spaces.active.region_3d.view_rotation=cam.rotation_euler.to_quaternion();area.spaces.active.region_3d.view_location=(-2,0,5.5);area.spaces.active.region_3d.view_distance=33
sc.frame_set(43)
rig['concept']='Monstre amphibie colossal, traits ancestraux de truite; torse immergé, aucune queue.'
rig['ligne_eau_z']=0.0
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'monstre_lac_v002.blend'))
result={'file':bpy.data.filepath,'parts':len(G['parts']),'bones':len(rig.data.bones),'waterline':0,'tail_meshes':[o.name for o in G['model'].objects if 'queue' in o.name.lower()]}
