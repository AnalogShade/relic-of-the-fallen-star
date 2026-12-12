"""
Desert Adobe Stacked Village Generator for Blender 4.x / 5.x
Creates an authentic medieval desert mudbrick / rammed-earth (pisé) terraced village
with projecting horizontal wooden beams (vigas), arched openings,
stepped multi-tier dwellings, rooftop terraces, ladders, elevated bridge,
clay amphoras, hanging woven kilim carpets, date palm trees,
striped fabric awnings, and rich procedural PBR materials.
"""

import bpy
import bmesh
import math
import random
from mathutils import Vector, Matrix, Euler

# -----------------------------------------------------------------------------
# 1. HELPERS & CLEANUP
# -----------------------------------------------------------------------------

def ensure_collection(name, parent_col=None):
    if name in bpy.data.collections:
        col = bpy.data.collections[name]
    else:
        col = bpy.data.collections.new(name)
        if parent_col:
            parent_col.children.link(col)
        else:
            bpy.context.scene.collection.children.link(col)
    return col

def clear_village_collections():
    col_name = "Desert_Village"
    if col_name in bpy.data.collections:
        root_col = bpy.data.collections[col_name]
        def remove_col(c):
            for child in list(c.children):
                remove_col(child)
            for obj in list(c.objects):
                bpy.data.objects.remove(obj, do_unlink=True)
            bpy.data.collections.remove(c)
        remove_col(root_col)

# -----------------------------------------------------------------------------
# 2. PROCEDURAL PBR MATERIALS
# -----------------------------------------------------------------------------

def get_or_create_material(name):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    return mat

def setup_all_materials():
    materials = {}
    
    # --- M_Adobe_Clay (Compacted Sand / Rammed Earth / Pisé) ---
    mat_adobe = get_or_create_material("M_Adobe_Clay")
    nodes = mat_adobe.node_tree.nodes
    links = mat_adobe.node_tree.links
    nodes.clear()
    
    out = nodes.new('ShaderNodeOutputMaterial')
    bsdf = nodes.new('ShaderNodeBsdfPrincipled')
    links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])
    
    tc = nodes.new('ShaderNodeTexCoord')
    map_adobe = nodes.new('ShaderNodeMapping')
    map_adobe.inputs['Scale'].default_value = (0.4, 0.4, 0.4)
    links.new(tc.outputs['Object'], map_adobe.inputs['Vector'])
    
    # 1. Subtle horizontal compaction layers (rammed earth formwork strata)
    wave_strata = nodes.new('ShaderNodeTexWave')
    wave_strata.wave_type = 'BANDS'
    wave_strata.bands_direction = 'Z'
    wave_strata.inputs['Scale'].default_value = 1.4
    wave_strata.inputs['Distortion'].default_value = 1.2
    wave_strata.inputs['Detail'].default_value = 2.0
    links.new(tc.outputs['Object'], wave_strata.inputs['Vector'])
    
    # 2. Organic clay color noise
    noise_col = nodes.new('ShaderNodeTexNoise')
    noise_col.inputs['Scale'].default_value = 2.2
    noise_col.inputs['Detail'].default_value = 4.0
    noise_col.inputs['Roughness'].default_value = 0.65
    links.new(map_adobe.outputs['Vector'], noise_col.inputs['Vector'])
    
    # Mix strata and noise for compacted earth tonality
    mix_earth = nodes.new('ShaderNodeMix')
    mix_earth.data_type = 'FLOAT'
    mix_earth.inputs['Factor'].default_value = 0.35
    links.new(wave_strata.outputs['Fac'], mix_earth.inputs[2]) # B
    links.new(noise_col.outputs['Fac'], mix_earth.inputs[3]) # A
    
    ramp_col = nodes.new('ShaderNodeValToRGB')
    ramp_col.color_ramp.elements[0].position = 0.0
    ramp_col.color_ramp.elements[0].color = (0.58, 0.42, 0.28, 1.0) # Deep warm compacted clay
    ramp_col.color_ramp.elements.new(0.42)
    ramp_col.color_ramp.elements[1].color = (0.75, 0.58, 0.42, 1.0) # Sun-baked sand plaster
    ramp_col.color_ramp.elements[2].position = 1.0
    ramp_col.color_ramp.elements[2].color = (0.84, 0.72, 0.56, 1.0) # Light desert dust highlight
    links.new(mix_earth.outputs['Result'], ramp_col.inputs['Fac'])
    links.new(ramp_col.outputs['Color'], bsdf.inputs['Base Color'])
    
    bsdf.inputs['Roughness'].default_value = 0.92
    bsdf.inputs['Subsurface Weight'].default_value = 0.04
    bsdf.inputs['Subsurface Radius'].default_value = (1.0, 0.55, 0.3)
    
    # Hand-plaster wave bump + fine sand grain
    bump_macro = nodes.new('ShaderNodeBump')
    bump_macro.inputs['Strength'].default_value = 0.15
    bump_macro.inputs['Distance'].default_value = 0.15
    noise_macro = nodes.new('ShaderNodeTexNoise')
    noise_macro.inputs['Scale'].default_value = 3.2
    noise_macro.inputs['Detail'].default_value = 3.0
    links.new(map_adobe.outputs['Vector'], noise_macro.inputs['Vector'])
    links.new(noise_macro.outputs['Fac'], bump_macro.inputs['Height'])
    
    bump_grain = nodes.new('ShaderNodeBump')
    bump_grain.inputs['Strength'].default_value = 0.09
    bump_grain.inputs['Distance'].default_value = 0.02
    noise_grain = nodes.new('ShaderNodeTexNoise')
    noise_grain.inputs['Scale'].default_value = 38.0
    noise_grain.inputs['Detail'].default_value = 6.0
    links.new(map_adobe.outputs['Vector'], noise_grain.inputs['Vector'])
    links.new(noise_grain.outputs['Fac'], bump_grain.inputs['Height'])
    links.new(bump_macro.outputs['Normal'], bump_grain.inputs['Normal'])
    links.new(bump_grain.outputs['Normal'], bsdf.inputs['Normal'])
    
    materials['adobe'] = mat_adobe

    # --- M_Adobe_Clay_Accent (Terracotta / Parapet trim) ---
    mat_accent = get_or_create_material("M_Adobe_Clay_Accent")
    nodes = mat_accent.node_tree.nodes
    links = mat_accent.node_tree.links
    nodes.clear()
    out = nodes.new('ShaderNodeOutputMaterial')
    bsdf = nodes.new('ShaderNodeBsdfPrincipled')
    links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])
    
    tc = nodes.new('ShaderNodeTexCoord')
    noise = nodes.new('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value = 3.5
    noise.inputs['Detail'].default_value = 4.0
    links.new(tc.outputs['Object'], noise.inputs['Vector'])
    
    ramp = nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (0.46, 0.28, 0.17, 1.0) # Burnt terracotta
    ramp.color_ramp.elements[1].position = 1.0
    ramp.color_ramp.elements[1].color = (0.62, 0.44, 0.29, 1.0)
    links.new(noise.outputs['Fac'], ramp.inputs['Fac'])
    links.new(ramp.outputs['Color'], bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value = 0.94
    
    bump = nodes.new('ShaderNodeBump')
    bump.inputs['Strength'].default_value = 0.16
    links.new(noise.outputs['Fac'], bump.inputs['Height'])
    links.new(bump.outputs['Normal'], bsdf.inputs['Normal'])
    materials['adobe_accent'] = mat_accent

    # --- M_Desert_Wood (Vigas & Beams - Rich dark aged cedar/palm) ---
    mat_wood = get_or_create_material("M_Desert_Wood")
    nodes = mat_wood.node_tree.nodes
    links = mat_wood.node_tree.links
    nodes.clear()
    out = nodes.new('ShaderNodeOutputMaterial')
    bsdf = nodes.new('ShaderNodeBsdfPrincipled')
    links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])
    
    tc = nodes.new('ShaderNodeTexCoord')
    map_wood = nodes.new('ShaderNodeMapping')
    map_wood.inputs['Scale'].default_value = (6.0, 6.0, 0.5)
    links.new(tc.outputs['Object'], map_wood.inputs['Vector'])
    
    noise_wood = nodes.new('ShaderNodeTexNoise')
    noise_wood.inputs['Scale'].default_value = 9.0
    noise_wood.inputs['Detail'].default_value = 6.0
    noise_wood.inputs['Roughness'].default_value = 0.8
    links.new(map_wood.outputs['Vector'], noise_wood.inputs['Vector'])
    
    ramp_wood = nodes.new('ShaderNodeValToRGB')
    ramp_wood.color_ramp.elements[0].position = 0.0
    ramp_wood.color_ramp.elements[0].color = (0.12, 0.07, 0.04, 1.0) # Very dark aged heartwood
    ramp_wood.color_ramp.elements.new(0.4)
    ramp_wood.color_ramp.elements[1].color = (0.22, 0.14, 0.09, 1.0) # Sun weathered timber
    ramp_wood.color_ramp.elements[2].position = 1.0
    ramp_wood.color_ramp.elements[2].color = (0.34, 0.25, 0.18, 1.0) # Weathered grain highlights
    links.new(noise_wood.outputs['Fac'], ramp_wood.inputs['Fac'])
    links.new(ramp_wood.outputs['Color'], bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value = 0.84
    
    bump_wood = nodes.new('ShaderNodeBump')
    bump_wood.inputs['Strength'].default_value = 0.38
    bump_wood.inputs['Distance'].default_value = 0.08
    links.new(noise_wood.outputs['Fac'], bump_wood.inputs['Height'])
    links.new(bump_wood.outputs['Normal'], bsdf.inputs['Normal'])
    materials['wood'] = mat_wood

    # --- M_Desert_Fabric (Awnings) ---
    mat_fabric = get_or_create_material("M_Desert_Fabric")
    nodes = mat_fabric.node_tree.nodes
    links = mat_fabric.node_tree.links
    nodes.clear()
    out = nodes.new('ShaderNodeOutputMaterial')
    bsdf = nodes.new('ShaderNodeBsdfPrincipled')
    links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])
    
    tc = nodes.new('ShaderNodeTexCoord')
    wave = nodes.new('ShaderNodeTexWave')
    wave.wave_type = 'BANDS'
    wave.inputs['Scale'].default_value = 4.0
    wave.inputs['Distortion'].default_value = 0.8
    wave.inputs['Detail'].default_value = 2.0
    links.new(tc.outputs['Object'], wave.inputs['Vector'])
    
    ramp_fab = nodes.new('ShaderNodeValToRGB')
    ramp_fab.color_ramp.interpolation = 'CONSTANT'
    ramp_fab.color_ramp.elements[0].position = 0.0
    ramp_fab.color_ramp.elements[0].color = (0.64, 0.14, 0.10, 1.0) # Traditional desert crimson
    ramp_fab.color_ramp.elements.new(0.32)
    ramp_fab.color_ramp.elements[1].color = (0.88, 0.82, 0.68, 1.0) # Unbleached linen
    ramp_fab.color_ramp.elements.new(0.68)
    ramp_fab.color_ramp.elements[2].color = (0.12, 0.24, 0.38, 1.0) # Deep desert indigo
    ramp_fab.color_ramp.elements[3].position = 0.88
    ramp_fab.color_ramp.elements[3].color = (0.80, 0.54, 0.18, 1.0) # Saffron gold
    links.new(wave.outputs['Color'], ramp_fab.inputs['Fac'])
    links.new(ramp_fab.outputs['Color'], bsdf.inputs['Base Color'])
    
    bsdf.inputs['Roughness'].default_value = 0.95
    bsdf.inputs['Sheen Weight'].default_value = 0.90
    bsdf.inputs['Sheen Tint'].default_value = (0.9, 0.85, 0.8, 1.0)
    materials['fabric'] = mat_fabric

    # --- M_Carpet_Kilim (Hanging woven rugs) ---
    mat_carpet = get_or_create_material("M_Carpet_Kilim")
    nodes = mat_carpet.node_tree.nodes
    links = mat_carpet.node_tree.links
    nodes.clear()
    out = nodes.new('ShaderNodeOutputMaterial')
    bsdf = nodes.new('ShaderNodeBsdfPrincipled')
    links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])
    
    tc = nodes.new('ShaderNodeTexCoord')
    wave_c = nodes.new('ShaderNodeTexWave')
    wave_c.inputs['Scale'].default_value = 6.0
    links.new(tc.outputs['Object'], wave_c.inputs['Vector'])
    
    ramp_c = nodes.new('ShaderNodeValToRGB')
    ramp_c.color_ramp.interpolation = 'CONSTANT'
    ramp_c.color_ramp.elements[0].position = 0.0
    ramp_c.color_ramp.elements[0].color = (0.55, 0.10, 0.08, 1.0) # Rich ruby red
    ramp_c.color_ramp.elements.new(0.4)
    ramp_c.color_ramp.elements[1].color = (0.82, 0.65, 0.25, 1.0) # Gold weave
    ramp_c.color_ramp.elements[2].position = 0.8
    ramp_c.color_ramp.elements[2].color = (0.15, 0.25, 0.35, 1.0) # Midnight blue
    links.new(wave_c.outputs['Color'], ramp_c.inputs['Fac'])
    links.new(ramp_c.outputs['Color'], bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value = 0.95
    bsdf.inputs['Sheen Weight'].default_value = 0.8
    materials['carpet'] = mat_carpet

    # --- M_Terracotta_Pot ---
    mat_pot = get_or_create_material("M_Terracotta_Pot")
    nodes = mat_pot.node_tree.nodes
    links = mat_pot.node_tree.links
    nodes.clear()
    out = nodes.new('ShaderNodeOutputMaterial')
    bsdf = nodes.new('ShaderNodeBsdfPrincipled')
    links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])
    
    tc = nodes.new('ShaderNodeTexCoord')
    noise_pot = nodes.new('ShaderNodeTexNoise')
    noise_pot.inputs['Scale'].default_value = 6.0
    links.new(tc.outputs['Object'], noise_pot.inputs['Vector'])
    
    ramp_pot = nodes.new('ShaderNodeValToRGB')
    ramp_pot.color_ramp.elements[0].position = 0.0
    ramp_pot.color_ramp.elements[0].color = (0.45, 0.20, 0.10, 1.0)
    ramp_pot.color_ramp.elements[1].position = 1.0
    ramp_pot.color_ramp.elements[1].color = (0.72, 0.38, 0.18, 1.0)
    links.new(noise_pot.outputs['Fac'], ramp_pot.inputs['Fac'])
    links.new(ramp_pot.outputs['Color'], bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value = 0.65
    materials['pot'] = mat_pot

    # --- M_Desert_Sand (Ground) ---
    mat_sand = get_or_create_material("M_Desert_Sand")
    nodes = mat_sand.node_tree.nodes
    links = mat_sand.node_tree.links
    nodes.clear()
    out = nodes.new('ShaderNodeOutputMaterial')
    bsdf = nodes.new('ShaderNodeBsdfPrincipled')
    links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])
    
    tc = nodes.new('ShaderNodeTexCoord')
    map_sand = nodes.new('ShaderNodeMapping')
    map_sand.inputs['Scale'].default_value = (0.15, 0.15, 0.15)
    links.new(tc.outputs['Object'], map_sand.inputs['Vector'])
    
    wave_sand = nodes.new('ShaderNodeTexWave')
    wave_sand.inputs['Scale'].default_value = 1.2
    wave_sand.inputs['Distortion'].default_value = 3.5
    links.new(map_sand.outputs['Vector'], wave_sand.inputs['Vector'])
    
    ramp_sand = nodes.new('ShaderNodeValToRGB')
    ramp_sand.color_ramp.elements[0].position = 0.0
    ramp_sand.color_ramp.elements[0].color = (0.68, 0.52, 0.35, 1.0)
    ramp_sand.color_ramp.elements[1].position = 1.0
    ramp_sand.color_ramp.elements[1].color = (0.83, 0.70, 0.50, 1.0)
    links.new(wave_sand.outputs['Color'], ramp_sand.inputs['Fac'])
    links.new(ramp_sand.outputs['Color'], bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value = 0.95
    
    bump_sand = nodes.new('ShaderNodeBump')
    bump_sand.inputs['Strength'].default_value = 0.18
    links.new(wave_sand.outputs['Color'], bump_sand.inputs['Height'])
    links.new(bump_sand.outputs['Normal'], bsdf.inputs['Normal'])
    materials['sand'] = mat_sand

    # --- M_Palm_Trunk & M_Palm_Leaves ---
    mat_trunk = get_or_create_material("M_Palm_Trunk")
    mat_trunk.node_tree.nodes.clear()
    out = mat_trunk.node_tree.nodes.new('ShaderNodeOutputMaterial')
    bsdf = mat_trunk.node_tree.nodes.new('ShaderNodeBsdfPrincipled')
    mat_trunk.node_tree.links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])
    bsdf.inputs['Base Color'].default_value = (0.28, 0.18, 0.12, 1.0)
    bsdf.inputs['Roughness'].default_value = 0.9
    materials['palm_trunk'] = mat_trunk

    mat_leaf = get_or_create_material("M_Palm_Leaves")
    mat_leaf.node_tree.nodes.clear()
    out = mat_leaf.node_tree.nodes.new('ShaderNodeOutputMaterial')
    bsdf = mat_leaf.node_tree.nodes.new('ShaderNodeBsdfPrincipled')
    mat_leaf.node_tree.links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])
    bsdf.inputs['Base Color'].default_value = (0.18, 0.32, 0.12, 1.0) # Desert dried olive-palm green
    bsdf.inputs['Roughness'].default_value = 0.75
    bsdf.inputs['Subsurface Weight'].default_value = 0.1
    materials['palm_leaves'] = mat_leaf

    # --- M_Dark_Metal ---
    mat_metal = get_or_create_material("M_Dark_Metal")
    mat_metal.node_tree.nodes.clear()
    out = mat_metal.node_tree.nodes.new('ShaderNodeOutputMaterial')
    bsdf = mat_metal.node_tree.nodes.new('ShaderNodeBsdfPrincipled')
    mat_metal.node_tree.links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])
    bsdf.inputs['Base Color'].default_value = (0.08, 0.07, 0.07, 1.0)
    bsdf.inputs['Metallic'].default_value = 0.85
    bsdf.inputs['Roughness'].default_value = 0.55
    materials['metal'] = mat_metal

    # --- M_Dark_Interior ---
    mat_dark = get_or_create_material("M_Dark_Interior")
    mat_dark.node_tree.nodes.clear()
    out = mat_dark.node_tree.nodes.new('ShaderNodeOutputMaterial')
    bsdf = mat_dark.node_tree.nodes.new('ShaderNodeBsdfPrincipled')
    mat_dark.node_tree.links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])
    bsdf.inputs['Base Color'].default_value = (0.02, 0.015, 0.01, 1.0)
    bsdf.inputs['Roughness'].default_value = 0.98
    materials['interior'] = mat_dark

    # --- M_Lantern_Glow ---
    mat_glow = get_or_create_material("M_Lantern_Glow")
    mat_glow.node_tree.nodes.clear()
    out = mat_glow.node_tree.nodes.new('ShaderNodeOutputMaterial')
    bsdf = mat_glow.node_tree.nodes.new('ShaderNodeBsdfPrincipled')
    mat_glow.node_tree.links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])
    bsdf.inputs['Base Color'].default_value = (1.0, 0.75, 0.35, 1.0)
    bsdf.inputs['Emission Color'].default_value = (1.0, 0.70, 0.25, 1.0)
    bsdf.inputs['Emission Strength'].default_value = 4.5
    materials['glow'] = mat_glow

    return materials

# -----------------------------------------------------------------------------
# 3. GEOMETRY BUILDERS
# -----------------------------------------------------------------------------

def create_adobe_block(name, loc, size, collection, mat_main, mat_accent=None,
                       parapet_h=0.75, parapet_thick=0.28, crenels=True,
                       cutout_edges=None):
    """
    Creates an adobe building block with a flat roof terrace and surrounding parapet.
    Adds authentic stepped corner acrotères / crenellations.
    """
    loc = Vector(loc)
    sx, sy, sz = size
    lx, ly, lz = loc
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    
    bm = bmesh.new()
    
    # 1. Main body box
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector((sx, sy, sz)), verts=bm.verts)
    
    # 2. Add parapet walls along roof perimeter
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
        
    # 3. Add stepped decorative corner crenels (Acrotères mésopotamiens/arabes)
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
    
    # Rounded hand-packed adobe bevel modifier
    bev = obj.modifiers.new(name="Adobe_Bevel", type='BEVEL')
    bev.width = 0.08
    bev.segments = 2
    bev.profile = 0.7
    bev.limit_method = 'ANGLE'
    bev.angle_limit = math.radians(35)
    
    return obj

def create_vigas_row(name_prefix, start_pos, end_pos, count, z_offset,
                     protrusion_dir, protrusion_len, radius, collection, mat_wood):
    """
    Creates a row of horizontal wooden logs (vigas) extending out of the mud wall.
    protrusion_dir: normalized Vector direction of projection (e.g. Vector((0, -1, 0)))
    """
    vigas_objs = []
    p_dir = protrusion_dir.normalized()
    beam_length = protrusion_len + 0.7  # anchored deep into wall
    
    for i in range(count):
        t = i / max(1, count - 1) if count > 1 else 0.5
        pos = start_pos.lerp(end_pos, t)
        pos.z += z_offset
        
        center = pos + p_dir * (protrusion_len / 2.0 - 0.25)
        
        # Natural variation in radius and length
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
        
        # Align cylinder with p_dir
        rot_quat = Vector((0, 0, 1)).rotation_difference(p_dir)
        euler = rot_quat.to_euler()
        euler.x += math.radians(random.uniform(-1.5, 1.5))
        euler.z += math.radians(random.uniform(-1.5, 1.5))
        obj.rotation_euler = euler
        
        obj.data.materials.append(mat_wood)
        vigas_objs.append(obj)
        
    return vigas_objs

def create_arched_opening(name, loc, rot_z, width, height, depth, collection,
                          mat_frame, mat_interior, with_wood_lintel=True,
                          with_mashrabiya=True, mat_wood=None):
    """
    Creates an authentic Middle Eastern / adobe arched opening
    with wooden lintel beam and mashrabiya geometric wooden lattice.
    """
    loc = Vector(loc)
    obj_main = bpy.data.objects.new(name, bpy.data.meshes.new(name + "_Mesh"))
    collection.objects.link(obj_main)
    bm = bmesh.new()
    
    # Recessed arch surround
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector((width, depth, height)), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector((0, 0, height/2.0)), verts=bm.verts)
    bm.to_mesh(obj_main.data)
    bm.free()
    
    obj_main.location = loc
    obj_main.rotation_euler.z = rot_z
    obj_main.data.materials.append(mat_interior)
    
    # Wooden lintel beam across the top
    if with_wood_lintel and mat_wood:
        l_mesh = bpy.data.meshes.new(name + "_Lintel_Mesh")
        l_obj = bpy.data.objects.new(name + "_Lintel", l_mesh)
        collection.objects.link(l_obj)
        l_bm = bmesh.new()
        bmesh.ops.create_cube(l_bm, size=1.0)
        bmesh.ops.scale(l_bm, vec=Vector((width * 1.38, depth * 1.25, 0.24)), verts=l_bm.verts)
        l_bm.to_mesh(l_mesh)
        l_bm.free()
        
        l_offset = Vector((0, 0, height + 0.12))
        l_offset.rotate(Euler((0, 0, rot_z)))
        l_obj.location = loc + l_offset
        l_obj.rotation_euler.z = rot_z
        l_obj.data.materials.append(mat_wood)
        
    # Mashrabiya wooden lattice bars
    if with_mashrabiya and mat_wood and width < 1.4:
        m_mesh = bpy.data.meshes.new(name + "_Mashrabiya_Mesh")
        m_obj = bpy.data.objects.new(name + "_Mashrabiya", m_mesh)
        collection.objects.link(m_obj)
        mbm = bmesh.new()
        # Vertical bars
        bar_count = 3
        for bi in range(bar_count):
            bx = -width/2.0 + (bi + 1) * (width / (bar_count + 1))
            bbm = bmesh.new()
            bmesh.ops.create_cone(bbm, cap_ends=True, segments=6, radius1=0.022, radius2=0.022, depth=height * 0.9)
            bmesh.ops.translate(bbm, vec=Vector((bx, -depth * 0.2, height/2.0)), verts=bbm.verts)
            for v in bbm.verts:
                mbm.verts.new(v.co)
            bbm.free()
        # Horizontal bars
        for h_frac in [0.35, 0.65]:
            hbm = bmesh.new()
            bmesh.ops.create_cone(hbm, cap_ends=True, segments=6, radius1=0.022, radius2=0.022, depth=width * 0.9)
            bmesh.ops.rotate(hbm, cent=Vector((0,0,0)), matrix=Matrix.Rotation(math.radians(90), 4, 'Y'), verts=hbm.verts)
            bmesh.ops.translate(hbm, vec=Vector((0, -depth * 0.2, height * h_frac)), verts=hbm.verts)
            for v in hbm.verts:
                mbm.verts.new(v.co)
            hbm.free()
            
        mbm.to_mesh(m_mesh)
        mbm.free()
        m_obj.location = loc
        m_obj.rotation_euler.z = rot_z
        m_obj.data.materials.append(mat_wood)
        
    return obj_main

def create_wooden_door(name, loc, rot_z, width, height, collection, mat_wood, mat_metal):
    """
    Creates a rustic medieval desert wooden door with vertical planks,
    horizontal crossbars, and dark hammered iron studs.
    """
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
        bm.verts.ensure_lookup_table()
        p_bm.free()
        
    for bz in [height * 0.25, height * 0.75]:
        b_bm = bmesh.new()
        bmesh.ops.create_cube(b_bm, size=1.0)
        bmesh.ops.scale(b_bm, vec=Vector((width * 0.92, thickness * 0.6, 0.16)), verts=b_bm.verts)
        bmesh.ops.translate(b_bm, vec=Vector((0, -thickness * 0.7, bz)), verts=b_bm.verts)
        for v in b_bm.verts:
            bm.verts.new(v.co)
        b_bm.free()
        
    bm.to_mesh(mesh)
    bm.free()
    
    obj.location = loc
    obj.rotation_euler.z = rot_z
    obj.data.materials.append(mat_wood)
    
    # Iron ring handle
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

def create_hanging_carpet(name, loc, rot_z, width, drop_length, collection, mat_carpet):
    """
    Creates a colorful woven desert kilim rug draped over a parapet wall.
    """
    loc = Vector(loc)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    bm = bmesh.new()
    
    # Fold over parapet edge (horizontal strip + vertical drop)
    c_bm = bmesh.new()
    # Horizontal top fold
    bmesh.ops.create_cube(c_bm, size=1.0)
    bmesh.ops.scale(c_bm, vec=Vector((width, 0.32, 0.02)), verts=c_bm.verts)
    bmesh.ops.translate(c_bm, vec=Vector((0, 0.16, 0.01)), verts=c_bm.verts)
    # Vertical hanging drop
    d_bm = bmesh.new()
    bmesh.ops.create_cube(d_bm, size=1.0)
    bmesh.ops.scale(d_bm, vec=Vector((width, 0.02, drop_length)), verts=d_bm.verts)
    bmesh.ops.translate(d_bm, vec=Vector((0, -0.01, -drop_length/2.0)), verts=d_bm.verts)
    for v in d_bm.verts:
        c_bm.verts.new(v.co)
    d_bm.free()
    
    for v in c_bm.verts:
        bm.verts.new(v.co)
    c_bm.free()
    bm.verts.ensure_lookup_table()
    bm.to_mesh(mesh)
    bm.free()
    
    obj.location = loc
    obj.rotation_euler.z = rot_z
    obj.data.materials.append(mat_carpet)
    return obj

def create_lantern(name, loc, rot_z, collection, mat_metal, mat_glow):
    """
    Creates a wrought-iron Arabian/desert lantern mounted on an arched wall bracket.
    """
    loc = Vector(loc)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    bm = bmesh.new()
    
    # Iron arm bracket
    arm_bm = bmesh.new()
    bmesh.ops.create_cube(arm_bm, size=1.0)
    bmesh.ops.scale(arm_bm, vec=Vector((0.04, 0.35, 0.04)), verts=arm_bm.verts)
    bmesh.ops.translate(arm_bm, vec=Vector((0, 0.175, 0.2)), verts=arm_bm.verts)
    for v in arm_bm.verts:
        bm.verts.new(v.co)
    arm_bm.free()
    
    # Lantern hexagonal housing
    l_bm = bmesh.new()
    bmesh.ops.create_cone(l_bm, cap_ends=True, segments=6, radius1=0.12, radius2=0.08, depth=0.32)
    bmesh.ops.translate(l_bm, vec=Vector((0, 0.35, 0.0)), verts=l_bm.verts)
    for v in l_bm.verts:
        bm.verts.new(v.co)
    l_bm.free()
    
    bm.to_mesh(mesh)
    bm.free()
    obj.location = loc
    obj.rotation_euler.z = rot_z
    obj.data.materials.append(mat_metal)
    
    # Lantern glowing glass core
    core_mesh = bpy.data.meshes.new(name + "_Glow_Mesh")
    core_obj = bpy.data.objects.new(name + "_Glow", core_mesh)
    collection.objects.link(core_obj)
    cbm = bmesh.new()
    bmesh.ops.create_uvsphere(cbm, u_segments=8, v_segments=8, radius=0.065)
    cbm.to_mesh(core_mesh)
    cbm.free()
    
    c_offset = Vector((0, 0.35, 0.0))
    c_offset.rotate(Euler((0, 0, rot_z)))
    core_obj.location = loc + c_offset
    core_obj.data.materials.append(mat_glow)
    
    # Small point light
    l_data = bpy.data.lights.new(name=name + "_Light", type='POINT')
    l_data.energy = 18.0
    l_data.color = (1.0, 0.72, 0.30)
    l_data.shadow_soft_size = 0.25
    l_light_obj = bpy.data.objects.new(name=name + "_Light_Obj", object_data=l_data)
    collection.objects.link(l_light_obj)
    l_light_obj.location = core_obj.location
    return obj

def create_date_palm(name, loc, height, collection, mat_trunk, mat_leaves):
    """
    Creates a desert date palm tree (Phoenix dactylifera) with curved trunk
    and radiating frond leaves.
    """
    loc = Vector(loc)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    bm = bmesh.new()
    
    # Segmented curved trunk
    segments = 14
    trunk_pts = []
    seg_h = height / segments
    curve_dir = Vector((random.uniform(-0.35, 0.35), random.uniform(-0.35, 0.35), 0))
    
    curr_pt = Vector((0, 0, 0))
    for i in range(segments + 1):
        t = i / segments
        # Gentle natural bend
        bend = curve_dir * (t**1.6 * height * 0.3)
        pt = Vector((bend.x, bend.y, t * height))
        trunk_pts.append(pt)
        
    # Build trunk rings
    for i in range(segments):
        p0 = trunk_pts[i]
        p1 = trunk_pts[i+1]
        t = i / segments
        r0 = 0.28 * (1.0 - t * 0.35)
        r1 = 0.28 * (1.0 - (t + 1/segments) * 0.35)
        
        c_bm = bmesh.new()
        bmesh.ops.create_cone(c_bm, cap_ends=(i==0), segments=10, radius1=r0, radius2=r1, depth=(p1-p0).length)
        # Position and align
        dir_seg = (p1 - p0).normalized()
        rot_q = Vector((0, 0, 1)).rotation_difference(dir_seg)
        bmesh.ops.rotate(c_bm, cent=Vector((0,0,0)), matrix=rot_q.to_matrix().to_4x4(), verts=c_bm.verts)
        bmesh.ops.translate(c_bm, vec=(p0 + p1)/2.0, verts=c_bm.verts)
        for v in c_bm.verts:
            bm.verts.new(v.co)
        c_bm.free()
        
    bm.verts.ensure_lookup_table()
    bm.to_mesh(mesh)
    bm.free()
    
    obj.location = loc
    obj.data.materials.append(mat_trunk)
    
    # Palm fronds crown
    frond_mesh = bpy.data.meshes.new(name + "_Fronds_Mesh")
    frond_obj = bpy.data.objects.new(name + "_Fronds", frond_mesh)
    collection.objects.link(frond_obj)
    fbm = bmesh.new()
    
    top_pt = trunk_pts[-1]
    frond_count = 14
    frond_len = 3.6
    
    for fi in range(frond_count):
        angle = (fi / frond_count) * math.pi * 2 + random.uniform(-0.15, 0.15)
        # Frond arc
        f_dir = Vector((math.cos(angle), math.sin(angle), -0.38))
        f_leaf_bm = bmesh.new()
        bmesh.ops.create_cube(f_leaf_bm, size=1.0)
        # Flattened diamond leaflet
        bmesh.ops.scale(f_leaf_bm, vec=Vector((0.45, frond_len, 0.03)), verts=f_leaf_bm.verts)
        # Arch along length
        for v in f_leaf_bm.verts:
            dist = v.co.y + frond_len / 2.0
            v.co.z -= (dist / frond_len)**2 * 1.1 # downward droop
        bmesh.ops.translate(f_leaf_bm, vec=Vector((0, frond_len/2.0, 0)), verts=f_leaf_bm.verts)
        
        rot_m = Matrix.Rotation(angle, 4, 'Z') @ Matrix.Rotation(math.radians(-25), 4, 'X')
        bmesh.ops.rotate(f_leaf_bm, cent=Vector((0,0,0)), matrix=rot_m, verts=f_leaf_bm.verts)
        bmesh.ops.translate(f_leaf_bm, vec=top_pt, verts=f_leaf_bm.verts)
        for v in f_leaf_bm.verts:
            fbm.verts.new(v.co)
        f_leaf_bm.free()
        
    fbm.to_mesh(frond_mesh)
    fbm.free()
    frond_obj.location = loc
    frond_obj.data.materials.append(mat_leaves)
    return obj

def create_exterior_stairs(name, start_pos, count, width, rise, run, dir_vec, collection, mat_adobe):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    bm = bmesh.new()
    
    d_vec = dir_vec.normalized()
    side_vec = Vector((-d_vec.y, d_vec.x, 0))
    
    for i in range(count):
        step_pos = start_pos + d_vec * (i * run) + Vector((0, 0, i * rise))
        step_h = (i + 1) * rise
        
        s_bm = bmesh.new()
        bmesh.ops.create_cube(s_bm, size=1.0)
        bmesh.ops.scale(s_bm, vec=Vector((width, run, step_h)), verts=s_bm.verts)
        bmesh.ops.translate(s_bm, vec=Vector((0, 0, step_h / 2.0)), verts=s_bm.verts)
        
        for v in s_bm.verts:
            rot_co = v.co.x * side_vec + v.co.y * d_vec + Vector((0, 0, v.co.z))
            bm.verts.new(step_pos + rot_co)
        bm.verts.ensure_lookup_table()
        s_bm.free()
        
    bm.to_mesh(mesh)
    bm.free()
    obj.data.materials.append(mat_adobe)
    bev = obj.modifiers.new("Stairs_Bevel", 'BEVEL')
    bev.width = 0.05
    bev.segments = 2
    return obj

def create_wooden_ladder(name, bottom_pos, top_pos, width, collection, mat_wood):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    bm = bmesh.new()
    
    delta = top_pos - bottom_pos
    length = delta.length
    ladder_dir = delta.normalized()
    
    pole_r = 0.055
    for sign in [-0.5, 0.5]:
        p_bm = bmesh.new()
        bmesh.ops.create_cone(p_bm, cap_ends=True, segments=8, radius1=pole_r, radius2=pole_r*0.9, depth=length)
        bmesh.ops.translate(p_bm, vec=Vector((sign * width, 0, length / 2.0)), verts=p_bm.verts)
        for v in p_bm.verts:
            bm.verts.new(v.co)
        p_bm.free()
        
    rung_spacing = 0.35
    rung_count = int(length / rung_spacing)
    for i in range(1, rung_count):
        rz = i * rung_spacing
        r_bm = bmesh.new()
        bmesh.ops.create_cone(r_bm, cap_ends=True, segments=8, radius1=0.032, radius2=0.032, depth=width)
        bmesh.ops.rotate(r_bm, cent=Vector((0, 0, 0)), matrix=Matrix.Rotation(math.radians(90), 4, 'Y'), verts=r_bm.verts)
        bmesh.ops.translate(r_bm, vec=Vector((0, 0, rz)), verts=r_bm.verts)
        for v in r_bm.verts:
            bm.verts.new(v.co)
        r_bm.free()
        
    bm.to_mesh(mesh)
    bm.free()
    
    obj.location = bottom_pos
    rot_q = Vector((0, 0, 1)).rotation_difference(ladder_dir)
    obj.rotation_euler = rot_q.to_euler()
    obj.data.materials.append(mat_wood)
    return obj

def create_wooden_bridge(name, start_pt, end_pt, width, collection, mat_wood):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    bm = bmesh.new()
    
    delta = end_pt - start_pt
    length = delta.length
    b_dir = delta.normalized()
    
    # 2 thick longitudinal logs
    beam_r = 0.11
    for sign in [-0.42, 0.42]:
        p_bm = bmesh.new()
        bmesh.ops.create_cone(p_bm, cap_ends=True, segments=10, radius1=beam_r, radius2=beam_r, depth=length * 1.1)
        bmesh.ops.rotate(p_bm, cent=Vector((0, 0, 0)), matrix=Matrix.Rotation(math.radians(90), 4, 'Y'), verts=p_bm.verts)
        bmesh.ops.translate(p_bm, vec=Vector((length / 2.0, sign * width, -0.15)), verts=p_bm.verts)
        for v in p_bm.verts:
            bm.verts.new(v.co)
        p_bm.free()
        
    # Floor planks
    plank_w = 0.22
    plank_thick = 0.06
    plank_count = int(length / (plank_w + 0.02))
    for i in range(plank_count):
        px = (i + 0.5) * (length / plank_count)
        pl_bm = bmesh.new()
        bmesh.ops.create_cube(pl_bm, size=1.0)
        bmesh.ops.scale(pl_bm, vec=Vector((plank_w, width * 1.05, plank_thick)), verts=pl_bm.verts)
        bmesh.ops.translate(pl_bm, vec=Vector((px, 0, 0)), verts=pl_bm.verts)
        for v in pl_bm.verts:
            bm.verts.new(v.co)
        pl_bm.free()
        
    # Railings & posts
    rail_h = 0.85
    post_count = max(2, int(length / 1.2))
    for i in range(post_count + 1):
        px = i * (length / post_count)
        for sign in [-0.5, 0.5]:
            post_bm = bmesh.new()
            bmesh.ops.create_cone(post_bm, cap_ends=True, segments=8, radius1=0.045, radius2=0.04, depth=rail_h)
            bmesh.ops.translate(post_bm, vec=Vector((px, sign * width, rail_h / 2.0)), verts=post_bm.verts)
            for v in post_bm.verts:
                bm.verts.new(v.co)
            post_bm.free()
            
    for sign in [-0.5, 0.5]:
        r_bm = bmesh.new()
        bmesh.ops.create_cone(r_bm, cap_ends=True, segments=8, radius1=0.045, radius2=0.045, depth=length * 1.05)
        bmesh.ops.rotate(r_bm, cent=Vector((0, 0, 0)), matrix=Matrix.Rotation(math.radians(90), 4, 'Y'), verts=r_bm.verts)
        bmesh.ops.translate(r_bm, vec=Vector((length / 2.0, sign * width, rail_h)), verts=r_bm.verts)
        for v in r_bm.verts:
            bm.verts.new(v.co)
        r_bm.free()
        
    bm.to_mesh(mesh)
    bm.free()
    
    obj.location = start_pt
    rot_angle = math.atan2(b_dir.y, b_dir.x)
    obj.rotation_euler.z = rot_angle
    obj.data.materials.append(mat_wood)
    return obj

def create_dome(name, loc, radius, collection, mat_adobe):
    loc = Vector(loc)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    bm = bmesh.new()
    
    # Octagonal/round drum base
    drum_h = radius * 0.45
    bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=radius * 1.05, radius2=radius, depth=drum_h)
    bmesh.ops.translate(bm, vec=Vector((0, 0, drum_h / 2.0)), verts=bm.verts)
    
    # Hemisphere / pointed dome
    dome_bm = bmesh.new()
    bmesh.ops.create_uvsphere(dome_bm, u_segments=24, v_segments=16, radius=radius)
    del_verts = [v for v in dome_bm.verts if v.co.z < 0]
    bmesh.ops.delete(dome_bm, geom=del_verts, context='VERTS')
    bmesh.ops.scale(dome_bm, vec=Vector((1.0, 1.0, 1.25)), verts=dome_bm.verts)
    bmesh.ops.translate(dome_bm, vec=Vector((0, 0, drum_h)), verts=dome_bm.verts)
    for v in dome_bm.verts:
        bm.verts.new(v.co)
    dome_bm.free()
    
    # Finial spike
    fin_bm = bmesh.new()
    bmesh.ops.create_cone(fin_bm, cap_ends=True, segments=8, radius1=0.06, radius2=0.01, depth=0.6)
    bmesh.ops.translate(fin_bm, vec=Vector((0, 0, drum_h + radius * 1.25 + 0.3)), verts=fin_bm.verts)
    for v in fin_bm.verts:
        bm.verts.new(v.co)
    fin_bm.free()
    
    bm.to_mesh(mesh)
    bm.free()
    
    obj.location = loc
    obj.data.materials.append(mat_adobe)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj

def create_terracotta_pot(name, loc, scale, collection, mat_pot):
    loc = Vector(loc)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    bm = bmesh.new()
    
    r_base = 0.22 * scale
    r_belly = 0.48 * scale
    r_neck = 0.18 * scale
    r_rim = 0.25 * scale
    h_total = 1.1 * scale
    
    bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=r_base, radius2=r_belly, depth=h_total * 0.45)
    bmesh.ops.translate(bm, vec=Vector((0, 0, h_total * 0.225)), verts=bm.verts)
    
    top_bm = bmesh.new()
    bmesh.ops.create_cone(top_bm, cap_ends=False, segments=16, radius1=r_belly, radius2=r_neck, depth=h_total * 0.35)
    bmesh.ops.translate(top_bm, vec=Vector((0, 0, h_total * 0.45 + h_total * 0.175)), verts=top_bm.verts)
    for v in top_bm.verts:
        bm.verts.new(v.co)
    top_bm.free()
    
    rim_bm = bmesh.new()
    bmesh.ops.create_cone(rim_bm, cap_ends=True, segments=16, radius1=r_neck, radius2=r_rim, depth=h_total * 0.2)
    bmesh.ops.translate(rim_bm, vec=Vector((0, 0, h_total * 0.8 + h_total * 0.1)), verts=rim_bm.verts)
    for v in rim_bm.verts:
        bm.verts.new(v.co)
    rim_bm.free()
    
    bm.to_mesh(mesh)
    bm.free()
    
    obj.location = loc
    obj.rotation_euler.z = random.uniform(0, math.pi * 2)
    obj.data.materials.append(mat_pot)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj

def create_fabric_awning(name, corners, sag, collection, mat_fabric):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    bm = bmesh.new()
    
    subdiv_u = 8
    subdiv_v = 8
    grid_verts = []
    c0, c1, c2, c3 = corners
    
    for v_i in range(subdiv_v + 1):
        tv = v_i / subdiv_v
        left = c0.lerp(c3, tv)
        right = c1.lerp(c2, tv)
        row = []
        for u_i in range(subdiv_u + 1):
            tu = u_i / subdiv_u
            pt = left.lerp(right, tu)
            sag_val = math.sin(tu * math.pi) * math.sin(tv * math.pi) * sag
            pt.z -= sag_val
            v = bm.verts.new(pt)
            row.append(v)
        grid_verts.append(row)
        
    bm.verts.ensure_lookup_table()
    for v_i in range(subdiv_v):
        for u_i in range(subdiv_u):
            v0 = grid_verts[v_i][u_i]
            v1 = grid_verts[v_i][u_i+1]
            v2 = grid_verts[v_i+1][u_i+1]
            v3 = grid_verts[v_i+1][u_i]
            bm.faces.new([v0, v1, v2, v3])
            
    bm.to_mesh(mesh)
    bm.free()
    
    obj.data.materials.append(mat_fabric)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    solid = obj.modifiers.new("Cloth_Solidify", 'SOLIDIFY')
    solid.thickness = 0.02
    return obj

def create_wooden_pergola(name, loc, size, collection, mat_wood):
    loc = Vector(loc)
    sx, sy, sz = size
    lx, ly, lz = loc
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    bm = bmesh.new()
    
    post_r = 0.08
    for px in [-sx/2, sx/2]:
        for py in [-sy/2, sy/2]:
            p_bm = bmesh.new()
            bmesh.ops.create_cone(p_bm, cap_ends=True, segments=8, radius1=post_r, radius2=post_r, depth=sz)
            bmesh.ops.translate(p_bm, vec=Vector((px, py, sz/2)), verts=p_bm.verts)
            for v in p_bm.verts:
                bm.verts.new(v.co)
            p_bm.free()
            
    beam_r = 0.075
    for py in [-sy/2, sy/2]:
        b_bm = bmesh.new()
        bmesh.ops.create_cone(b_bm, cap_ends=True, segments=8, radius1=beam_r, radius2=beam_r, depth=sx * 1.15)
        bmesh.ops.rotate(b_bm, cent=Vector((0, 0, 0)), matrix=Matrix.Rotation(math.radians(90), 4, 'Y'), verts=b_bm.verts)
        bmesh.ops.translate(b_bm, vec=Vector((0, py, sz + 0.07)), verts=b_bm.verts)
        for v in b_bm.verts:
            bm.verts.new(v.co)
        b_bm.free()
        
    cross_count = 7
    cross_r = 0.055
    for i in range(cross_count):
        px = -sx/2 + i * (sx / (cross_count - 1))
        c_bm = bmesh.new()
        bmesh.ops.create_cone(c_bm, cap_ends=True, segments=8, radius1=cross_r, radius2=cross_r, depth=sy * 1.25)
        bmesh.ops.rotate(c_bm, cent=Vector((0, 0, 0)), matrix=Matrix.Rotation(math.radians(90), 4, 'X'), verts=c_bm.verts)
        bmesh.ops.translate(c_bm, vec=Vector((px, 0, sz + 0.18)), verts=c_bm.verts)
        for v in c_bm.verts:
            bm.verts.new(v.co)
        c_bm.free()
        
    bm.to_mesh(mesh)
    bm.free()
    obj.location = Vector((lx, ly, lz))
    obj.data.materials.append(mat_wood)
    return obj

# -----------------------------------------------------------------------------
# 4. MASTER BUILD FUNCTION
# -----------------------------------------------------------------------------

def build_desert_village():
    clear_village_collections()
    
    root_col = ensure_collection("Desert_Village")
    col_terrain = ensure_collection("01_Terrain_Base", root_col)
    col_architecture = ensure_collection("02_Adobe_Habitations", root_col)
    col_vigas = ensure_collection("03_Vigas_Wood", root_col)
    col_circulation = ensure_collection("04_Circulation_Access", root_col)
    col_openings = ensure_collection("05_Doors_Windows", root_col)
    col_props = ensure_collection("06_Village_Props", root_col)
    col_vegetation = ensure_collection("07_Desert_Vegetation", root_col)
    col_lighting = ensure_collection("08_Lighting_Camera", root_col)
    
    mats = setup_all_materials()
    mat_adobe = mats['adobe']
    mat_accent = mats['adobe_accent']
    mat_wood = mats['wood']
    mat_fabric = mats['fabric']
    mat_carpet = mats['carpet']
    mat_pot = mats['pot']
    mat_sand = mats['sand']
    mat_metal = mats['metal']
    mat_interior = mats['interior']
    mat_glow = mats['glow']
    mat_trunk = mats['palm_trunk']
    mat_leaves = mats['palm_leaves']
    
    # -------------------------------------------------------------------------
    # 3. TERRAIN & FOUNDATION
    # -------------------------------------------------------------------------
    dune_mesh = bpy.data.meshes.new("Desert_Dunes_Mesh")
    dune_obj = bpy.data.objects.new("Desert_Dunes", dune_mesh)
    col_terrain.objects.link(dune_obj)
    
    dbm = bmesh.new()
    bmesh.ops.create_grid(dbm, x_segments=36, y_segments=36, size=32.0)
    for v in dbm.verts:
        dune_h = math.sin(v.co.x * 0.11) * 0.8 + math.cos(v.co.y * 0.08) * 0.9
        dune_h += math.sin(v.co.x * 0.05 + v.co.y * 0.06) * 1.2
        dist_center = math.sqrt(v.co.x**2 + v.co.y**2)
        if dist_center < 9.5:
            factor = max(0.0, (dist_center - 3.5) / 6.0)
            dune_h *= factor
        v.co.z = dune_h - 0.2
        
    dbm.to_mesh(dune_mesh)
    dbm.free()
    dune_obj.data.materials.append(mat_sand)
    for p in dune_obj.data.polygons:
        p.use_smooth = True
        
    # Adobe Base Foundation Mound / Plaza
    create_adobe_block(
        "Adobe_Plaza_Foundation",
        loc=(0, 0.5, -0.6),
        size=(18.5, 16.5, 1.2),
        collection=col_terrain,
        mat_main=mat_accent,
        parapet_h=0.4,
        parapet_thick=0.4,
        crenels=False
    )
    
    # -------------------------------------------------------------------------
    # 4. TIER 1: GROUND LEVEL STACKED DWELLINGS & ALLEYWAYS
    # -------------------------------------------------------------------------
    
    # Block A: West Ground Residence
    create_adobe_block(
        "Dwelling_West_Ground",
        loc=(-3.8, -1.0, 0.0),
        size=(5.4, 4.8, 4.2),
        collection=col_architecture,
        mat_main=mat_adobe,
        parapet_h=0.75,
        cutout_edges=['+y']
    )
    
    # Block B: East Ground Residence
    create_adobe_block(
        "Dwelling_East_Ground",
        loc=(3.8, -0.8, 0.0),
        size=(5.2, 5.0, 4.0),
        collection=col_architecture,
        mat_main=mat_adobe,
        parapet_h=0.75,
        cutout_edges=['-x']
    )
    
    # Block C: Central Covered Arched Gate / Passage
    create_adobe_block(
        "Dwelling_Center_Gate_Ground",
        loc=(0.0, -1.5, 0.0),
        size=(3.8, 3.6, 3.8),
        collection=col_architecture,
        mat_main=mat_adobe,
        parapet_h=0.70
    )
    
    # Arched portal facade on front
    create_arched_opening(
        "Portal_Main_Gate_Front",
        loc=(0.0, -3.32, 0.0),
        rot_z=0.0,
        width=2.2,
        height=3.1,
        depth=0.5,
        collection=col_openings,
        mat_frame=mat_accent,
        mat_interior=mat_interior,
        with_wood_lintel=True,
        with_mashrabiya=False,
        mat_wood=mat_wood
    )
    # Arched portal facade on rear
    create_arched_opening(
        "Portal_Main_Gate_Rear",
        loc=(0.0, 0.32, 0.0),
        rot_z=math.pi,
        width=2.2,
        height=3.1,
        depth=0.5,
        collection=col_openings,
        mat_frame=mat_accent,
        mat_interior=mat_interior,
        with_wood_lintel=True,
        with_mashrabiya=False,
        mat_wood=mat_wood
    )
    
    # Lantern sconces mounted beside the main gate!
    create_lantern("Lantern_Gate_Left", loc=(-1.4, -3.35, 2.2), rot_z=0.0, collection=col_props, mat_metal=mat_metal, mat_glow=mat_glow)
    create_lantern("Lantern_Gate_Right", loc=(1.4, -3.35, 2.2), rot_z=0.0, collection=col_props, mat_metal=mat_metal, mat_glow=mat_glow)
    
    # Block D: North Residence (Rear Tier 1 Anchor)
    create_adobe_block(
        "Dwelling_North_Rear",
        loc=(0.2, 3.5, 0.0),
        size=(6.2, 4.4, 4.6),
        collection=col_architecture,
        mat_main=mat_adobe,
        parapet_h=0.80
    )
    
    # -------------------------------------------------------------------------
    # 5. TIER 2: INTERCONNECTED STACKED RESIDENCES & BALCONIES
    # -------------------------------------------------------------------------
    
    # Block E: West Tier 2 Upper Residence (Stacked over West Ground)
    create_adobe_block(
        "Dwelling_West_Tier2",
        loc=(-3.2, -0.6, 4.2),
        size=(4.4, 4.0, 3.6),
        collection=col_architecture,
        mat_main=mat_adobe,
        parapet_h=0.75,
        cutout_edges=['-y']
    )
    
    # Block F: East Tier 2 Upper Residence (Stacked over East Ground)
    create_adobe_block(
        "Dwelling_East_Tier2",
        loc=(3.4, -0.4, 4.0),
        size=(4.2, 4.2, 3.5),
        collection=col_architecture,
        mat_main=mat_adobe,
        parapet_h=0.75
    )
    
    # Block G: North-East Tier 2 Dwelling
    create_adobe_block(
        "Dwelling_NE_Tier2",
        loc=(1.5, 3.2, 4.6),
        size=(4.0, 3.6, 3.4),
        collection=col_architecture,
        mat_main=mat_adobe,
        parapet_h=0.75
    )
    
    # -------------------------------------------------------------------------
    # 6. TIER 3: HIGH QUARTERS, WATCHTOWER & ADOBE DOME
    # -------------------------------------------------------------------------
    
    # Block H: Desert Watchtower / Wind Tower (Badgir) - Top reaches Z=13.0m
    create_adobe_block(
        "Watchtower_Badgir_High",
        loc=(-2.6, 2.8, 4.2),
        size=(3.2, 3.2, 8.8),
        collection=col_architecture,
        mat_main=mat_adobe,
        parapet_h=1.1,
        parapet_thick=0.28,
        crenels=True
    )
    
    # Watchtower open arched ventilation slits near the top
    for slit_y_sign in [-1, 1]:
        create_arched_opening(
            f"Tower_Slit_Y_{slit_y_sign}",
            loc=(-2.6, 2.8 + slit_y_sign * 1.62, 11.5),
            rot_z=0.0 if slit_y_sign < 0 else math.pi,
            width=0.75,
            height=1.2,
            depth=0.45,
            collection=col_openings,
            mat_frame=mat_accent,
            mat_interior=mat_interior,
            with_wood_lintel=True,
            with_mashrabiya=True,
            mat_wood=mat_wood
        )
    for slit_x_sign in [-1, 1]:
        create_arched_opening(
            f"Tower_Slit_X_{slit_x_sign}",
            loc=(-2.6 + slit_x_sign * 1.62, 2.8, 11.5),
            rot_z=-math.pi/2 if slit_x_sign < 0 else math.pi/2,
            width=0.75,
            height=1.2,
            depth=0.45,
            collection=col_openings,
            mat_frame=mat_accent,
            mat_interior=mat_interior,
            with_wood_lintel=True,
            with_mashrabiya=True,
            mat_wood=mat_wood
        )
        
    # Block I: High Shrine Dwelling with Adobe Dome (Qubba)
    create_adobe_block(
        "Dwelling_East_Shrine_Tier3",
        loc=(3.0, 0.2, 7.5),
        size=(3.2, 3.2, 2.8),
        collection=col_architecture,
        mat_main=mat_adobe,
        parapet_h=0.6,
        crenels=True
    )
    
    # Adobe Dome on Shrine roof
    create_dome(
        "Adobe_Dome_Qubba",
        loc=(3.0, 0.2, 10.3),
        radius=1.35,
        collection=col_architecture,
        mat_adobe=mat_adobe
    )
    
    # -------------------------------------------------------------------------
    # 7. THE VIGAS (HORIZONTAL WOODEN LOGS PROTRUDING OUT OF WALLS)
    # -------------------------------------------------------------------------
    # Prominent dark wooden logs extending horizontally from the adobe walls
    viga_radius = 0.095
    viga_protrusion = 0.70
    
    # 1. West Ground - Front facade (Facing -Y)
    create_vigas_row(
        "Vigas_West_G_Front",
        start_pos=Vector((-6.0, -3.42, 0)),
        end_pos=Vector((-1.6, -3.42, 0)),
        count=6,
        z_offset=3.85,
        protrusion_dir=Vector((0, -1, 0)),
        protrusion_len=viga_protrusion,
        radius=viga_radius,
        collection=col_vigas,
        mat_wood=mat_wood
    )
    # 2. West Ground - Left side facade (Facing -X)
    create_vigas_row(
        "Vigas_West_G_Side",
        start_pos=Vector((-6.52, -3.0, 0)),
        end_pos=Vector((-6.52, 1.0, 0)),
        count=6,
        z_offset=3.85,
        protrusion_dir=Vector((-1, 0, 0)),
        protrusion_len=viga_protrusion,
        radius=viga_radius,
        collection=col_vigas,
        mat_wood=mat_wood
    )
    
    # 3. East Ground - Front facade (Facing -Y)
    create_vigas_row(
        "Vigas_East_G_Front",
        start_pos=Vector((1.6, -3.32, 0)),
        end_pos=Vector((6.0, -3.32, 0)),
        count=6,
        z_offset=3.65,
        protrusion_dir=Vector((0, -1, 0)),
        protrusion_len=viga_protrusion,
        radius=viga_radius,
        collection=col_vigas,
        mat_wood=mat_wood
    )
    # 4. East Ground - Right side facade (Facing +X)
    create_vigas_row(
        "Vigas_East_G_Side",
        start_pos=Vector((6.42, -2.8, 0)),
        end_pos=Vector((6.42, 1.3, 0)),
        count=6,
        z_offset=3.65,
        protrusion_dir=Vector((1, 0, 0)),
        protrusion_len=viga_protrusion,
        radius=viga_radius,
        collection=col_vigas,
        mat_wood=mat_wood
    )
    
    # 5. Central Gate - Front facade (Facing -Y)
    create_vigas_row(
        "Vigas_Center_Gate",
        start_pos=Vector((-1.5, -3.32, 0)),
        end_pos=Vector((1.5, -3.32, 0)),
        count=5,
        z_offset=3.55,
        protrusion_dir=Vector((0, -1, 0)),
        protrusion_len=viga_protrusion,
        radius=viga_radius,
        collection=col_vigas,
        mat_wood=mat_wood
    )
    
    # 6. West Tier 2 - Front facade (Facing -Y)
    create_vigas_row(
        "Vigas_West_T2_Front",
        start_pos=Vector((-5.0, -2.62, 0)),
        end_pos=Vector((-1.4, -2.62, 0)),
        count=5,
        z_offset=7.45,
        protrusion_dir=Vector((0, -1, 0)),
        protrusion_len=viga_protrusion,
        radius=viga_radius,
        collection=col_vigas,
        mat_wood=mat_wood
    )
    # 7. West Tier 2 - Side facade (Facing -X)
    create_vigas_row(
        "Vigas_West_T2_Side",
        start_pos=Vector((-5.42, -2.2, 0)),
        end_pos=Vector((-5.42, 1.0, 0)),
        count=5,
        z_offset=7.45,
        protrusion_dir=Vector((-1, 0, 0)),
        protrusion_len=viga_protrusion,
        radius=viga_radius,
        collection=col_vigas,
        mat_wood=mat_wood
    )
    
    # 8. East Tier 2 - Front facade (Facing -Y)
    create_vigas_row(
        "Vigas_East_T2_Front",
        start_pos=Vector((1.6, -2.52, 0)),
        end_pos=Vector((5.2, -2.52, 0)),
        count=5,
        z_offset=7.20,
        protrusion_dir=Vector((0, -1, 0)),
        protrusion_len=viga_protrusion,
        radius=viga_radius,
        collection=col_vigas,
        mat_wood=mat_wood
    )
    # 9. East Tier 2 - Cantilever support vigas underneath upper floor
    create_vigas_row(
        "Vigas_East_T2_Cantilever",
        start_pos=Vector((1.28, -2.2, 0)),
        end_pos=Vector((1.28, 1.4, 0)),
        count=6,
        z_offset=4.05,
        protrusion_dir=Vector((-1, 0, 0)),
        protrusion_len=0.85,
        radius=0.105,
        collection=col_vigas,
        mat_wood=mat_wood
    )
    
    # 10. Watchtower - Vigas on all 4 faces below the battlements!
    create_vigas_row(
        "Vigas_Tower_Front",
        start_pos=Vector((-4.0, 1.18, 0)),
        end_pos=Vector((-1.2, 1.18, 0)),
        count=4,
        z_offset=12.5,
        protrusion_dir=Vector((0, -1, 0)),
        protrusion_len=0.75,
        radius=0.095,
        collection=col_vigas,
        mat_wood=mat_wood
    )
    create_vigas_row(
        "Vigas_Tower_Back",
        start_pos=Vector((-4.0, 4.42, 0)),
        end_pos=Vector((-1.2, 4.42, 0)),
        count=4,
        z_offset=12.5,
        protrusion_dir=Vector((0, 1, 0)),
        protrusion_len=0.75,
        radius=0.095,
        collection=col_vigas,
        mat_wood=mat_wood
    )
    create_vigas_row(
        "Vigas_Tower_Left",
        start_pos=Vector((-4.22, 1.4, 0)),
        end_pos=Vector((-4.22, 4.2, 0)),
        count=4,
        z_offset=12.5,
        protrusion_dir=Vector((-1, 0, 0)),
        protrusion_len=0.75,
        radius=0.095,
        collection=col_vigas,
        mat_wood=mat_wood
    )
    create_vigas_row(
        "Vigas_Tower_Right",
        start_pos=Vector((-0.98, 1.4, 0)),
        end_pos=Vector((-0.98, 4.2, 0)),
        count=4,
        z_offset=12.5,
        protrusion_dir=Vector((1, 0, 0)),
        protrusion_len=0.75,
        radius=0.095,
        collection=col_vigas,
        mat_wood=mat_wood
    )
    
    # 11. Shrine Tier 3 - Vigas below dome
    create_vigas_row(
        "Vigas_Shrine_Front",
        start_pos=Vector((1.6, -1.42, 0)),
        end_pos=Vector((4.4, -1.42, 0)),
        count=4,
        z_offset=10.0,
        protrusion_dir=Vector((0, -1, 0)),
        protrusion_len=0.65,
        radius=0.09,
        collection=col_vigas,
        mat_wood=mat_wood
    )
    
    # -------------------------------------------------------------------------
    # 8. CIRCULATION & INTERCONNECTIVITY
    # -------------------------------------------------------------------------
    
    # 1. Main Exterior Mudbrick Stairs climbing to West Terrace
    create_exterior_stairs(
        "Stairs_Plaza_To_West_Terrace",
        start_pos=Vector((-6.8, -4.5, 0.0)),
        count=14,
        width=1.35,
        rise=0.28,
        run=0.35,
        dir_vec=Vector((0, 1, 0)),
        collection=col_circulation,
        mat_adobe=mat_accent
    )
    
    # 2. Exterior Mudbrick Stairs climbing from West Terrace up to Tier 2 Terrace
    create_exterior_stairs(
        "Stairs_West_T1_To_T2",
        start_pos=Vector((-1.3, -0.6, 4.2)),
        count=12,
        width=1.1,
        rise=0.29,
        run=0.32,
        dir_vec=Vector((0, 1, 0)),
        collection=col_circulation,
        mat_adobe=mat_accent
    )
    
    # 3. Elevated Wooden Bridge connecting West Tier 2 and East Tier 2 over central alleyway
    create_wooden_bridge(
        "Bridge_Upper_Alley_Walkway",
        start_pt=Vector((-1.0, -0.5, 7.8)),
        end_pt=Vector((1.3, -0.5, 7.5)),
        width=1.1,
        collection=col_circulation,
        mat_wood=mat_wood
    )
    
    # 4. Rustic Wooden Ladder on East Ground to access Ground Roof
    create_wooden_ladder(
        "Ladder_East_Ground_To_Terrace",
        bottom_pos=Vector((6.2, -4.2, 0.0)),
        top_pos=Vector((5.6, -3.2, 4.0)),
        width=0.55,
        collection=col_circulation,
        mat_wood=mat_wood
    )
    
    # 5. Wooden Ladder on East Tier 2 climbing up to Shrine Dome Terrace
    create_wooden_ladder(
        "Ladder_East_T2_To_Shrine",
        bottom_pos=Vector((4.8, 1.8, 7.5)),
        top_pos=Vector((4.2, 1.0, 10.3)),
        width=0.52,
        collection=col_circulation,
        mat_wood=mat_wood
    )
    
    # -------------------------------------------------------------------------
    # 9. DOORS, ARCHED WINDOWS & VENTILATION SLITS
    # -------------------------------------------------------------------------
    
    # West Ground Main Door
    create_wooden_door(
        "Door_West_Ground",
        loc=Vector((-3.8, -3.45, 0.0)),
        rot_z=0.0,
        width=1.3,
        height=2.3,
        collection=col_openings,
        mat_wood=mat_wood,
        mat_metal=mat_metal
    )
    create_arched_opening(
        "Arch_West_Door_Frame",
        loc=Vector((-3.8, -3.42, 0.0)),
        rot_z=0.0,
        width=1.45,
        height=2.5,
        depth=0.3,
        collection=col_openings,
        mat_frame=mat_accent,
        mat_interior=mat_interior,
        with_wood_lintel=True,
        with_mashrabiya=False,
        mat_wood=mat_wood
    )
    
    # East Ground Main Door
    create_wooden_door(
        "Door_East_Ground",
        loc=Vector((3.8, -3.35, 0.0)),
        rot_z=0.0,
        width=1.25,
        height=2.3,
        collection=col_openings,
        mat_wood=mat_wood,
        mat_metal=mat_metal
    )
    create_arched_opening(
        "Arch_East_Door_Frame",
        loc=Vector((3.8, -3.32, 0.0)),
        rot_z=0.0,
        width=1.4,
        height=2.5,
        depth=0.3,
        collection=col_openings,
        mat_frame=mat_accent,
        mat_interior=mat_interior,
        with_wood_lintel=True,
        with_mashrabiya=False,
        mat_wood=mat_wood
    )
    
    # Upper Terrace Doors
    create_wooden_door(
        "Door_West_Tier2_Balcony",
        loc=Vector((-3.2, -2.62, 4.2)),
        rot_z=0.0,
        width=1.1,
        height=2.1,
        collection=col_openings,
        mat_wood=mat_wood,
        mat_metal=mat_metal
    )
    create_wooden_door(
        "Door_East_Tier2_Bridge",
        loc=Vector((1.3, -0.5, 4.0)),
        rot_z=math.pi / 2,
        width=1.05,
        height=2.05,
        collection=col_openings,
        mat_wood=mat_wood,
        mat_metal=mat_metal
    )
    
    # Arched Windows with deep reveals, wooden lintels & mashrabiya grills
    create_arched_opening(
        "Window_West_G_1",
        loc=Vector((-5.4, -3.42, 1.5)),
        rot_z=0.0,
        width=0.85,
        height=1.2,
        depth=0.45,
        collection=col_openings,
        mat_frame=mat_accent,
        mat_interior=mat_interior,
        with_wood_lintel=True,
        with_mashrabiya=True,
        mat_wood=mat_wood
    )
    create_arched_opening(
        "Window_East_G_1",
        loc=Vector((5.2, -3.32, 1.5)),
        rot_z=0.0,
        width=0.85,
        height=1.2,
        depth=0.45,
        collection=col_openings,
        mat_frame=mat_accent,
        mat_interior=mat_interior,
        with_wood_lintel=True,
        with_mashrabiya=True,
        mat_wood=mat_wood
    )
    create_arched_opening(
        "Window_West_T2_Front",
        loc=Vector((-4.5, -2.62, 5.5)),
        rot_z=0.0,
        width=0.8,
        height=1.1,
        depth=0.42,
        collection=col_openings,
        mat_frame=mat_accent,
        mat_interior=mat_interior,
        with_wood_lintel=True,
        with_mashrabiya=True,
        mat_wood=mat_wood
    )
    create_arched_opening(
        "Window_East_T2_Front",
        loc=Vector((2.4, -2.52, 5.3)),
        rot_z=0.0,
        width=0.8,
        height=1.1,
        depth=0.42,
        collection=col_openings,
        mat_frame=mat_accent,
        mat_interior=mat_interior,
        with_wood_lintel=True,
        with_mashrabiya=True,
        mat_wood=mat_wood
    )
    create_arched_opening(
        "Window_East_T2_Side",
        loc=Vector((5.52, -0.4, 5.3)),
        rot_z=math.pi / 2,
        width=0.85,
        height=1.15,
        depth=0.42,
        collection=col_openings,
        mat_frame=mat_accent,
        mat_interior=mat_interior,
        with_wood_lintel=True,
        with_mashrabiya=True,
        mat_wood=mat_wood
    )
    
    # -------------------------------------------------------------------------
    # 10. PROPS & DESERT LIVING ATMOSPHERE
    # -------------------------------------------------------------------------
    
    # 1. Shading Pergola on West Terrace
    create_wooden_pergola(
        "Pergola_West_Terrace",
        loc=(-3.5, 0.4, 4.2),
        size=(3.2, 2.4, 2.2),
        collection=col_props,
        mat_wood=mat_wood
    )
    
    # 2. Bedouin Striped Fabric Awnings / Sunshades
    create_fabric_awning(
        "Canopy_Alley_Entrance",
        corners=[
            Vector((-1.6, -4.5, 3.4)),
            Vector((1.6, -4.5, 3.3)),
            Vector((1.8, -2.8, 3.8)),
            Vector((-1.8, -2.8, 3.9)),
        ],
        sag=0.28,
        collection=col_props,
        mat_fabric=mat_fabric
    )
    for pole_pt in [Vector((-1.6, -4.5, 0.0)), Vector((1.6, -4.5, 0.0))]:
        p_mesh = bpy.data.meshes.new("Canopy_Pole_Mesh")
        p_obj = bpy.data.objects.new("Canopy_Pole", p_mesh)
        col_props.objects.link(p_obj)
        p_bm = bmesh.new()
        bmesh.ops.create_cone(p_bm, cap_ends=True, segments=8, radius1=0.055, radius2=0.045, depth=3.4)
        bmesh.ops.translate(p_bm, vec=Vector((0, 0, 1.7)), verts=p_bm.verts)
        p_bm.to_mesh(p_mesh)
        p_bm.free()
        p_obj.location = pole_pt
        p_obj.data.materials.append(mat_wood)
        
    create_fabric_awning(
        "Canopy_East_Balcony",
        corners=[
            Vector((1.8, -2.2, 7.3)),
            Vector((3.8, -2.2, 7.2)),
            Vector((3.8, -0.6, 7.6)),
            Vector((1.8, -0.6, 7.6)),
        ],
        sag=0.22,
        collection=col_props,
        mat_fabric=mat_fabric
    )
    
    # 3. Hanging Woven Kilim Carpets draped over rooftop parapets
    create_hanging_carpet(
        "Carpet_West_Terrace",
        loc=Vector((-4.5, -3.42, 4.2 + 0.75)),
        rot_z=0.0,
        width=1.35,
        drop_length=1.1,
        collection=col_props,
        mat_carpet=mat_carpet
    )
    create_hanging_carpet(
        "Carpet_East_Balcony",
        loc=Vector((4.5, -2.52, 7.5 + 0.75)),
        rot_z=0.0,
        width=1.2,
        drop_length=1.0,
        collection=col_props,
        mat_carpet=mat_carpet
    )
    
    # 4. Terracotta Amphoras & Water Jars
    pot_clusters = [
        (Vector((-1.8, -3.8, 0.0)), 1.15),
        (Vector((-2.1, -3.5, 0.0)), 0.85),
        (Vector((-1.5, -3.4, 0.0)), 0.65),
        (Vector((1.8, -3.6, 0.0)), 1.2),
        (Vector((2.1, -3.8, 0.0)), 0.9),
        (Vector((-2.2, -1.8, 4.2)), 1.0),
        (Vector((-2.5, -2.0, 4.2)), 0.75),
        (Vector((5.2, -1.5, 4.0)), 1.1),
        (Vector((5.5, -1.2, 4.0)), 0.8),
        (Vector((4.2, 0.8, 7.5)), 0.95),
        (Vector((4.4, 0.4, 7.5)), 0.7),
    ]
    for i, (pot_pos, p_scale) in enumerate(pot_clusters):
        create_terracotta_pot(
            f"Terracotta_Pot_{i}",
            loc=pot_pos,
            scale=p_scale,
            collection=col_props,
            mat_pot=mat_pot
        )
        
    # 5. Wooden Crates and Barrels in the alleyway
    crate_defs = [
        (Vector((1.6, -1.8, 0.0)), Vector((0.75, 0.75, 0.75)), 0.2),
        (Vector((1.5, -1.0, 0.0)), Vector((0.65, 0.65, 0.65)), -0.15),
        (Vector((1.55, -1.0, 0.65)), Vector((0.55, 0.55, 0.55)), 0.35),
        (Vector((-1.5, -1.5, 0.0)), Vector((0.8, 0.8, 0.8)), 0.1),
    ]
    for i, (c_pos, c_size, c_rot) in enumerate(crate_defs):
        c_mesh = bpy.data.meshes.new(f"Market_Crate_{i}_Mesh")
        c_obj = bpy.data.objects.new(f"Market_Crate_{i}", c_mesh)
        col_props.objects.link(c_obj)
        c_bm = bmesh.new()
        bmesh.ops.create_cube(c_bm, size=1.0)
        bmesh.ops.scale(c_bm, vec=c_size, verts=c_bm.verts)
        bmesh.ops.translate(c_bm, vec=Vector((0, 0, c_size.z / 2.0)), verts=c_bm.verts)
        c_bm.to_mesh(c_mesh)
        c_bm.free()
        c_obj.location = c_pos
        c_obj.rotation_euler.z = c_rot
        c_obj.data.materials.append(mat_wood)
        
    # -------------------------------------------------------------------------
    # 11. DESERT VEGETATION (DATE PALM TREES)
    # -------------------------------------------------------------------------
    # Beautiful date palms flanking the desert plaza
    create_date_palm("Date_Palm_East", loc=Vector((7.8, -4.8, 0.0)), height=7.2, collection=col_vegetation, mat_trunk=mat_trunk, mat_leaves=mat_leaves)
    create_date_palm("Date_Palm_West", loc=Vector((-8.2, -5.2, 0.0)), height=6.0, collection=col_vegetation, mat_trunk=mat_trunk, mat_leaves=mat_leaves)
    
    # -------------------------------------------------------------------------
    # 12. LIGHTING & CAMERA SETUP
    # -------------------------------------------------------------------------
    
    # Warm Late-Afternoon Desert Sun Light
    sun_data = bpy.data.lights.new(name="Desert_Sun", type='SUN')
    sun_data.energy = 5.2
    sun_data.color = (1.0, 0.90, 0.76) # Warm golden desert sunlight
    sun_data.angle = math.radians(2.5) # Soft shadow penumbra
    
    sun_obj = bpy.data.objects.new(name="Desert_Sun_Obj", object_data=sun_data)
    col_lighting.objects.link(sun_obj)
    sun_obj.location = Vector((12.0, -16.0, 22.0))
    sun_obj.rotation_euler = (math.radians(52.0), math.radians(12.0), math.radians(-32.0))
    
    # Soft Sky Fill Light
    sky_data = bpy.data.lights.new(name="Desert_Sky_Fill", type='SUN')
    sky_data.energy = 1.3
    sky_data.color = (0.72, 0.86, 1.0)
    sky_obj = bpy.data.objects.new(name="Desert_Sky_Fill_Obj", object_data=sky_data)
    col_lighting.objects.link(sky_obj)
    sky_obj.location = Vector((-10.0, 10.0, 20.0))
    sky_obj.rotation_euler = (math.radians(140.0), 0.0, math.radians(45.0))
    
    # Camera setup (Heroic 3/4 framing)
    cam_data = bpy.data.cameras.new(name="Village_Hero_Camera")
    cam_data.lens = 36.0
    cam_data.clip_start = 0.1
    cam_data.clip_end = 300.0
    
    cam_obj = bpy.data.objects.new(name="Village_Hero_Camera", object_data=cam_data)
    col_lighting.objects.link(cam_obj)
    cam_pos = Vector((-11.8, -17.2, 7.2))
    target = Vector((0.0, -0.6, 4.4))
    cam_obj.location = cam_pos
    direction = target - cam_pos
    cam_obj.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    bpy.context.scene.camera = cam_obj
    
    # Setup desert world background
    world = bpy.context.scene.world
    if not world:
        world = bpy.data.worlds.new("Desert_Sky_World")
        bpy.context.scene.world = world
    world.use_nodes = True
    wnodes = world.node_tree.nodes
    wlinks = world.node_tree.links
    wnodes.clear()
    
    wout = wnodes.new('ShaderNodeOutputWorld')
    wbg = wnodes.new('ShaderNodeBackground')
    wlinks.new(wbg.outputs['Background'], wout.inputs['Surface'])
    
    wtc = wnodes.new('ShaderNodeTexCoord')
    wgrad = wnodes.new('ShaderNodeTexGradient')
    wgrad.gradient_type = 'LINEAR'
    wmap = wnodes.new('ShaderNodeMapping')
    wmap.inputs['Rotation'].default_value = (0, math.radians(90), 0)
    wlinks.new(wtc.outputs['Generated'], wmap.inputs['Vector'])
    wlinks.new(wmap.outputs['Vector'], wgrad.inputs['Vector'])
    
    wramp = wnodes.new('ShaderNodeValToRGB')
    wramp.color_ramp.elements[0].position = 0.2
    wramp.color_ramp.elements[0].color = (0.95, 0.82, 0.65, 1.0)
    wramp.color_ramp.elements.new(0.5)
    wramp.color_ramp.elements[1].color = (0.70, 0.85, 0.98, 1.0)
    wramp.color_ramp.elements[2].position = 1.0
    wramp.color_ramp.elements[2].color = (0.35, 0.60, 0.88, 1.0)
    wlinks.new(wgrad.outputs['Fac'], wramp.inputs['Fac'])
    wlinks.new(wramp.outputs['Color'], wbg.inputs['Color'])
    wbg.inputs['Strength'].default_value = 1.35
    
    # Set viewport shading to RENDERED
    for area in bpy.context.screen.areas:
        if area.type == 'VIEW_3D':
            for space in area.spaces:
                if space.type == 'VIEW_3D':
                    space.region_3d.view_perspective = 'CAMERA'
                    space.shading.type = 'RENDERED'
                    
    return {
        "status": "success",
        "objects_created": len(root_col.all_objects),
        "collections": [c.name for c in root_col.children]
    }

if __name__ == "__main__":
    res = build_desert_village()
    print(res)
