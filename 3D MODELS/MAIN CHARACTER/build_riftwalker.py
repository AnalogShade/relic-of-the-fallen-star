"""Blender 5.1, run in background. Build Nael 019 from the two December meshes
and 018. Keep the player skeleton in its original decimetre coordinates.
"""
from pathlib import Path
import json
import sys
import tempfile
from math import floor
import bpy
from mathutils import Matrix, Vector
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
ASSETS = ROOT / 'godot/assets/characters'
OUT = HERE / 'nael_riftwalker_019.blend'


def smooth(a, b, x):
    u = min(1., max(0., (x-a)/(b-a)))
    return u*u*(3-2*u)


def ramp(x, knots, values):
    return float(np.interp(x, knots, values))


def blend(first, second, t):
    return {k: (1-t)*first.get(k, 0)+t*second.get(k, 0) for k in first.keys() | second.keys()}


def chain(z, joints):
    weights = {joints[0][0]: 1.}
    for name, start, end in joints[1:]:
        weights = blend(weights, {name: 1.}, smooth(start, end, z))
    return weights


def body_fit(x, y, z):
    # Neutralise the staggered feet and align the palms to the existing hand sockets.
    s = 1 if x > 0 else -1
    side = 'Left' if s == 1 else 'Right'
    a = abs(x)
    ax = ramp(z, [8,10,11,12,13,14], [2.29,2.13,1.53,1.1,.96,.84])
    arm = smooth(ax-.19, ax+.19, a)*smooth(5.9,6.5,z)*smooth(14.4,13.36,z)
    if y < -.68 and z < 11.68 and a < 2.1:
        arm = 0.0
    leg = smooth(9.28,7.10,z)*smooth(.02,.59,a)
    head = smooth(13.85,14.92,z)
    levels = [6.5,7.7,9.25,11.44,13.47,14.4]
    dx = ramp(z, levels, [1.98,1.46,1.1,.43,.19,0]) - (.13 if s<0 else 0)*smooth(9,11,z)
    dy = ramp(z, levels, [-.76,-.68,-.46,-.43,-.6,0])
    dz = ramp(z, levels, [-.07,-.2,-.36,-.63,-.53,0])
    ankle = smooth(7.85,5.05,z)
    x += s*dx*arm + (.22 if s<0 else .08)*ankle + .04*smooth(6,10,z)
    y += dy*arm - .59*head - (.42 if s<0 else 1.24)*ankle
    y -= .29*smooth(10,13.45,z)*(1-head)*(1-arm)
    z += dz*arm - .39*smooth(0,5.5,z)*smooth(9.5,5.5,z) - .47*smooth(10,13.35,z)*(1-head)*(1-arm)
    trunk = chain(z, [('Hips',), ('Spine02',9.55,11.2), ('Spine01',10.95,12.12),
                      ('Spine',11.8,13.13), ('neck',13.03,14.23), ('Head',13.75,14.68)])
    legs = chain(z, [(side+'ToeBase',), (side+'Foot',.12,.63),
                     (side+'Leg',.65,1.73), (side+'UpLeg',4.22,5.71)])
    if z < 1.4:
        legs = blend(legs, {side+'Foot':1}, smooth(-1.64,-.77,y))
    arms = chain(z, [(side+'Hand',), (side+'ForeArm',8.56,9.26),
                     (side+'Arm',10.19,11.48)])
    arms = blend(arms, {side+'Shoulder':1}, smooth(1.94,1.03,abs(x))*smooth(11.68,13.18,z))
    return (x,y,z), blend(blend(trunk, legs, leg), arms, arm)


def cape_fit(x, y, z):
    # Open the wrap below the clasp and sweep its edges behind the elbows.
    hood = smooth(13.25,15.65,z)
    fall = smooth(13.38,10.1,z)
    edge = smooth(1.4,-2.35,y)
    spread = smooth(1.05,2.5,abs(x))
    x *= .88 + .11*hood + fall*(.05 + .28*edge)
    y = (1-fall)*(.86*y + .16*hood) + fall*(1.07 + .67*y + edge*(1.83-.65*spread))
    z = ramp(z,[0,10,13,15.74,17],[.76,9.95,12.96,16.42,17.69])
    shoulder = ('Left' if x > 0 else 'Right')+'Shoulder'
    collar = blend({'Spine':1}, {shoulder:1}, .82*smooth(.6,1.87,abs(x)))
    collar = blend(collar, {'neck':1}, .45*smooth(13.05,14.12,z))
    collar = blend(collar, {'Head':1}, smooth(13.41,14.98,z))
    # Bilinear weights between the three ribbons. Keep the brooch on the chest.
    u = max(-1., min(1., x/ramp(z,[1,12.6],[3.35,1.65])))
    v = max(0., min(4., (11.26-z)/2.34))
    j = min(3, floor(v))
    fabric = {}
    for strip, weight in [('C',1-abs(u)), ('L' if u>=0 else 'R',abs(u))]:
        fabric[f'Cape_{strip}{j}'] = weight*(1-(v-j))
        fabric[f'Cape_{strip}{j+1}'] = weight*(v-j)
    return (x,y,z), blend(collar, fabric, smooth(12.91,11.36,z))


def attach(rig, source, name, fit):
    with bpy.data.libraries.load(str(HERE/f'Meshy_AI_Violet_{source}_20261213_texture.blend')) as (_, target):
        target.objects = ['model']
    obj = target.objects[0]
    bpy.context.scene.collection.objects.link(obj)
    obj.name = name
    obj.data.name = source
    mat = obj.data.materials[0]
    mat.name = source
    mat.use_backface_culling = False
    for node in mat.node_tree.nodes:
        if node.type == 'TEX_IMAGE':
            image = node.image
            channel = image.name.split('.')[0].replace('texture_0', '').strip('_') or 'albedo'
            image.name = source+'_'+channel
    obj.parent = rig
    obj.matrix_world = Matrix.Identity(4)
    groups = {bone.name:obj.vertex_groups.new(name=bone.name) for bone in rig.data.bones if bone.use_deform}
    used = set()
    for vertex in obj.data.vertices:
        x, z, ny = vertex.co * 17
        vertex.co, weights = fit(x,-ny,z+8.5)
        influences = sorted(((w,k) for k,w in weights.items() if w>1e-4),reverse=True)[:4]
        total = sum(w for w,k in influences)
        assert total > .95
        for weight, key in influences:
            groups[key].add([vertex.index],weight/total,'REPLACE')
            used.add(key)
    for key in groups.keys()-used:
        obj.vertex_groups.remove(groups[key])
    obj.data.polygons.foreach_set('use_smooth', np.ones(len(obj.data.polygons),dtype=bool))
    if obj.data.has_custom_normals:
        obj.data.normals_split_custom_set([(0.,0.,0.)]*len(obj.data.loops))
    obj.data.update()
    mod = obj.modifiers.new('Armature','ARMATURE')
    mod.object = rig
    return obj


def mend_hem(cape):
    # A rectangular missing patch on the left flap of the December Wraith.
    # Bridge the two open edges using UVs from the neighbouring cloth.
    import bmesh
    mesh = bmesh.new()
    mesh.from_mesh(cape.data)
    mesh.verts.ensure_lookup_table()
    corners = [mesh.verts[i] for i in (1017,1063,1284,1265)]
    assert all(v.is_boundary and 4.9 < v.co.z < 5.6 for v in corners)
    uv = mesh.loops.layers.uv.active
    donor = next(face for face in corners[0].link_faces if len(face.verts)==4)
    values = [loop[uv].uv.copy() for loop in donor.loops]
    patch = mesh.faces.new(corners)
    patch.smooth = True
    for loop, value in zip(patch.loops,values):
        loop[uv].uv = value
    mesh.to_mesh(cape.data)
    mesh.free()


def build():
    bpy.ops.wm.open_mainfile(filepath=str(HERE/'nael_low_poly_with_animations_018.blend'), load_ui=False)
    ctx = bpy.context
    rig = bpy.data.objects['Armature']
    if ctx.mode != 'OBJECT':
        bpy.ops.object.mode_set(mode='OBJECT')
    bpy.data.objects.remove(bpy.data.objects['char1'],do_unlink=True)
    for action in bpy.data.actions:
        action.use_fake_user = True
    rig.animation_data.action = None
    ctx.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    bones = rig.data.edit_bones
    group = rig.data.collections.new('Cape')
    for strip, s in [('C',0), ('L',1), ('R',-1)]:
        parent = bones['Spine']
        for j in range(5):
            bone = bones.new(f'Cape_{strip}{j}')
            bone.parent = parent
            bone.head = (s*(1.65+j*.34), 1+j*.39, 12.43-2.34*j)
            bone.tail = (s*(1.99+j*.34), 1.39+j*.39, 10.09-2.34*j)
            bone.use_connect = j>0
            group.assign(bone)
            parent = bone
    bpy.ops.object.mode_set(mode='OBJECT')
    body = attach(rig,'Riftwalker','char1',body_fit)
    cape = attach(rig,'Wraith','Cape',cape_fit)
    mend_hem(cape)
    return rig,body,cape


def export(rig,body,cape,output):
    bpy.ops.object.select_all(action='DESELECT')
    for obj in (rig,body,cape):
        obj.select_set(True)
    rig.animation_data.action = None
    rig.data.pose_position = 'REST'
    rig.scale = (.1,)*3
    bpy.context.view_layer.update()
    bpy.ops.export_scene.gltf(filepath=str(output),export_format='GLB',use_selection=True,
        export_animations=False,export_def_bones=True,export_cameras=False,export_lights=False,
        export_image_format='AUTO', export_apply=False)


def prepare_view(rig):
    # Keep the action editor focused on the rig and show the two albedos
    # when opening the file in solid texture mode.
    for track in rig.animation_data.nla_tracks:
        track.mute = True
    for name in ('char1','Cape'):
        nodes = bpy.data.objects[name].data.materials[0].node_tree.nodes
        for node in nodes:
            node.select = node.type == 'TEX_IMAGE' and node.image.name.endswith('_albedo')
            if node.select:
                nodes.active = node
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)


def game_actions(rig, reference):
    # The local rest-relative transforms use the same bone axes on both sides
    # of the glTF conversion. Keep the original actions and IK version as well.
    clips = json.loads(reference.read_text())
    for name, frames in clips.items():
        action = bpy.data.actions.new('Jeu | '+name.replace('/', ' - '))
        action.use_fake_user = True
        rig.animation_data.action = action
        for bone in rig.pose.bones:
            if bone.name not in frames[0]:
                continue
            bone.rotation_mode = 'QUATERNION'
            values = np.array([frame[bone.name] for frame in frames])
            for i in range(1,len(values)):
                if np.dot(values[i,3:],values[i-1,3:]) < 0:
                    values[i,3:] *= -1
            for i, row in enumerate(values,1):
                bone.location = row[:3]
                bone.rotation_quaternion = row[3:]
                for prop in ['location','rotation_quaternion']:
                    bone.keyframe_insert(prop, frame=i, group=bone.name)
        for layer in action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    for curve in bag.fcurves:
                        for key in curve.keyframe_points:
                            key.interpolation = 'LINEAR'
    rig.animation_data.action = bpy.data.actions['Jeu | Nael_Idle_Breathe']
    rig.pose.bones['Hips']['IK_Legs'] = 0.0
    scene = bpy.context.scene
    scene.render.fps = 30
    scene.frame_start, scene.frame_end = 1, len(clips['Nael_Idle_Breathe'])
    scene.frame_set(1)
    rig.show_in_front = False
    prepare_view(rig)
    for area in bpy.context.screen.areas:
        if area.type == 'VIEW_3D':
            space = area.spaces.active
            space.overlay.show_overlays = False
            space.shading.type = 'SOLID'
            space.shading.color_type = 'TEXTURE'
            space.region_3d.view_location = (0,0,8.8)
            space.region_3d.view_distance = 25
            space.region_3d.view_rotation = Vector((-.28,1,-.08)).to_track_quat('-Z','Y')
            space.region_3d.view_perspective = 'ORTHO'


if __name__ == '__main__':
    sys.path.insert(0,str(HERE))
    from riftwalker_glb import transfer
    reference, dest = map(Path,sys.argv[sys.argv.index('--')+1:])
    rig, body, cape = build()
    game_actions(rig,reference)
    # Discard the retired mesh's orphan textures from the backup.
    for image in list(bpy.data.images):
        if image.name.startswith('Material_1_basecolor.'):
            bpy.data.images.remove(image)
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT),compress=True)
    with tempfile.TemporaryDirectory() as folder:
        skin = Path(folder)/'skin.glb'
        export(rig,body,cape,skin)
        transfer(ASSETS/'nael.glb', skin, dest)
