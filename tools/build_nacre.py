"""Build original tidal fauna and the Watchers' orrery with Blender 4.4.
blender -b --factory-startup --python tools/build_nacre.py -- crab ray shrine reefs book
Every run keeps all earlier numbered .blend files. GLBs are game exports.
"""
import math
from math import sin, cos, pi, tau, exp, sqrt
from pathlib import Path
import random
import sys
import bpy
import bmesh
from mathutils import Vector as V, Euler

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / '3D MODELS' / 'Baie de nacre'
DEST = ROOT / 'godot' / 'assets' / 'enemies' / 'nacre'
Z = V((0, 0, 1))
Y = V((0, 1, 0))
X = V((1, 0, 0))
D = pi / 180

def rgb(hexcode):
    if not isinstance(hexcode, str):
        return hexcode
    return V(tuple((v / 255)**2.2 for v in bytes.fromhex(hexcode)))

def mix(a, b, t):
    return rgb(a).lerp(rgb(b), max(0, min(1, t)))

def material(name, metal, rough, glow=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bs = mat.node_tree.nodes.get('Principled BSDF')
    color = mat.node_tree.nodes.new('ShaderNodeVertexColor')
    color.layer_name = 'Pigment'
    color.location = (-480, 200)
    mat.node_tree.links.new(color.outputs[0], bs.inputs['Base Color'])
    bs.inputs['Metallic'].default_value = metal
    bs.inputs['Roughness'].default_value = rough
    if glow:
        bs.inputs['Emission Color'].default_value = (*rgb(glow), 1)
        bs.inputs['Emission Strength'].default_value = 2.2
    return mat

def reset():
    global mats, bones, verts, faces, colors, attrs, weights, rng
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30
    rng = random.Random(794)
    mats = [material('Pigment', .045, .55), material('Or use', .65, .32),
            material('Bioluminescence', .1, .25, '21e5ef'), material('Ambre', .1, .26, 'ff912c')]
    bones, verts, faces, colors, attrs, weights = {}, [], [], [], [], []

def bone(name, head, parent=None):
    bones[name] = (V(head), parent)
    return name

def point(p, col, bind):
    verts.append(V(p))
    weights.append(bind if isinstance(bind, dict) else {bind: 1})
    colors.append((*rgb(col), 1))
    return len(verts)-1

def face(ids, mat=0, smooth=True):
    faces.append(ids)
    attrs.append((mat, smooth))

def join(rings, mat=0, smooth=True, caps=True):
    n = len(rings[0])
    for a, b in zip(rings, rings[1:]):
        for j in range(n):
            face([a[j-1], a[j], b[j], b[j-1]], mat, smooth)
    if caps:
        face(rings[0][::-1], mat, False)
        face(rings[-1], mat, False)

def oval(bind, pos, r, col, mat=0, n=12, rows=7, tilt=0, smooth=True):
    rings = []
    for k in range(rows+1):
        lat = (k / rows - .5) * 3.06
        tint = mix(col, col, 0) * (.68 + .36 * (sin(lat)+1)*.5)
        ring = []
        for j in range(n):
            a = j*tau/n
            x, y, z = r[0]*cos(a)*cos(lat), r[1]*sin(a)*cos(lat), r[2]*sin(lat)
            ring.append(point(V(pos) + V((x*cos(tilt)+z*sin(tilt), y, z*cos(tilt)-x*sin(tilt))), tint, bind))
        rings.append(ring)
    join(rings, mat, smooth)

def tube(bind, path, radii, col, mat=0, n=9, smooth=True, ref=Y, flat=1):
    rings = []
    path = list(map(V, path))
    last = None
    for k, (p, r) in enumerate(zip(path, radii)):
        axis = (path[min(k+1, len(path)-1)]-path[max(k-1, 0)]).normalized()
        b = axis.cross(ref)
        if b.length < .001: b = axis.cross(X)
        b.normalize()
        if last and last.dot(b)<0: b.negate()
        last = b
        c = axis.cross(b).normalized()
        tint = rgb(col[k] if isinstance(col, list) else col)
        group = bind[k] if isinstance(bind, list) else bind
        ring = []
        for j in range(n):
            a = tau*j/n
            d = b*cos(a)+c*sin(a)*flat
            ring.append(point(p + r*d, tint * (.88+.16*d.z), group))
        rings.append(ring)
    join(rings, mat, smooth)

def spike(bind, p, q, w, c='ffe2ac', mat=0):
    p, q = V(p), V(q)
    tube(bind, [p, p.lerp(q,.34), q], [w, w*.85, .004], [rgb(c)*.56, c, 'fff3ce'], mat, 6, False)

def bead(bind, p, size, color='89fdff', mat=2):
    oval(bind, p, (size,)*3, color, mat, 7, 4)

def finish(name, motions=()):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for m in mats: mesh.materials.append(m)
    for f, (mat, smooth) in zip(mesh.polygons, attrs):
        f.material_index = mat
        f.use_smooth = smooth
    layer = mesh.color_attributes.new(name='Pigment', type='FLOAT_COLOR', domain='POINT')
    for p, col in zip(layer.data, colors): p.color = col
    mesh.color_attributes.active_color = layer
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    scene = bpy.context.scene
    if bones:
        data = bpy.data.armatures.new('Armature')
        rig = bpy.data.objects.new('Armature', data)
        bpy.context.collection.objects.link(rig)
        bpy.context.view_layer.objects.active = rig
        rig.select_set(True)
        bpy.ops.object.mode_set(mode='EDIT')
        for key, (p, parent) in bones.items():
            b = data.edit_bones.new(key)
            b.head, b.tail = p, p+Y*.12
            if parent: b.parent = data.edit_bones[parent]
        bpy.ops.object.mode_set(mode='OBJECT')
        data.display_type = 'STICK'
        obj.parent = rig
        obj.modifiers.new('Skin', 'ARMATURE').object = rig
        for key in bones: obj.vertex_groups.new(name=key)
        for i, groups in enumerate(weights):
            for group, w in groups.items():
                if w>0: obj.vertex_groups[group].add([i], w, 'REPLACE')
        rig.animation_data_create()
        for label, frames, step, pose in motions:
            act = bpy.data.actions.new(label)
            act.use_fake_user = True
            rig.animation_data.action = act
            for i in range(0, frames+1, step):
                rotations, moves = pose(label, i/frames)
                for key in bones:
                    pb = rig.pose.bones[key]
                    pb.rotation_mode = 'XYZ'
                    pb.rotation_euler = V(rotations.get(key, (0,0,0))) * D
                    pb.keyframe_insert('rotation_euler', frame=i, group=key)
                    if key in moves:
                        pb.location = moves[key]
                        pb.keyframe_insert('location', frame=i, group=key)
        rig.animation_data.action = bpy.data.actions.get(motions[0][0])
        scene.frame_end = motions[0][1]
        scene.frame_start = 0
        scene.frame_set(0)
    else:
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
    for area in bpy.context.screen.areas:
        if area.type == 'VIEW_3D':
            area.spaces.active.shading.color_type = 'VERTEX'
            area.spaces.active.region_3d.view_distance = 6 if bones else 12
    SRC.mkdir(exist_ok=True, parents=True)
    DEST.mkdir(exist_ok=True, parents=True)
    version = 1+max([int(p.stem[-3:]) for p in SRC.glob(name+'_???.blend')] or [0])
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC/f'{name}_{version:03}.blend'), compress=True)
    bpy.ops.export_scene.gltf(filepath=str(DEST/(name+'.glb')), export_format='GLB',
        export_animations=bool(bones), export_animation_mode='ACTIONS', export_anim_single_armature=True,
        export_force_sampling=True, export_frame_range=False, export_vertex_color='ACTIVE',
        export_yup=True, export_def_bones=False, export_cameras=False, export_lights=False)
    print('NACRE', name, len(verts), 'vertices', sum(len(f)-2 for f in faces), 'triangles', len(bones), 'bones')

def pulse(t, center, width):
    return exp(-((t-center)/width)**2)

def crab_pose(label, t):
    rot, loc = {}, {}
    walk = label == 'Scuttle'
    attack = label == 'Snap'
    lift = pulse(t, .42, .22) if attack else 0
    snap = pulse(t, .63, .072) if attack else 0
    fall = min(1, t*1.7)**2 * (3-2*min(1, t*1.7)) if label == 'Collapse' else 0
    hit = sin(t*pi)*(1-t)*1.7 if label == 'Recoil' else 0
    wave = sin(tau*t)
    rot['Thorax'] = (-2*wave - 13*lift + 18*snap - 18*hit + 9*fall, 3*wave + 18*fall, 4*wave if walk else wave)
    loc['Thorax'] = (0, .16*hit-.23*snap, .025*sin(2*tau*t) - .31*fall + .085*lift)
    # Cancel carapace sway in each support chain. The feet stay planted when
    # the claws rise. Let the whole animal fold up together in Collapse.
    inverse = Euler(V(rot['Thorax'])*D).to_matrix().transposed()
    rot['Spire'] = (4*wave+8*hit, 4*sin(tau*t+.6), 0)
    for s, side in [(-1,'L'), (1,'R')]:
        rot['Eye'+side] = (8*wave+57*fall, s*6*sin(tau*t+.8), s*9*wave)
        rot['Palp'+side] = (10*sin(3*tau*t), s*7, 14*s*sin(2*tau*t))
        rot['Arm'+side] = (-6*sin(tau*t+s)-42*lift+39*snap+48*fall, s*(8*hit+4*wave), s*(21*lift-22*snap+4*wave))
        rot['Wrist'+side] = (5*wave+15*lift-21*snap, s*(9*wave-16*lift), s*(4*wave-14*snap))
        rot['Jaw'+side] = (-6*wave-24*lift+22*snap+13*fall,0,0)
        for i in range(4):
            tag = side+str(i)
            phase = tau*t + (i + (s==1))*pi
            up = max(sin(phase),0) if walk else 0
            stride = cos(phase)*18 if walk else 0
            hip = 'Hip'+tag
            rot[hip] = (0, -s*(up*19 - 18*fall), s*stride)
            loc[hip] = (0,0,0)
            if label != 'Collapse':
                offset = bones[hip][0] - bones['Thorax'][0]
                loc[hip] = inverse @ (offset - V(loc['Thorax'])) - offset
                rot[hip] = V((inverse @ Euler(V(rot[hip])*D).to_matrix()).to_euler()) / D
            rot['Knee'+tag] = (0, s*(up*16-24*fall), -s*stride*.16)
            rot['Toe'+tag] = (0, -s*(up*6 + 26*fall), 0)
    return rot, loc

def crab():
    reset()
    shell, seam, edge, dark = 'c34728', '642236', 'ff9a42', '1b1930'
    body = bone('Thorax', (0,0,.65))
    oval(body, (0,0,.62), (.76,.64,.43), seam, n=18)
    for i in range(4):
        oval(body,(0,-.30-.073*i,.40+.104*i),(.40+.072*i,.28,.097),mix('95412e','ffbd75',i/3),n=14)
    oval(body,(0,.01,.818),(.80,.69,.32),shell,n=20)
    # Protective hood tiled with enamel scutes.
    for s, side in [(-1,'L'),(1,'R')]:
        for i in range(4):
            oval(body,(s*(.61-.04*i),-.39+.23*i,.85+.035*i),(.24,.255,.145),mix(edge,shell,.35+.15*i),tilt=s*.48)
            spike(body,(s*.72,-.35+.22*i,.89),(s*(.91+.02*i),-.31+.26*i,1.04),.091,edge)
        eye=bone('Eye'+side,(s*.315,-.40,.91),body)
        tip=V((s*.38,-.62,1.21))
        tube(eye,[(s*.31,-.41,.85),tip],[.105,.066], [seam,edge])
        oval(eye,tip,(.151,.14,.155),dark)
        oval(eye,tip-Y*.105,(.108,.049,.115),'54fdf0',2)
        oval(eye,tip-Y*.145,(.04,.018,.081),'101229',n=8)
        bead(eye,tip+V((.03,-.164,.051)),.024,'fffffc')
        palp=bone('Palp'+side,(s*.16,-.61,.64),body)
        tube(palp,[(s*.13,-.6,.69),(s*.2,-.8,.58),(s*.055,-.82,.49)],[.082,.064,.009],[shell,edge,'fff3cc'])
        tube(palp,[(s*.12,-.64,.79),(s*.15,-.84,.94),(s*.26,-1,1.05)],[.029,.019,.006],edge,ref=X)
        bead(palp,(s*.26,-1,1.05),.029)
        for i in range(4):
            tag = side+str(i)
            a=V((s*.53, -.32+.21*i,.61))
            b=V((s*(1.02-.027*i), -.51+.39*i,.84-.046*i))
            c=V((s*(1.24-.035*i), -.59+.47*i,.46))
            d=V((s*(1.39-.057*i), -.69+.56*i,-.035))
            h=bone('Hip'+tag,a,body)
            k=bone('Knee'+tag,b,h)
            toe=bone('Toe'+tag,c,k)
            tube(h,[a,a.lerp(b,.37),a.lerp(b,.85),b],[.088,.13,.103,.068],[dark,seam,shell,dark],n=8)
            oval(k,b,(.105,.1,.105),dark,n=8,rows=4)
            tube(k,[b,b.lerp(c,.22),b.lerp(c,.69),c],[.096,.131,.104,.061],[edge,shell,shell,dark],n=8)
            spike(k,b, b+V((s*.13,.03,.13)),.071,edge)
            tube(toe,[c,c.lerp(d,.38)+X*s*.07,c.lerp(d,.78)+X*s*.045,d],[.065,.089,.047,.008],[seam,shell,'f49741','ffe5ac'],n=7)
        # Enlarged asymmetric pincers with a separate hinged upper jaw.
        root = V((s*.61,-.36,.65))
        wrist = V((s*1.04,-.94,.63))
        arm = bone('Arm'+side,root,body)
        fore = bone('Wrist'+side,wrist,arm)
        tube(arm,[root,(s*1.02,-.51,.49),wrist],[.13,.2,.147],[dark,shell,seam],ref=Z)
        scale = 1.09 if s==1 else .86
        def at(x,y,z): return wrist+V((x*s,y,z))*scale
        oval(fore,at(.015,-.18,.11),V((.324,.388,.297))*scale,shell,n=16)
        oval(fore,at(.03,-.17,.23),V((.305,.338,.22))*scale,'eb5e28',n=14)
        tube(fore,[at(0,-.21,.02),at(-.07,-.51,-.03),at(-.2,-.78,0),at(-.30,-.9,.128)],
             [.23*scale,.16*scale,.091*scale,.009],[shell,edge,'ffdb98','fffade'],ref=X)
        jaw=bone('Jaw'+side,at(0,-.3,.23),fore)
        tube(jaw,[at(.01,-.29,.25),at(-.02,-.54,.37),at(-.13,-.76,.388),at(-.284,-.94,.245)],
             [.183*scale,.162*scale,.086*scale,.008],[shell,'ff7e27','ffd385','fff9df'],ref=X)
        for i in range(3):
            spike(fore,at(.19,-.39+.161*i,.29),at(.32,-.37+.17*i,.48),.084,edge)
            bead(fore,at(.309,-.23+.085*i,.161),.042-i*.006)
            spike(fore,at(-.08-i*.05,-.52-i*.09,.065),at(-.08-i*.05,-.52-i*.09,.15),.043)
    # A logarithmic crenellated conch. The outer spiral is traced in mother of pearl.
    spire=bone('Spire',(0,.27,.87),body)
    def coil(t):
        a = t*tau*1.57+1.16
        rad = .063 * exp(2.415*t)
        return V((rad*cos(a),.02+.5*t,1.49+rad*sin(a))),rad*.63
    path,radii=zip(*(coil(i/70) for i in range(71)))
    tube(spire,path,radii,[mix('482657','273b60',i/70) for i in range(71)],n=18)
    for j in range(34):
        t=(j+1)/34
        p,r=coil(t)
        tangent=(coil(t+.001)[0]-p).normalized()
        radial=tangent.cross(Y).normalized()
        rib=[p+r*1.025*(cos(a)*radial+sin(a)*Y) for a in [k*pi/8 for k in range(-4,8)]]
        tube(spire,rib,[r*(.08 if j%3 else .13)]*len(rib),'f7c985' if j%3==0 else '568c9a',1 if j%3==0 else 0,n=6,ref=tangent)
        if j>12 and j%2:
            spike(spire,p+radial*r*.91,p+radial*r*1.55+Y*.04,r*.21,'ffc480')
    tube(spire,[p-Y*r for p,r in zip(path,radii)],[.012+r*.085 for r in radii],'55ffec',2,n=6)
    bead(spire,(0,-.056,1.49),.103)
    for i in range(5):
        a=(i-2)*.45
        p,r=coil((pi/2-a+tau-1.16)/(tau*1.57))
        p += V((sin(a),0,cos(a)))*r*.50
        v=V((sin(a),.27,cos(a)))
        tube(spire,[p,p+.29*v,p+(.51-.04*abs(i-2))*v],[.09,.12,.006],['1a4563','42ccde','d3ffff'],0,5,False)
    finish('Tourteau', [(a,n,k,crab_pose) for a,n,k in [('Idle',72,4),('Scuttle',18,1),('Snap',36,2),('Recoil',12,2),('Collapse',39,3)]])

def ray_pose(label,t):
    rot, loc = {}, {}
    phase = tau*t
    rush = label == 'Dive'
    wind = label == 'Gather'
    stunned = label == 'Recoil'
    fall = label == 'Settle'
    beat = 1.0 if not fall else (1-t)
    pitch = 4*sin(phase) + (15*sin(phase) if rush else -13*t if wind else 12*t if fall else 0)
    rot['Mantle'] = (pitch, 3*sin(phase+.6)+(12*sin(pi*t) if stunned else 0), 3*sin(phase))
    loc['Mantle'] = (0, .15*sin(t*pi) if stunned else 0, .097*sin(phase) * beat + (.22*t if wind else 0))
    for j in range(6):
        # The long trailing spine levels out behind the head as the ray pulls up.
        rot['Wake'+str(j)] = (4.5*sin(phase-j*.8) + (9 - pitch if j==0 else 0),0,10*sin(phase-.64*j))
    for s,side in [(-1,'L'),(1,'R')]:
        rot['Horn'+side] = (10*sin(phase+.6),0,-s*6*sin(phase))
        for i in range(5):
            bend = (16 if i==0 else 11)*sin(phase-i*.76)*beat
            if wind: bend = (1-t)*bend + (17 if i==0 else 12)*t
            if rush: bend = (12 if i==0 else 8)*cos(phase-i*.48)
            bend += (8 if i == 0 else 1.8) * (1-t if wind or fall else 1)
            if fall: bend += (4 if i==0 else 9)*t
            rot['Fin'+side+str(i)] = (0,-s*bend,0)
        for i in range(3):
            rot['Silk'+side+str(i)] = (8*sin(phase-i*.83)+(8-pitch if i==0 else 0), 0, s*10*cos(phase-i*.66))
    return rot,loc

def ray():
    reset()
    body = bone('Mantle',(0,0,0))
    skin,deep,lip,gold = '303065','191635','8c67d5','ffb361'
    # Continuous body, arched fins with five interpolated control bones per side.
    oval(body,(0,0,.0),(.63,1.02,.319),skin,n=28,rows=14)
    oval(body,(0,-.16,-.109),(.563,.845,.221),'b9dcee',n=24)
    oval(body,(0,-.858,-.057),(.356,.16,.105),deep,n=18)
    for j in range(6):
        p=V((0,.71+j*.49,.01-.039*j))
        key=bone('Wake'+str(j),p,body if not j else 'Wake'+str(j-1))
        r=.118*(1-j*.155)
        tube(key,[p-Y*.042,p+Y*.15,p+Y*.5-Z*.039],[r,r*.91,r*.81], [deep,lip,skin], ref=Z)
        bead(key,p,r*1.08, '67e6ff' if j>3 else skin, 2 if j>3 else 0)
        if j==5:
            tube(key,[p+Y*.31,p+Y*.63,p+Y*.95],[.02,.117,.003],['433a7e','6ecff4','fffed8'],0,8,False,ref=Z,flat=.43)
    for s,side in [(-1,'L'),(1,'R')]:
        names = []
        for i in range(5):
            names.append(bone('Fin'+side+str(i),(s*(.43+.46*i),0,0),names[-1] if names else body))
        def bind(u):
            v=min(4.0,max(-1.0,(u-.43)/.46-.40))
            a=int(math.floor(v))
            if a==4:return names[4]
            return {names[a] if a>=0 else body:1-v+a, names[a+1]:v-a}
        def surface(t,v,up=1):
            x=.30+t*2.37
            front=-.839+1.16*t**1.55+.12*sin(t*tau)
            back=.937+.36*sin(t*pi)-.56*t-.16*sin(2.6*pi*t)*(1-t)
            y=front+(back-front)*v
            h=(.27*(1-t)**1.41+.024)*(.11+.89*sin(v*pi)**.67)
            return V((s*x,y,.068*sin(t*pi)+.26*t**4+.034*sin(v*2*pi)+h*up))
        loops=[]
        for i in range(33):
            t=i/32
            ring=[]
            for k in range(32):
                up = 1 if k<=16 else -1
                v = k/16 if up>0 else (32-k)/16
                col=mix(skin,'4c2d7c',.62+.35*sin(t*10+v*15))
                if up<0: col=mix('5296b8','c2edf2',1-t)
                if v==0: col='eab469'
                elif v==1: col='45dedd'
                elif v>.86: col=mix(lip,'71d3ff',t)
                elif v<.18: col=mix('2a467b','50a5cb',t)
                pos=surface(t,v,up)
                ring.append(point(pos,col,bind(abs(pos.x))))
            loops.append(ring)
        join(loops)
        # Bright vein follows the moving fin. The fine trailing edge has its own counter-wave.
        for v in [.075,.83]:
            ps=[surface(i/32,v)+Z*.004 for i in range(33)]
            tube([bind(abs(p.x)) for p in ps],ps,[.014]*33,'74ffeb',2,5,ref=Z)
        for i in range(16):
            t=.11+i*.053
            v=.24+.34*(.5+.5*cos(t*14.9))
            p=surface(t,v)+Z*.005
            b=bind(abs(p.x))
            size=.026+.022*sin(t*11)**2
            oval(b,p,(size,size,.018),'8cfffa',2,n=7,rows=4)
        # Eclipse ocelli.
        for t,v,r in [(.36,.49,.236),(.69,.395,.122)]:
            p=surface(t,v)
            b=bind(abs(p.x))
            oval(b,p,(r,r*.93,.049),gold,1,n=18,rows=5)
            oval(b,p+Z*.029,(r*.93,r*.89,.046),deep,n=18,rows=5)
            oval(b,p+Z*.061,(r*.59,r*.54,.022),'7bdeef',2,n=16,rows=4)
            oval(b,p+V((s*r*.13,r*.094,.075)),(r*.50,r*.48,.022),skin,n=14,rows=4)
        horn=bone('Horn'+side,(s*.318,-.61,-.023),body)
        tube(horn,[(s*.335,-.57,0),(s*.426,-.87,.017),(s*.51,-1.105,.097),(s*.46,-1.32,.21),(s*.315,-1.429,.367)],
            [.19,.17,.118,.08,.009],[skin,lip,'9273e6','6ac9fd','c3fffd'],n=12,ref=X,flat=.72)
        for i in range(3): bead(horn,(s*(.451+.019*i),-.87-.113*i,.139+i*.028),.026)
        eye=V((s*.381,-.676,.145))
        oval(body,eye,(.151,.159,.135),deep)
        oval(body,eye+V((.04*s,-.071,.062)),(.097,.107,.085),'fcd377',3)
        oval(body,eye+V((.055*s,-.136,.083)),(.037,.052,.073),deep)
        bead(body,eye+V((.041*s,-.168,.13)),.021,'fff5ac',3)
        for i in range(4):
            tube(body,[(s*.281,-.56+.111*i,-.238),(s*.435,-.52+.111*i,-.18),(s*.493,-.45+.111*i,-.12)],[.006,.022,.007],skin,n=6)
        for j in range(3):
            p=V((s*(.783+.15*j),.87+.516*j,-.033*j))
            parent=names[0] if j==0 else 'Silk'+side+str(j-1)
            key=bone('Silk'+side+str(j),p,parent)
            end=p+V((s*.15,.52,-.033))
            tube(key,[p,p.lerp(end,.53),end],[.09-.02*j,.097-.024*j,.061-.02*j],[skin,lip,'75d7e2'],ref=Z,flat=.38)
            bead(key,end,.046-j*.009)
    # A shard like a broken compass needle.
    for i in range(5):
        p=V((0,-.44+.23*i,.257-.032*abs(i-2)))
        tube(body,[p,p+V((0,.082,.145)),p+V((0,.28,.30-.05*abs(i-2)))],[.129,.094,.003],[skin,'9160dd','9cfafa'],0,6,False,ref=X)
        bead(body,p+V((0,0,.099)),.043)
    finish('Raie',[(a,n,k,ray_pose) for a,n,k in [('Glide',48,2),('Gather',27,3),('Dive',21,1),('Recoil',12,1),('Settle',39,3)]])

def shrine():
    reset()
    gold,light,patina,deep,pale='c38440','ffdd8f','387879','163844','a2c9bd'
    def masonry(cx,cy,z,r,depth,height,shade,mat=0,n=8,twist=0):
        rings=[]
        delta=min(.07,height*.22)
        for h,f,w in [(0,.93,.58),(delta,1,.95),(height-delta,1,1),(height,.93,1.25)]:
            ring=[]
            for i in range(n):
                a=tau*(i+.5)/n+twist
                ring.append(point((cx+cos(a)*r*f,cy+sin(a)*depth*f,z+h),rgb(shade)*w*(.92+.079*sin(8*a+z*12)),None))
            rings.append(ring)
        join(rings,mat,False)
    def hoop(r,w,depth,color,mat=0,start=0,end=tau,steps=96,y=0,z=2.73):
        rings=[]
        for i in range(steps+1):
            a=start+(end-start)*i/steps
            rr=rng.uniform(.93,1.045)
            ring=[]
            for dr,dy,f in [(-1,-.75,.74),(-.77,-1,1.2),(.78,-1,.98),(1,-.75,1),(1,.75,.76),(.78,1,1),(-.77,1,.95),(-1,.75,.62)]:
                ring.append(point(((r+dr*w)*cos(a),y+dy*depth,z+(r+dr*w)*sin(a)),rgb(color)*f*rr,None))
            rings.append(ring)
        join(rings,mat,False)
    for i,(h,r,depth,d,c,m) in enumerate([(-.82,2.21,1.18,1.08,deep,0),(.24,2.12,1.09,.11,gold,1),
            (.35,1.86,.93,.28,patina,0),(.60,1.69,.78,.125,light,1),(.71,1.42,.69,.29,deep,0)]):
        masonry(0,0,h,r,depth,d,c,m,12)
    # The ancient masonry is broken into fitted voussoirs, each with a sunlit bevel.
    for j in range(24):
        a=j*tau/24
        hoop(1.918,.164,.29,mix(deep,patina,rng.uniform(.08,.90)),0,a+.006,a+tau/24-.006,5)
        for side in [-1,1]:
            b=a+pi/24
            bead(None,(1.917*cos(b),side*.302,2.73+1.917*sin(b)),.055 if j%3==0 else .032,light,1)
    for r in (1.72,2.106):
        hoop(r,.044,.255,gold,1)
    hoop(1.514,.067,.138,'579993')
    hoop(1.415,.019,.086,light,1)
    for i in range(48):
        a=tau*i/48
        vec=V((cos(a),0,sin(a)))
        p=V((0,0,2.73))+vec*1.517
        if i%4==0:
            tube(None,[p-vec*.23,p-vec*.055,p+vec*.216],[.008,.103,.049],['ffde88',gold,light],1,4,False)
        else:
            tube(None,[p+vec*.044,p+vec*.18],[.017,.024],gold,1,6)
        if i%6==0:
            q=V((0,0,2.73))+vec*2.03
            tube(None,[q-vec*.21,q+vec*.077,q+vec*(.67 if i==2 else .37)],[.005,.18,.004],[patina,light,gold],1,4,False)
            for s in [-1,1]:bead(None,q+Y*.175*s,.056)
    # Twin gateposts with an enamel channel and a star-shaped cap.
    for s in [-1,1]:
        x=2.29*s
        for h,r,d,c,m in [(-.75,.55,1.1,deep,0),(.35,.49,.15,light,1),(.5,.395,1.96,patina,0),
                          (2.46,.42,.14,gold,1),(2.60,.47,.25,deep,0),(2.85,.425,.08,light,1)]:
            masonry(x,0,h,r,r,d,c,m)
        for k in [-1,1]:
            for dx in (-.126,0,.126):
                tube(None,[(x+dx,.372*k,.73),(x+dx,.372*k,2.28)],[.018,.018],light if dx else '4afff0',1 if dx else 2,5)
        tube(None,[(x,0,2.93),(x,0,3.20),(x,0,3.76)],[.285,.226,.005],[deep,gold,light],1,6,False)
        for j in range(3):
            start=V((s*(2.29+.075*j),0,1.64-.32*j))
            end=V((s*(3.2+.18*j),0,2.75-.47*j))
            tube(None,[start,start.lerp(end,.58)-Z*.13,end],[.22,.223,.016],[deep,patina,pale],0,6,False,flat=.75)
            tube(None,[start-Y*.18,start.lerp(end,.58)-Z*.13-Y*.18,end],[.032,.042,.006],gold,1,5)
    finish('Astrolabe')

def reefs():
    sys.path.insert(0, str(ROOT / 'tools'))
    import nacre_reefs
    for variant in range(3):
        nacre_reefs.build(sys.modules[__name__], variant)

def book():
    reset()
    # Sloped book rest, open towards -Y, with gilt corners and a leaf signature.
    def slab(a, b, h, d, colour, lean=0, mat=0, dx=0, dy=0):
        rings = []
        cut = min(a, b)*.18
        for z, inset, shade in [(h-d,.95,.5),(h-d*.73,1,.78),(h-d*.17,1,1),(h,.96,1.18)]:
            ring=[]
            for x,y in [(-a+cut,-b),(a-cut,-b),(a,-b+cut),(a,b-cut),
                        (a-cut,b),(-a+cut,b),(-a,b-cut),(-a,-b+cut)]:
                xx, yy = dx+x*inset, dy+y*inset
                ring.append(point((xx,yy,z+lean*yy),rgb(colour)*shade,None))
            rings.append(ring)
        join(rings,mat,False)
    brass='e6aa54'
    ink='492138'
    for h, a, b, d, col, m in [(.09,.47,.30,.24,'1e3244',0),(.13,.43,.26,.04,brass,1),
                               (.54,.33,.22,.41,'327579',0),(.58,.36,.25,.05,brass,1)]:
        slab(a,b,h,d,col,0,m)
    for x in (-.27,0,.27):
        slab(.023,.02,.52,.37,brass,0,1,x,-.22)
    slab(.655,.455,.708,.13,'183447',.28)
    slab(.621,.422,.728,.026,brass,.28,1)
    slab(.608,.406,.753,.034,'7a2634',.28)
    # The crease down the spine and the curled outer leaves are actual geometry.
    def page(x,y,ink_height=0):
        u=abs(x)/.566
        return V((x, y, .812+.28*y+.042*sin(pi*u**.75)+.02*u+ink_height))
    for sign in (-1,1):
        slab(.28,.368,.803,.052,'c89c6a',.28,0,sign*.285)
        for i in range(16):
            strip=[]
            for j in [i,i+1]:
                strip.append([point(page(sign*.566*j/16,y),rgb('fff2c7')*(.84+.1*j/16),None) for y in [-.37,.37]])
            face(strip[0]+strip[1][::-1],0,False)
        for y in (-.368,.368):
            slab(.05,.039,.85,.025,brass,.28,1,sign*.54,y)
        for y in (-.31,.31):
            tube(None,[page(sign*(.052+j*.048),y,.004) for j in range(11)],[.004]*11,'a14634',n=4)
    def stroke(coords,col=ink,w=.004):
        tube(None,[page(x,y,.007) for x,y in coords],[w]*len(coords),col,n=5,ref=Z)
    for side in (-1,1):
        for j in range(10 if side < 0 else 5):
            y=.25-.053*j if side < 0 else .005-.05*j
            x=.074
            while x<.44:
                length=min(.51-x,rng.uniform(.035,.146))
                stroke([(side*(x+length*k/7), y+rng.uniform(-.007,.007)) for k in range(8)])
                x+=length+.017
    for shift in (0,.037):
        stroke([(.09+i*.022,.233-.124*sin(i*.153)+shift) for i in range(20)],'185478',.005)
    for x,y in [(.42,.143),(.295,.148)]:
        bead(None,page(x,y,.014),.019,brass,3)
    stroke([(.33,-.275),(.362,-.212),(.383,-.258),(.422,-.218),(.427,-.274),(.478,-.26)],'3a734d',.007)
    stroke([(.426,-.271),(.462,-.22),(.501,-.217),(.475,-.253),(.426,-.271)],'3a734d',.006)
    finish('Registre')

if __name__ == '__main__':
    for name in sys.argv[sys.argv.index('--')+1:]:
        {'crab':crab, 'ray':ray, 'shrine':shrine, 'reefs':reefs, 'book':book}[name]()
