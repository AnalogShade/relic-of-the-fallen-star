"""
Desert City Expander for Blender 4.x / 5.x
Adds to the desert village:
1. Dispersed individual houses surrounding the central citadel.
2. A massive perimeter city wall (ramparts) in compacted sand / rammed earth (pisé).
3. A monumental desert city gate with flanking gatehouse bastions, arched portal, and wooden gates.
4. Corner bastion towers and intermediate buttresses.
5. Natural street paths, pottery, awnings, and traditional clay bread oven (tannur).
6. Refined vigas with clear wood grain and end-grain texture.
7. Expanded desert terrain and cinematic camera angle.
"""

import bpy
import bmesh
import math
import random
import os
import sys
from mathutils import Vector, Matrix, Euler

tools_dir = r"c:\Users\Utilisateur\Documents\Dev\Jeux\Relic of the fallen star\tools"
if tools_dir not in sys.path:
    sys.path.append(tools_dir)

# -----------------------------------------------------------------------------
# 1. RETRIEVE OR CREATE COLLECTIONS & MATERIALS
# -----------------------------------------------------------------------------

def ensure_collection(name, parent_col=None):
    if name in bpy.data.collections:
        return bpy.data.collections[name]
    col = bpy.data.collections.new(name)
    if parent_col:
        parent_col.children.link(col)
    else:
        bpy.context.scene.collection.children.link(col)
    return col

def get_materials():
    mats = {}
    for name in [
        'M_Adobe_Clay', 'M_Adobe_Clay_Accent', 'M_Desert_Wood', 'M_Desert_Fabric',
        'M_Carpet_Kilim', 'M_Terracotta_Pot', 'M_Desert_Sand', 'M_Dark_Metal',
        'M_Dark_Interior', 'M_Lantern_Glow', 'M_Palm_Trunk', 'M_Palm_Leaves'
    ]:
        if name in bpy.data.materials:
            mats[name] = bpy.data.materials[name]
    return mats

# -----------------------------------------------------------------------------
# 2. REFINED WOOD MATERIAL (Visible wood grain & lighter cut end)
# -----------------------------------------------------------------------------

def refine_wood_material(mat_wood):
    """
    Improves M_Desert_Wood so that vigas ends do not look like flat black dots
    when viewed head-on from the camera, but rather realistic cut timber.
    """
    mat_wood.use_nodes = True
    nodes = mat_wood.node_tree.nodes
    links = mat_wood.node_tree.links
    nodes.clear()
    
    out = nodes.new('ShaderNodeOutputMaterial')
    bsdf = nodes.new('ShaderNodeBsdfPrincipled')
    links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])
    
    tc = nodes.new('ShaderNodeTexCoord')
    map_wood = nodes.new('ShaderNodeMapping')
    map_wood.inputs['Scale'].default_value = (5.0, 5.0, 0.8)
    links.new(tc.outputs['Object'], map_wood.inputs['Vector'])
    
    noise = nodes.new('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value = 8.0
    noise.inputs['Detail'].default_value = 5.0
    noise.inputs['Roughness'].default_value = 0.7
    links.new(map_wood.outputs['Vector'], noise.inputs['Vector'])
    
    # Warm rich timber tones - lighter end highlights so it doesn't look black
    ramp = nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (0.24, 0.15, 0.09, 1.0) # Deep warm brown cedar
    ramp.color_ramp.elements.new(0.45)
    ramp.color_ramp.elements[1].color = (0.38, 0.26, 0.17, 1.0) # Weathered desert timber
    ramp.color_ramp.elements[2].position = 1.0
    ramp.color_ramp.elements[2].color = (0.52, 0.40, 0.28, 1.0) # Light cut wood highlight
    links.new(noise.outputs['Fac'], ramp.inputs['Fac'])
    links.new(ramp.outputs['Color'], bsdf.inputs['Base Color'])
    
    bsdf.inputs['Roughness'].default_value = 0.82
    
    bump = nodes.new('ShaderNodeBump')
    bump.inputs['Strength'].default_value = 0.25
    bump.inputs['Distance'].default_value = 0.05
    links.new(noise.outputs['Fac'], bump.inputs['Height'])
    links.new(bump.outputs['Normal'], bsdf.inputs['Normal'])

# -----------------------------------------------------------------------------
# 3. GEOMETRY HELPERS
# -----------------------------------------------------------------------------

def create_adobe_block(name, loc, size, collection, mat_main, parapet_h=0.75,
                       parapet_thick=0.28, crenels=True, cutout_edges=None):
    loc = Vector(loc)
    sx, sy, sz = size
    lx, ly, lz = loc
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector((sx, sy, sz)), verts=bm.verts)
    
    half_x = sx / 2.0
    half_y = sy / 2.0
    top_z = sz / 2.0
    
    if cutout_edges is None:
        cutout_edges = []
        
    parapets_defs = [
        (Vector((0, half_y - parapet_thick/2, top_z + parapet_h/2)), Vector((sx, parapet_thick, parapet_h)), '+y'),
        (Vector((0, -half_y + parapet_thick/2, top_z + parapet_h/2)), Vector((sx, parapet_thick, parapet_h)), '-y'),
        (Vector((half_x - parapet_thick/2, 0, top_z + parapet_h/2)), Vector((parapet_thick, sy - parapet_thick*2, parapet_h)), '+x'),
        (Vector((-half_x + parapet_thick/2, 0, top_z + parapet_h/2)), Vector((parapet_thick, sy - parapet_thick*2, parapet_h)), '-x'),
    ]
    
    for offset, p_dims, tag in parapets_defs:
        if tag in cutout_edges:
            continue
        p_bm = bmesh.new()
        bmesh.ops.create_cube(p_bm, size=1.0)
        bmesh.ops.scale(p_bm, vec=p_dims, verts=p_bm.verts)
        bmesh.ops.translate(p_bm, vec=offset, verts=p_bm.verts)
        for v in p_bm.verts:
            bm.verts.new(v.co)
        p_bm.free()
        
    if crenels:
        c_h = parapet_h * 0.45
        c_w = parapet_thick * 1.2
        corner_pts = [
            Vector((half_x - c_w/2, half_y - c_w/2, top_z + parapet_h + c_h/2)),
            Vector((-half_x + c_w/2, half_y - c_w/2, top_z + parapet_h + c_h/2)),
            Vector((half_x - c_w/2, -half_y + c_w/2, top_z + parapet_h + c_h/2)),
            Vector((-half_x + c_w/2, -half_y + c_w/2, top_z + parapet_h + c_h/2)),
        ]
        for cp in corner_pts:
            c_bm = bmesh.new()
            bmesh.ops.create_cube(c_bm, size=1.0)
            bmesh.ops.scale(c_bm, vec=Vector((c_w, c_w, c_h)), verts=c_bm.verts)
            bmesh.ops.translate(c_bm, vec=cp, verts=c_bm.verts)
            for v in c_bm.verts:
                bm.verts.new(v.co)
            c_bm.free()
            
    bm.verts.ensure_lookup_table()
    bm.to_mesh(mesh)
    bm.free()
    
    obj.location = Vector((lx, ly, lz + sz/2.0))
    obj.data.materials.append(mat_main)
    
    bev = obj.modifiers.new(name="Adobe_Bevel", type='BEVEL')
    bev.width = 0.08
    bev.segments = 2
    bev.profile = 0.7
    bev.limit_method = 'ANGLE'
    bev.angle_limit = math.radians(35)
    return obj

def create_vigas_row(name_prefix, start_pos, end_pos, count, z_offset,
                     protrusion_dir, protrusion_len, radius, collection, mat_wood):
    vigas_objs = []
    p_dir = protrusion_dir.normalized()
    beam_length = protrusion_len + 0.7
    
    for i in range(count):
        t = i / max(1, count - 1) if count > 1 else 0.5
        pos = start_pos.lerp(end_pos, t)
        pos.z += z_offset
        center = pos + p_dir * (protrusion_len / 2.0 - 0.25)
        
        r = radius * random.uniform(0.92, 1.12)
        bl = beam_length * random.uniform(0.95, 1.08)
        
        mesh = bpy.data.meshes.new(f"{name_prefix}_viga_{i}_Mesh")
        obj = bpy.data.objects.new(f"{name_prefix}_viga_{i}", mesh)
        collection.objects.link(obj)
        
        bm = bmesh.new()
        bmesh.ops.create_cone(
            bm,
            cap_ends=True,
            cap_tris=False,
            segments=12,
            radius1=r,
            radius2=r * 0.92,
            depth=bl
        )
        bm.to_mesh(mesh)
        bm.free()
        
        obj.location = center
        rot_quat = Vector((0, 0, 1)).rotation_difference(p_dir)
        euler = rot_quat.to_euler()
        # Slight pitch so log silhouette is visible even from front
        euler.x += math.radians(random.uniform(-2.0, 2.0))
        euler.y += math.radians(random.uniform(-1.5, 1.5))
        obj.rotation_euler = euler
        
        obj.data.materials.append(mat_wood)
        vigas_objs.append(obj)
    return vigas_objs

def create_arched_opening(name, loc, rot_z, width, height, depth, collection,
                          mat_frame, mat_interior, with_wood_lintel=True,
                          with_mashrabiya=True, mat_wood=None):
    loc = Vector(loc)
    obj_main = bpy.data.objects.new(name, bpy.data.meshes.new(name + "_Mesh"))
    collection.objects.link(obj_main)
    bm = bmesh.new()
    
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector((width, depth, height)), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector((0, 0, height/2.0)), verts=bm.verts)
    bm.to_mesh(obj_main.data)
    bm.free()
    
    obj_main.location = loc
    obj_main.rotation_euler.z = rot_z
    obj_main.data.materials.append(mat_interior)
    
    if with_wood_lintel and mat_wood:
        l_mesh = bpy.data.meshes.new(name + "_Lintel_Mesh")
        l_obj = bpy.data.objects.new(name + "_Lintel", l_mesh)
        collection.objects.link(l_obj)
        l_bm = bmesh.new()
        bmesh.ops.create_cube(l_bm, size=1.0)
        bmesh.ops.scale(l_bm, vec=Vector((width * 1.38, depth * 1.25, 0.22)), verts=l_bm.verts)
        l_bm.to_mesh(l_mesh)
        l_bm.free()
        
        l_offset = Vector((0, 0, height + 0.11))
        l_offset.rotate(Euler((0, 0, rot_z)))
        l_obj.location = loc + l_offset
        l_obj.rotation_euler.z = rot_z
        l_obj.data.materials.append(mat_wood)
        
    return obj_main

def create_wooden_door(name, loc, rot_z, width, height, collection, mat_wood, mat_metal):
    loc = Vector(loc)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    bm = bmesh.new()
    
    plank_count = 4
    plank_w = width / plank_count
    thickness = 0.09
    
    for i in range(plank_count):
        px = -width/2.0 + (i + 0.5) * plank_w
        p_bm = bmesh.new()
        bmesh.ops.create_cube(p_bm, size=1.0)
        bmesh.ops.scale(p_bm, vec=Vector((plank_w * 0.96, thickness, height)), verts=p_bm.verts)
        bmesh.ops.translate(p_bm, vec=Vector((px, 0, height/2.0)), verts=p_bm.verts)
        for v in p_bm.verts:
            bm.verts.new(v.co)
        p_bm.free()
        
    for bz in [height * 0.25, height * 0.75]:
        b_bm = bmesh.new()
        bmesh.ops.create_cube(b_bm, size=1.0)
        bmesh.ops.scale(b_bm, vec=Vector((width * 0.92, thickness * 0.6, 0.16)), verts=b_bm.verts)
        bmesh.ops.translate(b_bm, vec=Vector((0, -thickness * 0.7, bz)), verts=b_bm.verts)
        for v in b_bm.verts:
            bm.verts.new(v.co)
        b_bm.free()
        
    bm.verts.ensure_lookup_table()
    bm.to_mesh(mesh)
    bm.free()
    
    obj.location = loc
    obj.rotation_euler.z = rot_z
    obj.data.materials.append(mat_wood)
    
    ring_mesh = bpy.data.meshes.new(name + "_Ring_Mesh")
    ring_obj = bpy.data.objects.new(name + "_Ring", ring_mesh)
    collection.objects.link(ring_obj)
    rbm = bmesh.new()
    bmesh.ops.create_cone(rbm, cap_ends=True, segments=8, radius1=0.045, radius2=0.045, depth=0.06)
    rbm.to_mesh(ring_mesh)
    rbm.free()
    
    ring_offset = Vector((width * 0.28, -thickness, height * 0.5))
    ring_offset.rotate(Euler((0, 0, rot_z)))
    ring_obj.location = loc + ring_offset
    ring_obj.rotation_euler.x = math.radians(90)
    ring_obj.data.materials.append(mat_metal)
    return obj

def create_tannur_oven(name, loc, collection, mat_adobe):
    """Creates a traditional desert clay dome bread oven (Tannur)."""
    loc = Vector(loc)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    bm = bmesh.new()
    
    # Base cylinder
    bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.7, radius2=0.6, depth=0.45)
    bmesh.ops.translate(bm, vec=Vector((0, 0, 0.225)), verts=bm.verts)
    
    # Dome top
    dbm = bmesh.new()
    bmesh.ops.create_uvsphere(dbm, u_segments=12, v_segments=8, radius=0.6)
    del_verts = [v for v in dbm.verts if v.co.z < 0]
    bmesh.ops.delete(dbm, geom=del_verts, context='VERTS')
    bmesh.ops.translate(dbm, vec=Vector((0, 0, 0.45)), verts=dbm.verts)
    for v in dbm.verts:
        bm.verts.new(v.co)
    dbm.free()
    
    # Mouth cutout arch
    mbm = bmesh.new()
    bmesh.ops.create_cube(mbm, size=1.0)
    bmesh.ops.scale(mbm, vec=Vector((0.35, 0.4, 0.35)), verts=mbm.verts)
    bmesh.ops.translate(mbm, vec=Vector((0, -0.45, 0.3)), verts=mbm.verts)
    for v in mbm.verts:
        bm.verts.new(v.co)
    mbm.free()
    
    bm.to_mesh(mesh)
    bm.free()
    obj.location = loc
    obj.data.materials.append(mat_adobe)
    return obj

# -----------------------------------------------------------------------------
# 4. CITY WALL (RAMPARTS) & MONUMENTAL GATE BUILDER
# -----------------------------------------------------------------------------

def build_city_ramparts(col_walls, mats):
    """
    Builds the massive perimeter rammed-earth / compacted sand city wall
    with monumental gate, corner bastions, buttresses, and battlements.
    """
    mat_adobe = mats['M_Adobe_Clay']
    mat_accent = mats['M_Adobe_Clay_Accent']
    mat_wood = mats['M_Desert_Wood']
    mat_metal = mats['M_Dark_Metal']
    mat_interior = mats['M_Dark_Interior']
    mat_glow = mats['M_Lantern_Glow']
    
    # Wall dimensions
    w_thick_base = 1.6
    w_thick_top = 1.2
    w_height = 5.2
    parapet_h = 1.1
    merlon_w = 0.8
    
    # Perimeter extents
    x_min, x_max = -25.0, 25.0
    y_min, y_max = -20.0, 22.0
    
    # -------------------------------------------------------------------------
    # A. FOUR CORNER BASTION TOWERS
    # -------------------------------------------------------------------------
    corner_bastions = [
        ("Bastion_SW", Vector((x_min, y_min, 0.0))),
        ("Bastion_SE", Vector((x_max, y_min, 0.0))),
        ("Bastion_NW", Vector((x_min, y_max, 0.0))),
        ("Bastion_NE", Vector((x_max, y_max, 0.0))),
    ]
    
    for b_name, b_pos in corner_bastions:
        # High fortified corner tower (4.4m x 4.4m, height 7.5m)
        create_adobe_block(
            b_name,
            loc=b_pos,
            size=(4.4, 4.4, 7.5),
            collection=col_walls,
            mat_main=mat_adobe,
            parapet_h=parapet_h,
            parapet_thick=0.35,
            crenels=True
        )
        # Horizontal vigas on exterior faces of each corner bastion
        for f_dir in [Vector((0, -1, 0)), Vector((-1, 0, 0)), Vector((0, 1, 0)), Vector((1, 0, 0))]:
            create_vigas_row(
                f"{b_name}_viga",
                start_pos=b_pos - Vector((-f_dir.y, f_dir.x, 0)) * 1.5,
                end_pos=b_pos + Vector((-f_dir.y, f_dir.x, 0)) * 1.5,
                count=4,
                z_offset=7.1,
                protrusion_dir=f_dir,
                protrusion_len=0.75,
                radius=0.095,
                collection=col_walls,
                mat_wood=mat_wood
            )
            
    # -------------------------------------------------------------------------
    # B. MONUMENTAL CITY GATE (BAB AL-MADINA)
    # Centered on South Wall at Y = -20.0
    # -------------------------------------------------------------------------
    gate_center_x = 0.0
    gate_y = y_min
    gate_w = 4.2       # portal width
    tower_w = 4.0      # flanking tower width
    tower_d = 4.6      # flanking tower depth
    tower_h = 8.5      # flanking tower height
    
    # 1. Left Gate Bastion Tower (West)
    create_adobe_block(
        "Monumental_Gate_Tower_West",
        loc=Vector((gate_center_x - gate_w/2 - tower_w/2, gate_y - 0.3, 0.0)),
        size=(tower_w, tower_d, tower_h),
        collection=col_walls,
        mat_main=mat_adobe,
        parapet_h=parapet_h,
        parapet_thick=0.35,
        crenels=True
    )
    # 2. Right Gate Bastion Tower (East)
    create_adobe_block(
        "Monumental_Gate_Tower_East",
        loc=Vector((gate_center_x + gate_w/2 + tower_w/2, gate_y - 0.3, 0.0)),
        size=(tower_w, tower_d, tower_h),
        collection=col_walls,
        mat_main=mat_adobe,
        parapet_h=parapet_h,
        parapet_thick=0.35,
        crenels=True
    )
    
    # Projecting horizontal vigas on the two gate towers
    for tw_sign, tw_tag in [(-1, "West"), (1, "East")]:
        tw_x = gate_center_x + tw_sign * (gate_w/2 + tower_w/2)
        create_vigas_row(
            f"Vigas_GateTower_{tw_tag}",
            start_pos=Vector((tw_x - tower_w * 0.38, gate_y - tower_d/2 - 0.3, 0)),
            end_pos=Vector((tw_x + tower_w * 0.38, gate_y - tower_d/2 - 0.3, 0)),
            count=5,
            z_offset=8.1,
            protrusion_dir=Vector((0, -1, 0)),
            protrusion_len=0.85,
            radius=0.10,
            collection=col_walls,
            mat_wood=mat_wood
        )
        
    # 3. Gate Archway Spanning Bridge (Connecting the two gate towers)
    # Spans from -gate_w/2 to +gate_w/2, height above portal: Z = 5.2m to 7.8m
    bridge_mesh = bpy.data.meshes.new("Monumental_Gate_Arch_Mesh")
    bridge_obj = bpy.data.objects.new("Monumental_Gate_Arch", bridge_mesh)
    col_walls.objects.link(bridge_obj)
    
    abm = bmesh.new()
    # Lintel block over the arch
    arch_block_h = 2.6
    bmesh.ops.create_cube(abm, size=1.0)
    bmesh.ops.scale(abm, vec=Vector((gate_w * 1.1, tower_d * 0.9, arch_block_h)), verts=abm.verts)
    bmesh.ops.translate(abm, vec=Vector((gate_center_x, gate_y - 0.3, 5.2 + arch_block_h / 2.0)), verts=abm.verts)
    
    # Parapet on the gate bridge
    p_bm = bmesh.new()
    bmesh.ops.create_cube(p_bm, size=1.0)
    bmesh.ops.scale(p_bm, vec=Vector((gate_w * 1.1, 0.35, parapet_h)), verts=p_bm.verts)
    bmesh.ops.translate(p_bm, vec=Vector((gate_center_x, gate_y - tower_d/2 * 0.9 - 0.3, 5.2 + arch_block_h + parapet_h/2.0)), verts=p_bm.verts)
    for v in p_bm.verts:
        abm.verts.new(v.co)
    p_bm.free()
    
    abm.to_mesh(bridge_mesh)
    abm.free()
    bridge_obj.data.materials.append(mat_adobe)
    
    bev = bridge_obj.modifiers.new("Bridge_Bevel", 'BEVEL')
    bev.width = 0.08
    bev.segments = 2
    
    # 4. Monumental Portal Arch opening cutout & frame
    create_arched_opening(
        "Monumental_Gate_Portal_Arch",
        loc=Vector((gate_center_x, gate_y - 0.45, 0.0)),
        rot_z=0.0,
        width=3.6,
        height=5.0,
        depth=tower_d * 0.95,
        collection=col_walls,
        mat_frame=mat_accent,
        mat_interior=mat_interior,
        with_wood_lintel=True,
        with_mashrabiya=False,
        mat_wood=mat_wood
    )
    
    # 5. Grand Reinforced Wooden Double Doors (slightly ajar!)
    # Left door half open
    create_wooden_door(
        "Monumental_Door_Left",
        loc=Vector((gate_center_x - 1.6, gate_y - 0.2, 0.0)),
        rot_z=math.radians(-25),
        width=1.75,
        height=4.6,
        collection=col_walls,
        mat_wood=mat_wood,
        mat_metal=mat_metal
    )
    # Right door half open
    create_wooden_door(
        "Monumental_Door_Right",
        loc=Vector((gate_center_x + 1.6, gate_y - 0.2, 0.0)),
        rot_z=math.radians(25),
        width=1.75,
        height=4.6,
        collection=col_walls,
        mat_wood=mat_wood,
        mat_metal=mat_metal
    )
    
    # 6. Large Iron Lanterns flanking the monumental gate
    for l_sign, l_name in [(-1, "Left"), (1, "Right")]:
        lx = gate_center_x + l_sign * (gate_w/2 + 0.6)
        mesh_l = bpy.data.meshes.new(f"Gate_Lantern_{l_name}_Mesh")
        obj_l = bpy.data.objects.new(f"Gate_Lantern_{l_name}", mesh_l)
        col_walls.objects.link(obj_l)
        lbm = bmesh.new()
        bmesh.ops.create_cone(lbm, cap_ends=True, segments=6, radius1=0.18, radius2=0.12, depth=0.48)
        lbm.to_mesh(mesh_l)
        lbm.free()
        obj_l.location = Vector((lx, gate_y - tower_d/2 - 0.4, 3.2))
        obj_l.data.materials.append(mat_metal)
        
        # Point light
        pl_data = bpy.data.lights.new(name=f"Gate_Lantern_{l_name}_Light", type='POINT')
        pl_data.energy = 45.0
        pl_data.color = (1.0, 0.72, 0.28)
        pl_data.shadow_soft_size = 0.35
        pl_obj = bpy.data.objects.new(name=f"Gate_Lantern_{l_name}_Obj", object_data=pl_data)
        col_walls.objects.link(pl_obj)
        pl_obj.location = obj_l.location
        
    # -------------------------------------------------------------------------
    # C. WALL SECTIONS (RAMPARTS)
    # -------------------------------------------------------------------------
    
    def create_rampart_wall(name, start_xy, end_xy, has_vigas=True):
        p0 = Vector((start_xy[0], start_xy[1], 0.0))
        p1 = Vector((end_xy[0], end_xy[1], 0.0))
        delta = p1 - p0
        length = delta.length
        w_dir = delta.normalized()
        norm_dir = Vector((-w_dir.y, w_dir.x, 0.0)).normalized()
        
        center = (p0 + p1) / 2.0
        
        mesh = bpy.data.meshes.new(name + "_Mesh")
        obj = bpy.data.objects.new(name, mesh)
        col_walls.objects.link(obj)
        
        bm = bmesh.new()
        # Wall base (battered: slightly wider at bottom)
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=Vector((length, w_thick_base, w_height)), verts=bm.verts)
        bmesh.ops.translate(bm, vec=Vector((0, 0, w_height / 2.0)), verts=bm.verts)
        
        # Protective crenellated outer parapet along the exterior edge
        p_bm = bmesh.new()
        bmesh.ops.create_cube(p_bm, size=1.0)
        bmesh.ops.scale(p_bm, vec=Vector((length, 0.35, parapet_h)), verts=p_bm.verts)
        # Position parapet along outer edge (in norm_dir direction)
        bmesh.ops.translate(p_bm, vec=Vector((0, -w_thick_base/2.0 + 0.18, w_height + parapet_h / 2.0)), verts=p_bm.verts)
        for v in p_bm.verts:
            bm.verts.new(v.co)
        p_bm.free()
        
        bm.verts.ensure_lookup_table()
        bm.to_mesh(mesh)
        bm.free()
        
        obj.location = center
        obj.rotation_euler.z = math.atan2(w_dir.y, w_dir.x)
        obj.data.materials.append(mat_adobe)
        
        bev = obj.modifiers.new("Wall_Bevel", 'BEVEL')
        bev.width = 0.08
        bev.segments = 2
        
        # Add projecting horizontal vigas along the exterior face below parapet
        if has_vigas:
            viga_count = max(3, int(length / 2.0))
            create_vigas_row(
                name + "_vigas",
                start_pos=p0 - norm_dir * (w_thick_base/2.0),
                end_pos=p1 - norm_dir * (w_thick_base/2.0),
                count=viga_count,
                z_offset=w_height - 0.25,
                protrusion_dir=-norm_dir,
                protrusion_len=0.75,
                radius=0.095,
                collection=col_walls,
                mat_wood=mat_wood
            )
            
        return obj

    # 1. South Wall - West Wing (from SW Bastion to Gate Tower West)
    create_rampart_wall("Wall_South_West", (x_min + 2.2, y_min), (gate_center_x - gate_w/2 - tower_w, y_min))
    
    # 2. South Wall - East Wing (from Gate Tower East to SE Bastion)
    create_rampart_wall("Wall_South_East", (gate_center_x + gate_w/2 + tower_w, y_min), (x_max - 2.2, y_min))
    
    # 3. West Wall (from SW Bastion to NW Bastion)
    create_rampart_wall("Wall_West", (x_min, y_min + 2.2), (x_min, y_max - 2.2))
    
    # 4. East Wall (from SE Bastion to NE Bastion)
    create_rampart_wall("Wall_East", (x_max, y_min + 2.2), (x_max, y_max - 2.2))
    
    # 5. North Wall (from NW Bastion to NE Bastion)
    create_rampart_wall("Wall_North", (x_min + 2.2, y_max), (x_max - 2.2, y_max))
    
    # Central Observation Bastion on North Wall
    create_adobe_block(
        "Bastion_North_Center",
        loc=Vector((0.0, y_max, 0.0)),
        size=(4.2, 4.0, 7.2),
        collection=col_walls,
        mat_main=mat_adobe,
        parapet_h=parapet_h,
        parapet_thick=0.35,
        crenels=True
    )
    create_vigas_row(
        "Bastion_North_vigas",
        start_pos=Vector((-1.6, y_max + 2.0, 0)),
        end_pos=Vector((1.6, y_max + 2.0, 0)),
        count=4,
        z_offset=6.8,
        protrusion_dir=Vector((0, 1, 0)),
        protrusion_len=0.75,
        radius=0.095,
        collection=col_walls,
        mat_wood=mat_wood
    )
    
    # Wall Buttresses (Reinforcements every 8 meters)
    buttress_coords = [
        # West Wall exterior buttresses
        (Vector((x_min - 0.5, -7.0, 0)), Vector((0.8, 1.4, 4.6))),
        (Vector((x_min - 0.5, 7.0, 0)), Vector((0.8, 1.4, 4.6))),
        # East Wall exterior buttresses
        (Vector((x_max + 0.5, -7.0, 0)), Vector((0.8, 1.4, 4.6))),
        (Vector((x_max + 0.5, 7.0, 0)), Vector((0.8, 1.4, 4.6))),
        # North Wall exterior buttresses
        (Vector((-11.0, y_max + 0.5, 0)), Vector((1.4, 0.8, 4.6))),
        (Vector((11.0, y_max + 0.5, 0)), Vector((1.4, 0.8, 4.6))),
    ]
    for i, (b_loc, b_sz) in enumerate(buttress_coords):
        create_adobe_block(
            f"Wall_Buttress_{i}",
            loc=b_loc,
            size=b_sz,
            collection=col_walls,
            mat_main=mat_accent,
            parapet_h=0.0,
            crenels=False
        )

# -----------------------------------------------------------------------------
# 5. DISPERSED INDIVIDUAL HOUSES (SURROUNDING CENTRAL CITADEL)
# -----------------------------------------------------------------------------

def build_dispersed_houses(col_houses, mats):
    """
    Builds distinct individual dwellings scattered around the central complex:
    - House 1: West 2-tier residential house with external clay stairs
    - House 2: South-West merchant house along the entrance avenue
    - House 3: South-East family house with outdoor clay bread oven (tannur)
    - House 4: East residential house with rooftop wooden pergola
    - House 5: North-East artisan workshop dwelling
    """
    mat_adobe = mats['M_Adobe_Clay']
    mat_accent = mats['M_Adobe_Clay_Accent']
    mat_wood = mats['M_Desert_Wood']
    mat_fabric = mats['M_Desert_Fabric']
    mat_metal = mats['M_Dark_Metal']
    mat_interior = mats['M_Dark_Interior']
    mat_pot = mats['M_Terracotta_Pot']
    
    # -------------------------------------------------------------------------
    # HOUSE 1: West Residential Dwelling (Pos: X = -14.0, Y = -1.0)
    # -------------------------------------------------------------------------
    # Ground floor block
    create_adobe_block(
        "House_West_Ground",
        loc=Vector((-14.0, -1.0, 0.0)),
        size=(5.0, 4.5, 3.6),
        collection=col_houses,
        mat_main=mat_adobe,
        parapet_h=0.75,
        cutout_edges=['-y']
    )
    # Upper room on terrace (Tier 2)
    create_adobe_block(
        "House_West_Upper",
        loc=Vector((-14.2, 0.2, 3.6)),
        size=(3.4, 3.0, 2.8),
        collection=col_houses,
        mat_main=mat_adobe,
        parapet_h=0.65
    )
    # Protruding Vigas
    create_vigas_row(
        "Vigas_House_West_G",
        start_pos=Vector((-16.2, -3.28, 0)),
        end_pos=Vector((-11.8, -3.28, 0)),
        count=5,
        z_offset=3.35,
        protrusion_dir=Vector((0, -1, 0)),
        protrusion_len=0.75,
        radius=0.09,
        collection=col_houses,
        mat_wood=mat_wood
    )
    create_vigas_row(
        "Vigas_House_West_U",
        start_pos=Vector((-15.6, -1.32, 0)),
        end_pos=Vector((-12.8, -1.32, 0)),
        count=4,
        z_offset=6.15,
        protrusion_dir=Vector((0, -1, 0)),
        protrusion_len=0.70,
        radius=0.085,
        collection=col_houses,
        mat_wood=mat_wood
    )
    # Door & Windows
    create_wooden_door("Door_House_West", loc=Vector((-13.2, -3.28, 0.0)), rot_z=0.0, width=1.1, height=2.2, collection=col_houses, mat_wood=mat_wood, mat_metal=mat_metal)
    create_arched_opening("Window_House_West_1", loc=Vector((-15.2, -3.28, 1.4)), rot_z=0.0, width=0.8, height=1.1, depth=0.4, collection=col_houses, mat_frame=mat_accent, mat_interior=mat_interior, with_wood_lintel=True, mat_wood=mat_wood)
    create_arched_opening("Window_House_West_Upper", loc=Vector((-14.2, -1.32, 4.6)), rot_z=0.0, width=0.75, height=1.0, depth=0.4, collection=col_houses, mat_frame=mat_accent, mat_interior=mat_interior, with_wood_lintel=True, mat_wood=mat_wood)
    
    # -------------------------------------------------------------------------
    # HOUSE 2: South-West Merchant House (Pos: X = -10.5, Y = -9.5)
    # Near entrance avenue, with open shop counter & fabric awning
    # -------------------------------------------------------------------------
    create_adobe_block(
        "House_SW_Merchant",
        loc=Vector((-10.5, -9.5, 0.0)),
        size=(4.8, 4.2, 3.5),
        collection=col_houses,
        mat_main=mat_adobe,
        parapet_h=0.75
    )
    create_vigas_row(
        "Vigas_House_SW",
        start_pos=Vector((-12.6, -11.62, 0)),
        end_pos=Vector((-8.4, -11.62, 0)),
        count=5,
        z_offset=3.25,
        protrusion_dir=Vector((0, -1, 0)),
        protrusion_len=0.75,
        radius=0.09,
        collection=col_houses,
        mat_wood=mat_wood
    )
    # Shop stall counter
    stall_mesh = bpy.data.meshes.new("Shop_Counter_Mesh")
    stall_obj = bpy.data.objects.new("Shop_Counter", stall_mesh)
    col_houses.objects.link(stall_obj)
    sbm = bmesh.new()
    bmesh.ops.create_cube(sbm, size=1.0)
    bmesh.ops.scale(sbm, vec=Vector((2.2, 0.8, 0.9)), verts=sbm.verts)
    bmesh.ops.translate(sbm, vec=Vector((-9.8, -12.1, 0.45)), verts=sbm.verts)
    sbm.to_mesh(stall_mesh)
    sbm.free()
    stall_obj.data.materials.append(mat_adobe)
    
    # Striped sunshade over counter
    from create_desert_village import create_fabric_awning
    create_fabric_awning(
        "Awning_Merchant_Stall",
        corners=[
            Vector((-11.2, -13.0, 2.5)),
            Vector((-8.4, -13.0, 2.5)),
            Vector((-8.4, -11.6, 3.2)),
            Vector((-11.2, -11.6, 3.2)),
        ],
        sag=0.18,
        collection=col_houses,
        mat_fabric=mat_fabric
    )
    # Merchant door & pots
    create_wooden_door("Door_Merchant", loc=Vector((-12.2, -11.62, 0.0)), rot_z=0.0, width=1.1, height=2.2, collection=col_houses, mat_wood=mat_wood, mat_metal=mat_metal)
    from create_desert_village import create_terracotta_pot
    create_terracotta_pot("Pot_Merchant_1", loc=Vector((-9.0, -12.2, 0.9)), scale=0.7, collection=col_houses, mat_pot=mat_pot)
    create_terracotta_pot("Pot_Merchant_2", loc=Vector((-10.2, -12.2, 0.9)), scale=0.6, collection=col_houses, mat_pot=mat_pot)
    create_terracotta_pot("Pot_Merchant_Ground", loc=Vector((-8.0, -12.4, 0.0)), scale=1.1, collection=col_houses, mat_pot=mat_pot)
    
    # -------------------------------------------------------------------------
    # HOUSE 3: South-East Family Dwelling with Tannur Bread Oven (Pos: X = +10.5, Y = -9.5)
    # -------------------------------------------------------------------------
    create_adobe_block(
        "House_SE_Family",
        loc=Vector((10.5, -9.5, 0.0)),
        size=(5.0, 4.4, 3.6),
        collection=col_houses,
        mat_main=mat_adobe,
        parapet_h=0.75
    )
    create_vigas_row(
        "Vigas_House_SE",
        start_pos=Vector((8.3, -11.72, 0)),
        end_pos=Vector((12.7, -11.72, 0)),
        count=5,
        z_offset=3.35,
        protrusion_dir=Vector((0, -1, 0)),
        protrusion_len=0.75,
        radius=0.09,
        collection=col_houses,
        mat_wood=mat_wood
    )
    create_wooden_door("Door_House_SE", loc=Vector((9.6, -11.72, 0.0)), rot_z=0.0, width=1.15, height=2.2, collection=col_houses, mat_wood=mat_wood, mat_metal=mat_metal)
    create_arched_opening("Window_House_SE", loc=Vector((11.8, -11.72, 1.4)), rot_z=0.0, width=0.8, height=1.1, depth=0.4, collection=col_houses, mat_frame=mat_accent, mat_interior=mat_interior, with_wood_lintel=True, mat_wood=mat_wood)
    
    # Outdoor clay bread oven (Tannur) beside house
    create_tannur_oven("Tannur_Oven_SE", loc=Vector((13.6, -10.5, 0.0)), collection=col_houses, mat_adobe=mat_accent)
    create_terracotta_pot("Pot_Tannur_Water", loc=Vector((13.6, -9.2, 0.0)), scale=1.05, collection=col_houses, mat_pot=mat_pot)
    
    # -------------------------------------------------------------------------
    # HOUSE 4: East Stately House with Rooftop Pergola (Pos: X = +14.5, Y = 0.5)
    # -------------------------------------------------------------------------
    create_adobe_block(
        "House_East_Stately",
        loc=Vector((14.5, 0.5, 0.0)),
        size=(5.4, 4.8, 3.8),
        collection=col_houses,
        mat_main=mat_adobe,
        parapet_h=0.75
    )
    create_vigas_row(
        "Vigas_House_East",
        start_pos=Vector((12.0, -1.92, 0)),
        end_pos=Vector((17.0, -1.92, 0)),
        count=6,
        z_offset=3.55,
        protrusion_dir=Vector((0, -1, 0)),
        protrusion_len=0.75,
        radius=0.09,
        collection=col_houses,
        mat_wood=mat_wood
    )
    create_wooden_door("Door_House_East", loc=Vector((13.5, -1.92, 0.0)), rot_z=0.0, width=1.2, height=2.3, collection=col_houses, mat_wood=mat_wood, mat_metal=mat_metal)
    create_arched_opening("Window_House_East_1", loc=Vector((15.8, -1.92, 1.5)), rot_z=0.0, width=0.85, height=1.2, depth=0.42, collection=col_houses, mat_frame=mat_accent, mat_interior=mat_interior, with_wood_lintel=True, mat_wood=mat_wood)
    
    # Rooftop timber pergola
    from create_desert_village import create_wooden_pergola, create_wooden_ladder
    create_wooden_pergola("Pergola_House_East", loc=Vector((14.5, 0.5, 3.8)), size=(3.4, 2.6, 2.1), collection=col_houses, mat_wood=mat_wood)
    # Ladder to roof
    create_wooden_ladder("Ladder_House_East", bottom_pos=Vector((17.5, -1.0, 0.0)), top_pos=Vector((17.0, 0.2, 3.8)), width=0.55, collection=col_houses, mat_wood=mat_wood)
    
    # -------------------------------------------------------------------------
    # HOUSE 5: North-East Potter Workshop (Pos: X = +8.0, Y = +11.5)
    # Behind the citadel
    # -------------------------------------------------------------------------
    create_adobe_block(
        "House_NE_Potter",
        loc=Vector((8.0, 11.5, 0.0)),
        size=(4.8, 4.2, 3.4),
        collection=col_houses,
        mat_main=mat_adobe,
        parapet_h=0.70
    )
    create_vigas_row(
        "Vigas_House_NE",
        start_pos=Vector((5.8, 9.38, 0)),
        end_pos=Vector((10.2, 9.38, 0)),
        count=5,
        z_offset=3.15,
        protrusion_dir=Vector((0, -1, 0)),
        protrusion_len=0.75,
        radius=0.09,
        collection=col_houses,
        mat_wood=mat_wood
    )
    create_wooden_door("Door_House_NE", loc=Vector((7.2, 9.38, 0.0)), rot_z=0.0, width=1.1, height=2.1, collection=col_houses, mat_wood=mat_wood, mat_metal=mat_metal)
    create_arched_opening("Window_House_NE", loc=Vector((9.4, 9.38, 1.3)), rot_z=0.0, width=0.8, height=1.0, depth=0.4, collection=col_houses, mat_frame=mat_accent, mat_interior=mat_interior, with_wood_lintel=True, mat_wood=mat_wood)
    for pi, py in enumerate([9.0, 8.2, 7.5]):
        create_terracotta_pot(f"Pot_Potter_Row_{pi}", loc=Vector((10.8, py, 0.0)), scale=random.uniform(0.7, 1.2), collection=col_houses, mat_pot=mat_pot)

# -----------------------------------------------------------------------------
# 6. EXPAND DESERT DUNES & MAIN ENTRANCE ROADWAY
# -----------------------------------------------------------------------------

def expand_desert_terrain(col_terrain, mat_sand):
    """Rebuilds/expands desert terrain to 110m x 110m to encircle the entire walled city."""
    old_dune = bpy.data.objects.get("Desert_Dunes")
    if old_dune:
        bpy.data.objects.remove(old_dune, do_unlink=True)
        
    mesh = bpy.data.meshes.new("Desert_Dunes_Large_Mesh")
    obj = bpy.data.objects.new("Desert_Dunes_Large", mesh)
    col_terrain.objects.link(obj)
    
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=50, y_segments=50, size=55.0) # 110m x 110m
    
    for v in bm.verts:
        # Distance from city center
        d_center = math.sqrt(v.co.x**2 + v.co.y**2)
        
        # Soft dunes in outer desert
        dune_h = math.sin(v.co.x * 0.08) * 1.4 + math.cos(v.co.y * 0.06) * 1.6
        dune_h += math.sin(v.co.x * 0.03 + v.co.y * 0.04) * 2.2
        
        # Flatten inside the city walls (within radius ~26m)
        if d_center < 32.0:
            flat_factor = max(0.0, (d_center - 22.0) / 10.0)
            dune_h *= flat_factor
            
        # Entrance road cutting through the dunes from South gate into the desert
        if abs(v.co.x) < 4.5 and v.co.y < -19.0:
            road_factor = max(0.0, (abs(v.co.x) - 2.5) / 2.0)
            dune_h *= road_factor
            
        v.co.z = dune_h - 0.25
        
    bm.to_mesh(mesh)
    bm.free()
    obj.data.materials.append(mat_sand)
    for p in obj.data.polygons:
        p.use_smooth = True

# -----------------------------------------------------------------------------
# 7. MASTER EXECUTION FUNCTION
# -----------------------------------------------------------------------------

def expand_city():
    mats = get_materials()
    refine_wood_material(mats['M_Desert_Wood'])
    
    root_col = ensure_collection("Desert_Village")
    col_terrain = ensure_collection("01_Terrain_Base", root_col)
    col_houses = ensure_collection("09_Dispersed_Houses", root_col)
    col_walls = ensure_collection("10_City_Ramparts_And_Gate", root_col)
    
    # 1. Expand terrain
    expand_desert_terrain(col_terrain, mats['M_Desert_Sand'])
    
    # 2. Build Dispersed Houses
    build_dispersed_houses(col_houses, mats)
    
    # 3. Build Massive City Wall Ramparts & Monumental Gate
    build_city_ramparts(col_walls, mats)
    
    # 4. Adjust camera for panoramic view of the fortified desert city
    cam_obj = bpy.data.objects.get("Village_Hero_Camera")
    if cam_obj:
        # Move camera back outside the South gate and slightly elevated
        cam_pos = Vector((-18.0, -38.0, 15.5))
        target = Vector((0.0, -2.0, 5.0))
        cam_obj.location = cam_pos
        direction = target - cam_pos
        cam_obj.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
        cam_obj.data.lens = 32.0 # Wider lens for city panoramic grandeur
        
    # Sun light adjustment for deep desert shadows across the walls
    sun_obj = bpy.data.objects.get("Desert_Sun_Obj")
    if sun_obj:
        sun_obj.location = Vector((22.0, -30.0, 35.0))
        sun_obj.data.energy = 5.6
        
    return {
        "status": "success",
        "total_objects": len(root_col.all_objects),
        "collections": [c.name for c in root_col.children]
    }

if __name__ == "__main__":
    res = expand_city()
    print(res)
