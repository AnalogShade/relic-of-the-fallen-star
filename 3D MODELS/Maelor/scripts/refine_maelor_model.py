import bpy
import bmesh
import math
from mathutils import Vector, Euler, Matrix, Quaternion
import os
import shutil

def reset_scene():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    
    for block in bpy.data.meshes:
        if block.users == 0:
            bpy.data.meshes.remove(block)
    for block in bpy.data.materials:
        if block.users == 0:
            bpy.data.materials.remove(block)
    for block in bpy.data.curves:
        if block.users == 0:
            bpy.data.curves.remove(block)
    for block in bpy.data.lights:
        if block.users == 0:
            bpy.data.lights.remove(block)
    for block in bpy.data.cameras:
        if block.users == 0:
            bpy.data.cameras.remove(block)

def get_or_create_collection(name, parent_coll=None):
    if name in bpy.data.collections:
        return bpy.data.collections[name]
    coll = bpy.data.collections.new(name)
    if parent_coll:
        parent_coll.children.link(coll)
    else:
        bpy.context.scene.collection.children.link(coll)
    return coll

def create_pbr_material(name, base_color, roughness=0.7, metallic=0.0, specular=0.5, 
                        emission_color=(0,0,0,1), emission_strength=0.0):
    if name in bpy.data.materials:
        mat = bpy.data.materials[name]
    else:
        mat = bpy.data.materials.new(name=name)
        mat.use_nodes = True
    
    nodes = mat.node_tree.nodes
    principled = nodes.get("Principled BSDF")
    if principled:
        principled.inputs["Base Color"].default_value = base_color
        principled.inputs["Roughness"].default_value = roughness
        principled.inputs["Metallic"].default_value = metallic
        if "Specular IOR Level" in principled.inputs:
            principled.inputs["Specular IOR Level"].default_value = specular
        elif "Specular" in principled.inputs:
            principled.inputs["Specular"].default_value = specular
        if "Emission Color" in principled.inputs:
            principled.inputs["Emission Color"].default_value = emission_color
            principled.inputs["Emission Strength"].default_value = emission_strength
    return mat

def create_materials():
    mats = {}
    # Sophisticated palette based on Maelor 2.png
    mats["Cloth_Green_Poncho"] = create_pbr_material("M_Poncho_Green", (0.28, 0.35, 0.22, 1.0), roughness=0.82)
    mats["Cloth_Poncho_Trim"] = create_pbr_material("M_Poncho_Trim", (0.68, 0.62, 0.50, 1.0), roughness=0.88)
    mats["Cloth_Tunic_Beige"] = create_pbr_material("M_Tunic_Beige", (0.66, 0.60, 0.50, 1.0), roughness=0.85)
    mats["Cloth_Tunic_Emblem"] = create_pbr_material("M_Tunic_Emblem", (0.42, 0.48, 0.38, 1.0), roughness=0.85)
    mats["Cloth_Scarf_Rust"] = create_pbr_material("M_Scarf_Rust", (0.48, 0.22, 0.15, 1.0), roughness=0.82)
    mats["Leather_Dark"] = create_pbr_material("M_Leather_Dark", (0.20, 0.13, 0.08, 1.0), roughness=0.52, specular=0.6)
    mats["Leather_Warm"] = create_pbr_material("M_Leather_Warm", (0.28, 0.18, 0.11, 1.0), roughness=0.58, specular=0.55)
    mats["Pants_Earthy"] = create_pbr_material("M_Pants_Earthy", (0.30, 0.21, 0.15, 1.0), roughness=0.85)
    mats["Skin_Elder"] = create_pbr_material("M_Skin_Elder", (0.78, 0.58, 0.48, 1.0), roughness=0.52, specular=0.45)
    mats["Eye_Cornea"] = create_pbr_material("M_Eye_Cornea", (0.12, 0.08, 0.06, 1.0), roughness=0.08, specular=0.9)
    mats["Hair_White"] = create_pbr_material("M_Hair_White", (0.92, 0.90, 0.86, 1.0), roughness=0.60, specular=0.4)
    mats["Wood_Staff"] = create_pbr_material("M_Wood_Staff", (0.32, 0.22, 0.14, 1.0), roughness=0.75)
    mats["Wood_Bark_Knot"] = create_pbr_material("M_Wood_Bark_Knot", (0.24, 0.16, 0.10, 1.0), roughness=0.85)
    mats["Crystal_Magic"] = create_pbr_material("M_Crystal_Magic", (0.35, 0.78, 1.0, 1.0), roughness=0.08, specular=0.95,
                                               emission_color=(0.28, 0.82, 1.0, 1.0), emission_strength=4.5)
    mats["Brass_Amulet"] = create_pbr_material("M_Brass_Amulet", (0.78, 0.62, 0.28, 1.0), roughness=0.32, metallic=0.8, specular=0.7)
    mats["Herbs_Leaf"] = create_pbr_material("M_Herbs_Leaf", (0.16, 0.42, 0.14, 1.0), roughness=0.65)
    mats["Berries_Grape"] = create_pbr_material("M_Berries_Grape", (0.42, 0.18, 0.48, 1.0), roughness=0.35, specular=0.7)
    mats["Rope_Hemp"] = create_pbr_material("M_Rope_Hemp", (0.60, 0.54, 0.42, 1.0), roughness=0.9)
    return mats

def assign_mat(obj, mat):
    if not obj or not mat:
        return
    if len(obj.data.materials) == 0:
        obj.data.materials.append(mat)
    else:
        obj.data.materials[0] = mat

def link_to_collection(obj, coll):
    for c in obj.users_collection:
        c.objects.unlink(obj)
    coll.objects.link(obj)

def smooth_object(obj):
    if obj.type == 'MESH':
        for poly in obj.data.polygons:
            poly.use_smooth = True

def add_subsurf(obj, levels=1, render_levels=2):
    mod = obj.modifiers.new("Subdivision", 'SUBSURF')
    mod.levels = levels
    mod.render_levels = render_levels
    return mod

# -------------------------------------------------------------
# DETAILED PROCEDURAL GEOMETRY BUILDERS
# -------------------------------------------------------------

def build_refined_head(c_head, mats):
    # Head mesh with sculpted elder features (deep eye sockets, brow arch, cheekbones)
    mesh = bpy.data.meshes.new("Maelor_Head_Mesh")
    obj = bpy.data.objects.new("Maelor_Head", mesh)
    
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=28, v_segments=20, radius=0.11)
    
    # Sculpt cranial and facial shape
    for v in bm.verts:
        # Flatten slightly laterally (temples)
        if abs(v.co.x) > 0.05 and v.co.z > 0:
            v.co.x *= 0.94
        # Eye socket hollows
        if v.co.y < -0.05 and abs(v.co.x) > 0.02 and abs(v.co.x) < 0.065 and v.co.z > -0.02 and v.co.z < 0.03:
            v.co.y += 0.018 # indent for eye sockets
        # Cheekbone definition
        if v.co.y < -0.04 and abs(v.co.x) > 0.06 and v.co.z > -0.04 and v.co.z < 0.01:
            v.co.x *= 1.08
            v.co.y -= 0.012
        # Chin taper
        if v.co.z < -0.06:
            v.co.x *= 0.85
            v.co.y += 0.02
            
    bm.to_mesh(mesh)
    bm.free()
    
    obj.location = (0, -0.01, 1.20)
    smooth_object(obj)
    add_subsurf(obj, levels=1)
    assign_mat(obj, mats["Skin_Elder"])
    link_to_collection(obj, c_head)

    # Expressive Eyeballs with pupils
    for side, sign in [("L", 1), ("R", -1)]:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=0.018, 
                                             location=(sign * 0.038, -0.096, 1.21))
        eye = bpy.context.active_object
        eye.name = f"Maelor_Eye_{side}"
        smooth_object(eye)
        assign_mat(eye, mats["Eye_Cornea"])
        link_to_collection(eye, c_head)

    # Wrinkled Brow Arches
    for side, sign in [("L", 1), ("R", -1)]:
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.016, depth=0.065, 
                                            location=(sign * 0.040, -0.102, 1.232))
        brow = bpy.context.active_object
        brow.name = f"Maelor_Brow_{side}"
        brow.rotation_euler = (math.radians(-10), math.radians(sign * 25), math.radians(sign * -15))
        brow.scale = (0.7, 1.1, 1.0)
        bpy.ops.object.transform_apply(rotation=True, scale=True)
        smooth_object(brow)
        add_subsurf(brow, levels=1)
        assign_mat(brow, mats["Skin_Elder"])
        link_to_collection(brow, c_head)

    # Sculpted Fleshy Gnome Nose
    mesh_nose = bpy.data.meshes.new("Maelor_Nose_Mesh")
    obj_nose = bpy.data.objects.new("Maelor_Nose", mesh_nose)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=18, v_segments=14, radius=0.034)
    for v in bm.verts:
        # Bulbous tip pointing slightly down and forward
        if v.co.y < 0:
            v.co.y *= 1.35
            v.co.z -= 0.005
        # Bridge tapering up to brow
        if v.co.z > 0.01:
            v.co.x *= 0.65
            v.co.y *= 0.85
    bm.to_mesh(mesh_nose)
    bm.free()
    obj_nose.location = (0, -0.118, 1.175)
    smooth_object(obj_nose)
    add_subsurf(obj_nose, levels=1)
    assign_mat(obj_nose, mats["Skin_Elder"])
    link_to_collection(obj_nose, c_head)

    # Pointed Elven Ears with helix rim
    for side, sign in [("L", 1), ("R", -1)]:
        mesh_ear = bpy.data.meshes.new(f"Maelor_Ear_Mesh_{side}")
        obj_ear = bpy.data.objects.new(f"Maelor_Ear_{side}", mesh_ear)
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=14, 
                              radius1=0.034, depth=0.16)
        # Flatten and curve back
        for v in bm.verts:
            v.co.x *= 0.32 # Flattened ear
            if v.co.z > 0.02:
                # Tip curves slightly backward
                v.co.y += 0.03 * ((v.co.z - 0.02) / 0.08)
        bm.to_mesh(mesh_ear)
        bm.free()
        obj_ear.location = (sign * 0.132, 0.0, 1.21)
        obj_ear.rotation_euler = (math.radians(-8), math.radians(sign * 78), math.radians(sign * -15))
        smooth_object(obj_ear)
        add_subsurf(obj_ear, levels=1)
        assign_mat(obj_ear, mats["Skin_Elder"])
        link_to_collection(obj_ear, c_head)

def build_refined_beard_mustache(c_head, mats):
    # Bushy Mustache: sweeping curved locks
    for side, sign in [("L", 1), ("R", -1)]:
        # Sweeping bezier curve converted to mesh
        curve_data = bpy.data.curves.new(name=f"Curve_Mustache_{side}", type='CURVE')
        curve_data.dimensions = '3D'
        curve_data.bevel_depth = 0.022
        curve_data.bevel_resolution = 4
        spline = curve_data.splines.new('BEZIER')
        spline.bezier_points.add(2)
        
        p0, p1, p2 = spline.bezier_points[0], spline.bezier_points[1], spline.bezier_points[2]
        p0.co = (sign * 0.015, -0.132, 1.165)
        p0.handle_right = (sign * 0.045, -0.145, 1.155)
        p0.radius = 0.7
        
        p1.co = (sign * 0.065, -0.140, 1.140)
        p1.handle_left = (sign * 0.050, -0.142, 1.150)
        p1.handle_right = (sign * 0.085, -0.130, 1.120)
        p1.radius = 1.0
        
        p2.co = (sign * 0.105, -0.115, 1.095)
        p2.handle_left = (sign * 0.095, -0.122, 1.110)
        p2.radius = 0.3
        
        must_obj = bpy.data.objects.new(f"Maelor_Mustache_{side}", curve_data)
        assign_mat(must_obj, mats["Hair_White"])
        link_to_collection(must_obj, c_head)

    # Main Beard: Sculpted flowing mass with multiple layered locks
    # 1. Center Braided/Tapered Beard Trunk
    mesh_bcenter = bpy.data.meshes.new("Maelor_Beard_Center_Mesh")
    obj_bcenter = bpy.data.objects.new("Maelor_Beard_Center", mesh_bcenter)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=18, 
                          radius1=0.085, depth=0.40)
    for v in bm.verts:
        # Invert cone (tip down)
        v.co.z = -v.co.z
        # Flatten front-to-back slightly
        v.co.y *= 0.70
        # Flow forward and taper gracefully to a point
        if v.co.z < 0:
            factor = abs(v.co.z) / 0.20
            v.co.y -= 0.04 * factor
            v.co.x *= (1.0 - 0.65 * factor)
    bm.to_mesh(mesh_bcenter)
    bm.free()
    obj_bcenter.location = (0, -0.142, 0.98)
    smooth_object(obj_bcenter)
    add_subsurf(obj_bcenter, levels=1)
    assign_mat(obj_bcenter, mats["Hair_White"])
    link_to_collection(obj_bcenter, c_head)

    # 2. Side Beard Locks (Left and Right jawline waves)
    for side, sign in [("L", 1), ("R", -1)]:
        mesh_bside = bpy.data.meshes.new(f"Maelor_Beard_Side_Mesh_{side}")
        obj_bside = bpy.data.objects.new(f"Maelor_Beard_Side_{side}", mesh_bside)
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=14, 
                              radius1=0.065, depth=0.32)
        for v in bm.verts:
            v.co.z = -v.co.z
            v.co.y *= 0.65
            if v.co.z < 0:
                f = abs(v.co.z) / 0.16
                v.co.x += sign * 0.02 * f
                v.co.y -= 0.02 * f
        bm.to_mesh(mesh_bside)
        bm.free()
        obj_bside.location = (sign * 0.075, -0.125, 1.02)
        obj_bside.rotation_euler = (math.radians(10), math.radians(sign * -12), 0)
        smooth_object(obj_bside)
        add_subsurf(obj_bside, levels=1)
        assign_mat(obj_bside, mats["Hair_White"])
        link_to_collection(obj_bside, c_head)

def build_refined_hood_cowl(c_clothing, mats):
    # Organic heavy wool hood with folded seam and deep face shadow
    mesh_hood = bpy.data.meshes.new("Maelor_Hood_Mesh")
    obj_hood = bpy.data.objects.new("Maelor_Hood", mesh_hood)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=26, v_segments=18, radius=0.165)
    
    # Cut open face framing
    verts_del = [v for v in bm.verts if v.co.y < -0.015 and v.co.z < 0.085]
    bmesh.ops.delete(bm, geom=verts_del, context='VERTS')
    
    # Shape hood folds and draped back
    for v in bm.verts:
        # Rounded fullness over crown
        if v.co.z > 0.08:
            v.co.y += 0.05 * ((v.co.z - 0.08) / 0.08)
        # Deep cheek wrap
        if v.co.z < 0.02 and abs(v.co.x) < 0.14:
            if v.co.y < 0:
                v.co.y -= 0.015 # protrude rim forward around face
        # Base flare over neck
        if v.co.z < -0.05:
            v.co.x *= 1.22
            v.co.y *= 1.15
            v.co.z -= 0.025
    bm.to_mesh(mesh_hood)
    bm.free()
    
    obj_hood.location = (0, 0.015, 1.21)
    smooth_object(obj_hood)
    mod_sol = obj_hood.modifiers.new("Solidify", 'SOLIDIFY')
    mod_sol.thickness = 0.016
    mod_sol.offset = 1.0
    add_subsurf(obj_hood, levels=1)
    assign_mat(obj_hood, mats["Cloth_Green_Poncho"])
    link_to_collection(obj_hood, c_clothing)

    # Scarf / Cowl: Wrapped chunky woolen neck roll
    bpy.ops.mesh.primitive_torus_add(major_radius=0.145, minor_radius=0.055, 
                                     major_segments=28, minor_segments=14,
                                     location=(0, -0.015, 1.07))
    obj_cowl = bpy.context.active_object
    obj_cowl.name = "Maelor_Scarf_Cowl"
    bm = bmesh.new()
    bm.from_mesh(obj_cowl.data)
    for v in bm.verts:
        # Slant down in front
        if v.co.y < 0:
            v.co.z -= 0.025
            v.co.y -= 0.015
        # Tuck slightly behind the beard on front center
        if v.co.y < -0.08 and abs(v.co.x) < 0.08:
            v.co.y += 0.025
    bm.to_mesh(obj_cowl.data)
    bm.free()
    obj_cowl.scale = (1.14, 0.96, 0.82)
    bpy.ops.object.transform_apply(scale=True)
    smooth_object(obj_cowl)
    add_subsurf(obj_cowl, levels=1)
    assign_mat(obj_cowl, mats["Cloth_Scarf_Rust"])
    link_to_collection(obj_cowl, c_clothing)

def build_refined_poncho_tunic(c_clothing, mats):
    # Poncho with realistic fabric drape, folded edges and decorative lower trim
    mesh_p = bpy.data.meshes.new("Maelor_Poncho_Mesh")
    obj_p = bpy.data.objects.new("Maelor_Poncho", mesh_p)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=False, cap_tris=False, segments=32, 
                          radius1=0.40, radius2=0.175, depth=0.55)
    # Front split
    del_v = [v for v in bm.verts if v.co.y < -0.035 and abs(v.co.x) < 0.12]
    bmesh.ops.delete(bm, geom=del_v, context='VERTS')
    
    # Sculpt poncho folds draping naturally over shoulders and A-pose arms
    for v in bm.verts:
        # Shoulder contouring
        if v.co.z > 0.08:
            v.co.x *= 1.26
            v.co.y *= 0.88
        # Lower hem folds
        if v.co.z < -0.05:
            # Flaps hang lower on sides and back
            if abs(v.co.x) > 0.22:
                v.co.z -= 0.09 * (abs(v.co.x) / 0.40)
            if v.co.y > 0.05:
                # Back droop
                v.co.z -= 0.04
            # Organic subtle wavy hem
            v.co.z += 0.012 * math.sin(v.co.x * 25.0)
    bm.to_mesh(mesh_p)
    bm.free()
    obj_p.location = (0, -0.01, 0.85)
    smooth_object(obj_p)
    mod_s = obj_p.modifiers.new("Solidify", 'SOLIDIFY')
    mod_s.thickness = 0.016
    add_subsurf(obj_p, levels=1)
    assign_mat(obj_p, mats["Cloth_Green_Poncho"])
    link_to_collection(obj_p, c_clothing)

    # Decorative Poncho Hem Trim Band (Iconic zig-zag folk band)
    mesh_trim = bpy.data.meshes.new("Maelor_Poncho_Trim_Mesh")
    obj_trim = bpy.data.objects.new("Maelor_Poncho_Trim", mesh_trim)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=False, cap_tris=False, segments=32, 
                          radius1=0.406, radius2=0.365, depth=0.07)
    del_tv = [v for v in bm.verts if v.co.y < -0.04 and abs(v.co.x) < 0.13]
    bmesh.ops.delete(bm, geom=del_tv, context='VERTS')
    for v in bm.verts:
        if abs(v.co.x) > 0.22:
            v.co.z -= 0.09 * (abs(v.co.x) / 0.40)
    bm.to_mesh(mesh_trim)
    bm.free()
    obj_trim.location = (0, -0.01, 0.61)
    smooth_object(obj_trim)
    assign_mat(obj_trim, mats["Cloth_Poncho_Trim"])
    link_to_collection(obj_trim, c_clothing)

    # Inner Tunic (Robe body + skirt)
    mesh_tunic = bpy.data.meshes.new("Maelor_Tunic_Mesh")
    obj_tunic = bpy.data.objects.new("Maelor_Tunic", mesh_tunic)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=24, radius1=0.155, radius2=0.155, depth=0.38)
    for v in bm.verts:
        v.co.x *= 1.05
        v.co.y *= 0.86
    bm.to_mesh(mesh_tunic)
    bm.free()
    obj_tunic.location = (0, 0, 0.90)
    smooth_object(obj_tunic)
    add_subsurf(obj_tunic, levels=1)
    assign_mat(obj_tunic, mats["Cloth_Tunic_Beige"])
    link_to_collection(obj_tunic, c_clothing)

    # Tunic Flared Skirt reaching down to knees
    mesh_tskirt = bpy.data.meshes.new("Maelor_TunicSkirt_Mesh")
    obj_tskirt = bpy.data.objects.new("Maelor_Tunic_Skirt", mesh_tskirt)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=False, cap_tris=False, segments=24, 
                          radius1=0.235, radius2=0.165, depth=0.36)
    for v in bm.verts:
        v.co.x *= 1.06
        v.co.y *= 0.90
        # Gentle front fold
        if v.co.y < 0:
            v.co.y -= 0.015
    bm.to_mesh(mesh_tskirt)
    bm.free()
    obj_tskirt.location = (0, 0.01, 0.57)
    smooth_object(obj_tskirt)
    mod_ts = obj_tskirt.modifiers.new("Solidify", 'SOLIDIFY')
    mod_ts.thickness = 0.012
    add_subsurf(obj_tskirt, levels=1)
    assign_mat(obj_tskirt, mats["Cloth_Tunic_Beige"])
    link_to_collection(obj_tskirt, c_clothing)

    # Front Apron / Sash Panel with Embroidered Tree motif
    bpy.ops.mesh.primitive_cube_add(size=0.10, location=(0, -0.122, 0.56))
    sash = bpy.context.active_object
    sash.name = "Maelor_Tunic_Sash"
    sash.scale = (1.15, 0.12, 2.6)
    bpy.ops.object.transform_apply(scale=True)
    smooth_object(sash)
    add_subsurf(sash, levels=1)
    assign_mat(sash, mats["Cloth_Tunic_Emblem"])
    link_to_collection(sash, c_clothing)

    # Leather Cross-Chest Strap
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.168, depth=0.038, location=(0, -0.01, 0.89))
    strap = bpy.context.active_object
    strap.name = "Maelor_Chest_Strap"
    strap.rotation_euler = (math.radians(16), math.radians(28), 0)
    strap.scale = (1.03, 0.86, 1.0)
    bpy.ops.object.transform_apply(rotation=True, scale=True)
    smooth_object(strap)
    assign_mat(strap, mats["Leather_Dark"])
    link_to_collection(strap, c_clothing)

    # Hanging Crystal Pendant on Neck Thong
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.016, depth=0.060, location=(-0.02, -0.132, 0.93))
    pendant = bpy.context.active_object
    pendant.name = "Maelor_Pendant_Crystal"
    bm = bmesh.new()
    bm.from_mesh(pendant.data)
    for v in bm.verts:
        if abs(v.co.z) > 0.02:
            v.co.x *= 0.15
            v.co.y *= 0.15
    bm.to_mesh(pendant.data)
    bm.free()
    smooth_object(pendant)
    assign_mat(pendant, mats["Crystal_Magic"])
    link_to_collection(pendant, c_clothing)

    # Waist Belt with Buckle
    bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=0.172, depth=0.065, location=(0, -0.005, 0.74))
    belt = bpy.context.active_object
    belt.name = "Maelor_Leather_Belt"
    belt.scale = (1.07, 0.89, 1.0)
    bpy.ops.object.transform_apply(scale=True)
    smooth_object(belt)
    assign_mat(belt, mats["Leather_Dark"])
    link_to_collection(belt, c_clothing)

    # Brass Belt Buckle
    bpy.ops.mesh.primitive_cube_add(size=0.05, location=(0, -0.162, 0.74))
    buckle = bpy.context.active_object
    buckle.name = "Maelor_Belt_Buckle"
    buckle.scale = (1.2, 0.3, 1.4)
    bpy.ops.object.transform_apply(scale=True)
    smooth_object(buckle)
    assign_mat(buckle, mats["Brass_Amulet"])
    link_to_collection(buckle, c_clothing)

    # Wrapped Hemp Rope Belt with Dangling Tied Knot
    bpy.ops.mesh.primitive_torus_add(major_radius=0.175, minor_radius=0.015, major_segments=24, minor_segments=8, 
                                     location=(0, -0.005, 0.735))
    rope = bpy.context.active_object
    rope.name = "Maelor_Rope_Belt"
    rope.scale = (1.07, 0.89, 1.0)
    bpy.ops.object.transform_apply(scale=True)
    smooth_object(rope)
    assign_mat(rope, mats["Rope_Hemp"])
    link_to_collection(rope, c_clothing)

    # Dangling rope ends
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.014, depth=0.18, location=(0.04, -0.158, 0.65))
    rope_end = bpy.context.active_object
    rope_end.name = "Maelor_Rope_End"
    rope_end.rotation_euler = (math.radians(-8), math.radians(12), 0)
    bpy.ops.object.transform_apply(rotation=True)
    smooth_object(rope_end)
    assign_mat(rope_end, mats["Rope_Hemp"])
    link_to_collection(rope_end, c_clothing)

def build_refined_limbs(c_body, mats):
    # Arms in natural A-pose with wrapped leather bracers
    for side, sign in [("L", 1), ("R", -1)]:
        # Upper Arm
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.050, depth=0.22, location=(sign * 0.23, -0.01, 0.89))
        uarm = bpy.context.active_object
        uarm.name = f"Maelor_UpperArm_{side}"
        uarm.rotation_euler = (0, math.radians(sign * -36), 0)
        bpy.ops.object.transform_apply(rotation=True)
        smooth_object(uarm)
        add_subsurf(uarm, levels=1)
        assign_mat(uarm, mats["Cloth_Tunic_Beige"])
        link_to_collection(uarm, c_body)

        # Forearm with leather bracer
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.046, depth=0.22, location=(sign * 0.34, -0.03, 0.74))
        farm = bpy.context.active_object
        farm.name = f"Maelor_Forearm_{side}"
        farm.rotation_euler = (math.radians(-5), math.radians(sign * -30), 0)
        bpy.ops.object.transform_apply(rotation=True)
        smooth_object(farm)
        add_subsurf(farm, levels=1)
        assign_mat(farm, mats["Leather_Dark"])
        link_to_collection(farm, c_body)

        # Hands: Modeled palm with thumb and curled fingers in relaxed A-pose
        mesh_hand = bpy.data.meshes.new(f"Maelor_Hand_Mesh_{side}")
        obj_hand = bpy.data.objects.new(f"Maelor_Hand_{side}", mesh_hand)
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=0.065)
        for v in bm.verts:
            v.co.x *= 0.85
            v.co.y *= 0.45
            v.co.z *= 1.15
        bm.to_mesh(mesh_hand)
        bm.free()
        obj_hand.location = (sign * 0.43, -0.045, 0.62)
        obj_hand.rotation_euler = (math.radians(-8), math.radians(sign * -22), math.radians(sign * 12))
        smooth_object(obj_hand)
        add_subsurf(obj_hand, levels=1)
        assign_mat(obj_hand, mats["Skin_Elder"])
        link_to_collection(obj_hand, c_body)

        # Finger phalanges
        for f_idx in range(4):
            bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.010, depth=0.048, 
                                                location=(sign * (0.42 + (f_idx - 1.5)*0.015), -0.055, 0.56))
            f_obj = bpy.context.active_object
            f_obj.name = f"Maelor_Finger_{side}_{f_idx}"
            f_obj.rotation_euler = (math.radians(15), 0, math.radians(sign * -10))
            bpy.ops.object.transform_apply(rotation=True)
            smooth_object(f_obj)
            assign_mat(f_obj, mats["Skin_Elder"])
            link_to_collection(f_obj, c_body)

    # Voluminous Sarouel Baggy Pants
    for side, sign in [("L", 1), ("R", -1)]:
        mesh_p = bpy.data.meshes.new(f"Maelor_Pants_Mesh_{side}")
        obj_p = bpy.data.objects.new(f"Maelor_Pants_{side}", mesh_p)
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=16, radius=0.125)
        for v in bm.verts:
            v.co.x *= 1.08
            v.co.y *= 0.95
            v.co.z *= 1.38
            # Fabric billow over boot cuff
            if v.co.z < -0.05:
                v.co.x *= 1.12
                v.co.y *= 1.12
        bm.to_mesh(mesh_p)
        bm.free()
        obj_p.location = (sign * 0.12, 0.02, 0.36)
        smooth_object(obj_p)
        add_subsurf(obj_p, levels=1)
        assign_mat(obj_p, mats["Pants_Earthy"])
        link_to_collection(obj_p, c_body)

        # Ankle Fabric Cuff / Gaiter Ring
        bpy.ops.mesh.primitive_torus_add(major_radius=0.062, minor_radius=0.019, major_segments=20, minor_segments=8, 
                                          location=(sign * 0.12, 0.015, 0.195))
        cuff = bpy.context.active_object
        cuff.name = f"Maelor_Boot_Cuff_{side}"
        smooth_object(cuff)
        assign_mat(cuff, mats["Cloth_Tunic_Beige"])
        link_to_collection(cuff, c_body)

        # Modeled Sturdy Medieval Boots
        mesh_boot = bpy.data.meshes.new(f"Maelor_Boot_Mesh_{side}")
        obj_boot = bpy.data.objects.new(f"Maelor_Boot_{side}", mesh_boot)
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=0.10)
        # Sculpt boot sole, toe box, and heel
        for v in bm.verts:
            # Scale to foot proportions
            v.co.x *= 0.88
            v.co.y *= 1.75
            v.co.z *= 0.80
            # Upturned curved toe cap
            if v.co.y < -0.05:
                v.co.z += 0.018 * (abs(v.co.y) / 0.08)
                v.co.x *= 0.90
            # Heel raise
            if v.co.y > 0.04:
                v.co.z += 0.008
        bm.to_mesh(mesh_boot)
        bm.free()
        obj_boot.location = (sign * 0.12, -0.05, 0.05)
        obj_boot.rotation_euler = (0, 0, math.radians(sign * -10))
        smooth_object(obj_boot)
        add_subsurf(obj_boot, levels=1)
        assign_mat(obj_boot, mats["Leather_Dark"])
        link_to_collection(obj_boot, c_body)

        # Boot Shaft / Ankle Collar
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.052, depth=0.13, location=(sign * 0.12, 0.01, 0.12))
        bshaft = bpy.context.active_object
        bshaft.name = f"Maelor_BootShaft_{side}"
        smooth_object(bshaft)
        add_subsurf(bshaft, levels=1)
        assign_mat(bshaft, mats["Leather_Dark"])
        link_to_collection(bshaft, c_body)

        # Leather Buckled Straps across instep
        bpy.ops.mesh.primitive_torus_add(major_radius=0.060, minor_radius=0.010, major_segments=16, minor_segments=6,
                                         location=(sign * 0.12, -0.03, 0.08))
        strap_boot = bpy.context.active_object
        strap_boot.name = f"Maelor_Boot_Strap_{side}"
        strap_boot.scale = (0.85, 1.3, 0.8)
        bpy.ops.object.transform_apply(scale=True)
        smooth_object(strap_boot)
        assign_mat(strap_boot, mats["Leather_Warm"])
        link_to_collection(strap_boot, c_body)

def build_refined_staff_crystal(c_props, mats):
    # Iconic Gnarled Living Wood Staff: Multiple braided helical branches
    # Branch 1: Main trunk with organic waviness
    c_data = bpy.data.curves.new("Staff_Trunk_Curve", type='CURVE')
    c_data.dimensions = '3D'
    c_data.bevel_depth = 0.024
    c_data.bevel_resolution = 5
    spline = c_data.splines.new('BEZIER')
    spline.bezier_points.add(4)
    
    pts = [
        ((-0.38, -0.04, 0.00), 1.2),
        ((-0.39, -0.05, 0.40), 1.0),
        ((-0.38, -0.03, 0.85), 0.95),
        ((-0.39, -0.05, 1.25), 0.9),
        ((-0.385, -0.04, 1.52), 0.85)
    ]
    for i, (pos, rad) in enumerate(pts):
        bp = spline.bezier_points[i]
        bp.co = pos
        bp.radius = rad
        bp.handle_left_type = 'AUTO'
        bp.handle_right_type = 'AUTO'
        
    trunk_obj = bpy.data.objects.new("Maelor_Staff_Trunk", c_data)
    assign_mat(trunk_obj, mats["Wood_Staff"])
    link_to_collection(trunk_obj, c_props)

    # Branch 2: Helical Vine / Root twisting around the staff
    c_vine = bpy.data.curves.new("Staff_Vine_Curve", type='CURVE')
    c_vine.dimensions = '3D'
    c_vine.bevel_depth = 0.012
    c_vine.bevel_resolution = 4
    spline_v = c_vine.splines.new('NURBS')
    spline_v.points.add(9)
    # Spiral around trunk from Z=0.15 to Z=1.45
    for k in range(10):
        angle = k * 0.9
        r = 0.032
        vx = -0.385 + r * math.cos(angle)
        vy = -0.04 + r * math.sin(angle)
        vz = 0.15 + k * 0.13
        spline_v.points[k].co = (vx, vy, vz, 1.0)
    spline_v.order_u = 3
    spline_v.use_endpoint_u = True
    vine_obj = bpy.data.objects.new("Maelor_Staff_Vine", c_vine)
    assign_mat(vine_obj, mats["Wood_Bark_Knot"])
    link_to_collection(vine_obj, c_props)

    # Gnarled Root Knots
    for zk in [0.35, 0.85, 1.15]:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.035, 
                                             location=(-0.388, -0.042, zk))
        knot = bpy.context.active_object
        knot.name = f"Maelor_Staff_Knot_{int(zk*100)}"
        knot.scale = (1.1, 1.3, 0.85)
        bpy.ops.object.transform_apply(scale=True)
        smooth_object(knot)
        add_subsurf(knot, levels=1)
        assign_mat(knot, mats["Wood_Bark_Knot"])
        link_to_collection(knot, c_props)

    # Top Root Loop / Living Wood Cage
    bpy.ops.mesh.primitive_torus_add(major_radius=0.082, minor_radius=0.026, 
                                     major_segments=24, minor_segments=12,
                                     location=(-0.388, -0.042, 1.54))
    obj_cage = bpy.context.active_object
    obj_cage.name = "Maelor_Staff_Cage"
    obj_cage.rotation_euler = (0, math.radians(90), 0)
    bpy.ops.object.transform_apply(rotation=True)
    bm = bmesh.new()
    bm.from_mesh(obj_cage.data)
    for v in bm.verts:
        v.co.z *= 1.35
        v.co.x += 0.012 * math.sin(v.co.z * 15.0)
    bm.to_mesh(obj_cage.data)
    bm.free()
    smooth_object(obj_cage)
    add_subsurf(obj_cage, levels=1)
    assign_mat(obj_cage, mats["Wood_Staff"])
    link_to_collection(obj_cage, c_props)

    # Brilliant Cut Glowing Magical Blue Crystal
    mesh_cryst = bpy.data.meshes.new("Staff_Crystal_Mesh")
    obj_cryst = bpy.data.objects.new("Maelor_Staff_Crystal", mesh_cryst)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=8, radius1=0.040, radius2=0.040, depth=0.14)
    for v in bm.verts:
        if abs(v.co.z) > 0.045:
            # Sharp facets tapering to top and bottom points
            v.co.x *= 0.12
            v.co.y *= 0.12
    bm.to_mesh(mesh_cryst)
    bm.free()
    obj_cryst.location = (-0.388, -0.042, 1.54)
    # Bevel modifier for sharp gemstone facet edges
    bev = obj_cryst.modifiers.new("Bevel", 'BEVEL')
    bev.width = 0.003
    bev.segments = 2
    assign_mat(obj_cryst, mats["Crystal_Magic"])
    link_to_collection(obj_cryst, c_props)

    # Point Light inside crystal to cast real magical illumination on the staff wood
    cryst_light_data = bpy.data.lights.new(name="Crystal_Glow_Light", type='POINT')
    cryst_light_data.energy = 25.0
    cryst_light_data.color = (0.28, 0.85, 1.0)
    cryst_light_data.shadow_soft_size = 0.08
    cryst_light_obj = bpy.data.objects.new("Crystal_Glow_Light", cryst_light_data)
    cryst_light_obj.location = (-0.388, -0.042, 1.54)
    link_to_collection(cryst_light_obj, c_props)

    # Dangling Talisman / Sun Wheel Medallion & Leather Pouch
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.034, depth=0.008, location=(-0.47, -0.04, 1.38))
    amulet = bpy.context.active_object
    amulet.name = "Maelor_Staff_Amulet"
    amulet.rotation_euler = (0, math.radians(90), 0)
    bpy.ops.object.transform_apply(rotation=True)
    smooth_object(amulet)
    assign_mat(amulet, mats["Brass_Amulet"])
    link_to_collection(amulet, c_props)

    # Hanging Pouch on Staff
    mesh_sp = bpy.data.meshes.new("Staff_Pouch_Mesh")
    obj_sp = bpy.data.objects.new("Maelor_Staff_Pouch", mesh_sp)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=12, radius=0.026)
    for v in bm.verts:
        v.co.z *= 1.35
        # Sagging heavy bottom
        if v.co.z < 0:
            v.co.x *= 1.15
            v.co.y *= 1.15
    bm.to_mesh(mesh_sp)
    bm.free()
    obj_sp.location = (-0.47, -0.04, 1.25)
    smooth_object(obj_sp)
    add_subsurf(obj_sp, levels=1)
    assign_mat(obj_sp, mats["Leather_Warm"])
    link_to_collection(obj_sp, c_props)

def build_refined_backpack_accessories(c_props, mats):
    # Wooden Frame Pack Body
    mesh_bp = bpy.data.meshes.new("Maelor_Backpack_Mesh")
    obj_bp = bpy.data.objects.new("Maelor_Backpack_Body", mesh_bp)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=0.22)
    for v in bm.verts:
        v.co.x *= 1.05
        v.co.y *= 0.75
        v.co.z *= 1.25
    bm.to_mesh(mesh_bp)
    bm.free()
    obj_bp.location = (0.03, 0.21, 0.98)
    obj_bp.rotation_euler = (math.radians(-10), 0, 0)
    bpy.ops.object.transform_apply(rotation=True)
    smooth_object(obj_bp)
    add_subsurf(obj_bp, levels=1)
    assign_mat(obj_bp, mats["Leather_Dark"])
    link_to_collection(obj_bp, c_props)

    # Rolled Woolen Bedroll with Leather Straps
    mesh_roll = bpy.data.meshes.new("Maelor_Bedroll_Mesh")
    obj_roll = bpy.data.objects.new("Maelor_Bedroll", mesh_roll)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=20, radius1=0.052, radius2=0.052, depth=0.32)
    bm.to_mesh(mesh_roll)
    bm.free()
    obj_roll.location = (0.03, 0.25, 1.16)
    obj_roll.rotation_euler = (0, math.radians(90), 0)
    smooth_object(obj_roll)
    add_subsurf(obj_roll, levels=1)
    assign_mat(obj_roll, mats["Cloth_Tunic_Beige"])
    link_to_collection(obj_roll, c_props)

    # Leather tie straps on bedroll
    for s_x in [-0.08, 0.14]:
        bpy.ops.mesh.primitive_torus_add(major_radius=0.055, minor_radius=0.008, major_segments=16, minor_segments=6,
                                         location=(s_x, 0.25, 1.16))
        s_obj = bpy.context.active_object
        s_obj.name = f"Maelor_Bedroll_Strap_{int(s_x*100)}"
        s_obj.rotation_euler = (0, math.radians(90), 0)
        bpy.ops.object.transform_apply(rotation=True)
        smooth_object(s_obj)
        assign_mat(s_obj, mats["Leather_Dark"])
        link_to_collection(s_obj, c_props)

    # Herbalist Foliage Bundle (Multiple leafy branches)
    for i, (rx, ry, rz, sc) in enumerate([(15, -20, 10, 1.0), (30, -10, -25, 0.8), (5, -30, 20, 0.9)]):
        bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.055*sc, depth=0.20*sc, location=(0.12, 0.22, 1.22))
        leaf = bpy.context.active_object
        leaf.name = f"Maelor_Backpack_Leaf_{i}"
        leaf.rotation_euler = (math.radians(rx), math.radians(ry), math.radians(rz))
        bpy.ops.object.transform_apply(rotation=True)
        smooth_object(leaf)
        assign_mat(leaf, mats["Herbs_Leaf"])
        link_to_collection(leaf, c_props)

    # Cluster of Forest Berries / Grapes
    for b_idx, (bx, by, bz) in enumerate([
        (0.16, 0.19, 1.12), (0.175, 0.18, 1.09), (0.155, 0.175, 1.07),
        (0.18, 0.185, 1.05), (0.165, 0.18, 1.02)
    ]):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=0.016, 
                                             location=(bx, by, bz))
        berry = bpy.context.active_object
        berry.name = f"Maelor_Berry_{b_idx}"
        smooth_object(berry)
        assign_mat(berry, mats["Berries_Grape"])
        link_to_collection(berry, c_props)

    # Waist Pouches (Right side: sculpted leather pouch and cloth sack)
    mesh_wp1 = bpy.data.meshes.new("Maelor_WaistPouch_Mesh")
    obj_wp1 = bpy.data.objects.new("Maelor_WaistPouch_Leather", mesh_wp1)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=0.09)
    for v in bm.verts:
        v.co.x *= 0.9
        v.co.y *= 0.7
        v.co.z *= 1.2
        if v.co.z < 0:
            v.co.x *= 1.15
            v.co.y *= 1.15
    bm.to_mesh(mesh_wp1)
    bm.free()
    obj_wp1.location = (-0.14, -0.135, 0.70)
    smooth_object(obj_wp1)
    add_subsurf(obj_wp1, levels=1)
    assign_mat(obj_wp1, mats["Leather_Warm"])
    link_to_collection(obj_wp1, c_props)

    # Linen Coin Sack with Gathered Neck
    mesh_wp2 = bpy.data.meshes.new("Maelor_CoinSack_Mesh")
    obj_wp2 = bpy.data.objects.new("Maelor_CoinSack", mesh_wp2)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=12, radius=0.048)
    for v in bm.verts:
        v.co.z *= 1.35
        # Pinched top
        if v.co.z > 0.03:
            v.co.x *= 0.45
            v.co.y *= 0.45
    bm.to_mesh(mesh_wp2)
    bm.free()
    obj_wp2.location = (-0.19, -0.105, 0.65)
    smooth_object(obj_wp2)
    add_subsurf(obj_wp2, levels=1)
    assign_mat(obj_wp2, mats["Cloth_Tunic_Beige"])
    link_to_collection(obj_wp2, c_props)

    # Fresh Herbal Sprig tucked in belt (Left side)
    bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.042, depth=0.18, location=(0.14, -0.125, 0.69))
    b_herb = bpy.context.active_object
    b_herb.name = "Maelor_Belt_Herbs"
    b_herb.rotation_euler = (math.radians(168), math.radians(12), 0)
    bpy.ops.object.transform_apply(rotation=True)
    smooth_object(b_herb)
    assign_mat(b_herb, mats["Herbs_Leaf"])
    link_to_collection(b_herb, c_props)

def setup_refined_studio_and_cameras(preview_dir):
    c_studio = get_or_create_collection("Studio_Setup")
    
    # 1. Key Light (Soft warm sun/area light)
    key_data = bpy.data.lights.new(name="Studio_Key_Light", type='AREA')
    key_data.energy = 185.0
    key_data.size = 1.6
    key_data.color = (1.0, 0.95, 0.88)
    key_obj = bpy.data.objects.new("Studio_Key_Light", key_data)
    key_obj.location = (1.8, -3.0, 2.3)
    key_obj.rotation_euler = (math.radians(50), math.radians(15), math.radians(28))
    c_studio.objects.link(key_obj)

    # 2. Fill Light (Cool ambient skylight)
    fill_data = bpy.data.lights.new(name="Studio_Fill_Light", type='AREA')
    fill_data.energy = 80.0
    fill_data.size = 2.4
    fill_data.color = (0.84, 0.92, 1.0)
    fill_obj = bpy.data.objects.new("Studio_Fill_Light", fill_data)
    fill_obj.location = (-2.4, -2.6, 1.4)
    fill_obj.rotation_euler = (math.radians(45), math.radians(-15), math.radians(-38))
    c_studio.objects.link(fill_obj)

    # 3. Rim Light (Golden edge silhouette light)
    rim_data = bpy.data.lights.new(name="Studio_Rim_Light", type='AREA')
    rim_data.energy = 240.0
    rim_data.size = 1.4
    rim_data.color = (1.0, 0.94, 0.82)
    rim_obj = bpy.data.objects.new("Studio_Rim_Light", rim_data)
    rim_obj.location = (-0.9, 2.5, 2.3)
    rim_obj.rotation_euler = (math.radians(-45), 0, math.radians(160))
    c_studio.objects.link(rim_obj)

    # 4. Front Camera
    cam_front_data = bpy.data.cameras.new("Cam_Front")
    cam_front_data.lens = 58
    cam_front_obj = bpy.data.objects.new("Cam_Front", cam_front_data)
    cam_front_obj.location = (-0.05, -3.85, 0.82)
    cam_front_obj.rotation_euler = (math.radians(90), 0, 0)
    c_studio.objects.link(cam_front_obj)

    # 5. Perspective 3/4 Camera
    cam_persp_data = bpy.data.cameras.new("Cam_Perspective_34")
    cam_persp_data.lens = 52
    cam_persp_obj = bpy.data.objects.new("Cam_Perspective_34", cam_persp_data)
    cam_persp_obj.location = (2.25, -2.5, 1.25)
    dir_p = Vector((-0.05, 0.0, 0.82)) - cam_persp_obj.location
    cam_persp_obj.rotation_euler = dir_p.to_track_quat('-Z', 'Y').to_euler()
    c_studio.objects.link(cam_persp_obj)

    # 6. Side Profile Camera
    cam_side_data = bpy.data.cameras.new("Cam_Side")
    cam_side_data.lens = 58
    cam_side_obj = bpy.data.objects.new("Cam_Side", cam_side_data)
    cam_side_obj.location = (3.4, 0.0, 0.82)
    dir_s = Vector((-0.05, 0.0, 0.82)) - cam_side_obj.location
    cam_side_obj.rotation_euler = dir_s.to_track_quat('-Z', 'Y').to_euler()
    c_studio.objects.link(cam_side_obj)

    # 7. Close-up Face Camera
    cam_close_data = bpy.data.cameras.new("Cam_Closeup")
    cam_close_data.lens = 85
    cam_close_obj = bpy.data.objects.new("Cam_Closeup", cam_close_data)
    cam_close_obj.location = (0.0, -1.8, 1.15)
    dir_c = Vector((0.0, 0.0, 1.15)) - cam_close_obj.location
    cam_close_obj.rotation_euler = dir_c.to_track_quat('-Z', 'Y').to_euler()
    c_studio.objects.link(cam_close_obj)

    # Scene settings
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x = 1080
    scene.render.resolution_y = 1350
    scene.render.resolution_percentage = 100
    
    world = scene.world
    if not world:
        world = bpy.data.worlds.new("StudioWorld")
        scene.world = world
    bg_node = world.node_tree.nodes.get("Background")
    if bg_node:
        bg_node.inputs["Color"].default_value = (0.035, 0.035, 0.04, 1.0)
        bg_node.inputs["Strength"].default_value = 0.35

    return {
        "front": cam_front_obj,
        "perspective": cam_persp_obj,
        "side": cam_side_obj,
        "closeup": cam_close_obj
    }

def render_previews(cams, preview_dir):
    scene = bpy.context.scene
    for name, cam in cams.items():
        scene.camera = cam
        out_path = os.path.join(preview_dir, f"refined_{name}.png").replace("\\", "/")
        scene.render.filepath = out_path
        print(f"Rendering refined {name} view to {out_path}...")
        bpy.ops.render.render(write_still=True)

def main():
    workspace = r"c:\Users\Utilisateur\Documents\Dev\Jeux\Relic of the fallen star"
    preview_dir = os.path.join(workspace, "3D MODELS", "Maelor", "previews")
    
    print("=== EXECUTING HIGH-FIDELITY MAELOR MODELING REFINEMENT ===")
    reset_scene()
    
    c_root = get_or_create_collection("Maelor_Character")
    c_body = get_or_create_collection("01_Body_Refined", c_root)
    c_clothing = get_or_create_collection("02_Clothing_Refined", c_root)
    c_head = get_or_create_collection("03_Head_Facial_Refined", c_root)
    c_props = get_or_create_collection("04_Props_Staff_Backpack_Refined", c_root)
    
    mats = create_materials()
    
    # 1. Detailed Head, Face & Ears
    build_refined_head(c_head, mats)
    
    # 2. Flowing Beard & Bushy Mustache
    build_refined_beard_mustache(c_head, mats)
    
    # 3. Heavy Woolen Hood & Wrapped Cowl
    build_refined_hood_cowl(c_clothing, mats)
    
    # 4. Poncho with Folk Trim & Embroidered Tunic
    build_refined_poncho_tunic(c_clothing, mats)
    
    # 5. Limbs, Hands & Explorer Boots
    build_refined_limbs(c_body, mats)
    
    # 6. Twisted Living Wood Staff with Glowing Magical Crystal
    build_refined_staff_crystal(c_props, mats)
    
    # 7. Backpack, Bedroll, Berries & Belt Pouches
    build_refined_backpack_accessories(c_props, mats)
    
    # Studio & Multi-angle Renders
    cams = setup_refined_studio_and_cameras(preview_dir)
    render_previews(cams, preview_dir)
    
    # Save the updated .blend file
    blend_path = os.path.join(workspace, "3D MODELS", "Maelor", "Maelor_gemini_modeling test from ref image_001.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"Saved refined blend file to {blend_path}")
    print("=== MODELING REFINEMENT COMPLETE ===")

if __name__ == "__main__":
    main()
