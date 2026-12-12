import bpy
import bmesh
import math
from mathutils import Vector, Euler, Matrix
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

def create_material(name, base_color, roughness=0.7, metallic=0.0, emission_color=(0,0,0,1), emission_strength=0.0):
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
        if "Emission Color" in principled.inputs:
            principled.inputs["Emission Color"].default_value = emission_color
            principled.inputs["Emission Strength"].default_value = emission_strength
    return mat

def create_materials():
    mats = {}
    mats["Cloth_Green"] = create_material("Mat_Cloth_Green", (0.30, 0.36, 0.24, 1.0), roughness=0.85)
    mats["Cloth_Beige"] = create_material("Mat_Cloth_Beige", (0.64, 0.58, 0.48, 1.0), roughness=0.9)
    mats["Cloth_Rust"] = create_material("Mat_Cloth_Rust", (0.48, 0.24, 0.16, 1.0), roughness=0.85)
    mats["Leather_Brown"] = create_material("Mat_Leather_Brown", (0.22, 0.14, 0.09, 1.0), roughness=0.55)
    mats["Pants_Brown"] = create_material("Mat_Pants_Brown", (0.32, 0.23, 0.17, 1.0), roughness=0.85)
    mats["Skin_Elder"] = create_material("Mat_Skin_Elder", (0.76, 0.58, 0.48, 1.0), roughness=0.55)
    mats["Eye_Dark"] = create_material("Mat_Eye_Dark", (0.10, 0.07, 0.05, 1.0), roughness=0.2)
    mats["Hair_White"] = create_material("Mat_Hair_White", (0.88, 0.86, 0.82, 1.0), roughness=0.65)
    mats["Wood_Branch"] = create_material("Mat_Wood_Branch", (0.34, 0.24, 0.15, 1.0), roughness=0.8)
    mats["Crystal_Blue"] = create_material("Mat_Crystal_Blue", (0.30, 0.72, 1.0, 1.0), roughness=0.1, 
                                          emission_color=(0.25, 0.78, 1.0, 1.0), emission_strength=3.5)
    mats["Gold_Brass"] = create_material("Mat_Gold_Brass", (0.75, 0.60, 0.28, 1.0), roughness=0.35, metallic=0.7)
    mats["Herb_Green"] = create_material("Mat_Herb_Green", (0.18, 0.42, 0.15, 1.0), roughness=0.7)
    mats["Berries_Purple"] = create_material("Mat_Berries_Purple", (0.40, 0.20, 0.46, 1.0), roughness=0.4)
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

def build_hood_mesh():
    mesh = bpy.data.meshes.new("Block_Hood_Mesh")
    obj = bpy.data.objects.new("Block_Hood", mesh)
    
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=16, radius=0.16)
    
    # Open front face window for face and beard
    verts_to_delete = [v for v in bm.verts if v.co.y < -0.02 and v.co.z < 0.08]
    bmesh.ops.delete(bm, geom=verts_to_delete, context='VERTS')
    
    for v in bm.verts:
        # Rounded volume on top, slight slouch back
        if v.co.z > 0.06:
            v.co.y += 0.05 * ((v.co.z - 0.06) / 0.10)
        # Side ear openings
        if abs(v.co.x) > 0.12 and v.co.z < 0.03 and v.co.z > -0.06:
            v.co.x *= 1.12
        # Base flaring over shoulders
        if v.co.z < -0.04:
            v.co.x *= 1.20
            v.co.y *= 1.12
            v.co.z -= 0.02
            
    bm.to_mesh(mesh)
    bm.free()
    
    obj.location = (0.0, 0.015, 1.21)
    mod = obj.modifiers.new("Solidify", 'SOLIDIFY')
    mod.thickness = 0.014
    mod.offset = 1.0
    return obj

def build_poncho_mesh():
    mesh = bpy.data.meshes.new("Block_Poncho_Mesh")
    obj = bpy.data.objects.new("Block_Poncho", mesh)
    
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=False, cap_tris=False, segments=28, 
                          radius1=0.38, radius2=0.17, depth=0.52)
    
    # Front opening (leaving tunic & belt visible)
    verts_to_remove = [v for v in bm.verts if v.co.y < -0.03 and abs(v.co.x) < 0.12]
    bmesh.ops.delete(bm, geom=verts_to_remove, context='VERTS')
    
    for v in bm.verts:
        # Shoulders breadth
        if v.co.z > 0.1:
            v.co.x *= 1.25
            v.co.y *= 0.88
        # Drapery falling around A-pose arms
        if v.co.z < -0.05:
            # Curve sides down following arm slope
            if abs(v.co.x) > 0.20:
                v.co.z -= 0.07 * (abs(v.co.x) / 0.38)
                v.co.y += 0.02
            if v.co.y < 0:
                v.co.z -= 0.03
                
    bm.to_mesh(mesh)
    bm.free()
    
    obj.location = (0.0, -0.01, 0.86)
    mod = obj.modifiers.new("Solidify", 'SOLIDIFY')
    mod.thickness = 0.016
    return obj

def build_maelor_character(mats):
    c_root = get_or_create_collection("Maelor_Character")
    c_body = get_or_create_collection("01_Body_Blocking", c_root)
    c_clothing = get_or_create_collection("02_Clothing_Blocking", c_root)
    c_head = get_or_create_collection("03_Head_Facial_Blocking", c_root)
    c_props = get_or_create_collection("04_Props_Staff_Backpack", c_root)

    # -------------------------------------------------------------
    # 1. HEAD & FACE
    # -------------------------------------------------------------
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=14, radius=0.11, location=(0, -0.01, 1.20))
    head = bpy.context.active_object
    head.name = "Block_Head"
    head.scale = (0.95, 1.05, 1.0)
    bpy.ops.object.transform_apply(scale=True)
    assign_mat(head, mats["Skin_Elder"])
    link_to_collection(head, c_head)

    # Eyes
    for side, sign in [("L", 1), ("R", -1)]:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.016, location=(sign * 0.038, -0.096, 1.21))
        eye = bpy.context.active_object
        eye.name = f"Block_Eye_{side}"
        assign_mat(eye, mats["Eye_Dark"])
        link_to_collection(eye, c_head)

    # Brow Ridge
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.024, depth=0.11, location=(0, -0.098, 1.23))
    brow = bpy.context.active_object
    brow.name = "Block_Brow"
    brow.rotation_euler = (0, math.radians(90), 0)
    brow.scale = (0.6, 1.1, 1.0)
    bpy.ops.object.transform_apply(rotation=True, scale=True)
    assign_mat(brow, mats["Skin_Elder"])
    link_to_collection(brow, c_head)

    # Large Friendly Elder Nose
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.035, location=(0, -0.118, 1.17))
    nose = bpy.context.active_object
    nose.name = "Block_Nose"
    nose.scale = (0.85, 1.25, 0.95)
    bpy.ops.object.transform_apply(scale=True)
    assign_mat(nose, mats["Skin_Elder"])
    link_to_collection(nose, c_head)

    # Elf Ears
    for side, sign in [("L", 1), ("R", -1)]:
        bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.032, depth=0.15, location=(sign * 0.135, 0.0, 1.21))
        ear = bpy.context.active_object
        ear.name = f"Block_Ear_{side}"
        ear.rotation_euler = (math.radians(-8), math.radians(sign * 75), math.radians(sign * -12))
        ear.scale = (0.35, 0.9, 1.0)
        bpy.ops.object.transform_apply(rotation=True, scale=True)
        assign_mat(ear, mats["Skin_Elder"])
        link_to_collection(ear, c_head)

    # Bushy Mustache (Sweeping curls)
    for side, sign in [("L", 1), ("R", -1)]:
        bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.028, depth=0.13, location=(sign * 0.05, -0.125, 1.14))
        must = bpy.context.active_object
        must.name = f"Block_Mustache_{side}"
        must.rotation_euler = (math.radians(35), math.radians(sign * -65), math.radians(sign * 20))
        must.scale = (0.8, 0.7, 1.2)
        bpy.ops.object.transform_apply(rotation=True, scale=True)
        assign_mat(must, mats["Hair_White"])
        link_to_collection(must, c_head)

    # Side Beard Masses (flanking beard volume)
    for side, sign in [("L", 1), ("R", -1)]:
        bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.055, depth=0.25, location=(sign * 0.07, -0.125, 1.02))
        s_beard = bpy.context.active_object
        s_beard.name = f"Block_Beard_Side_{side}"
        s_beard.rotation_euler = (math.radians(182), math.radians(sign * -10), 0)
        s_beard.scale = (0.85, 0.6, 1.0)
        bpy.ops.object.transform_apply(rotation=True, scale=True)
        assign_mat(s_beard, mats["Hair_White"])
        link_to_collection(s_beard, c_head)

    # Main Beard (flowing over scarf down to belt)
    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=0.10, depth=0.38, location=(0, -0.138, 0.96))
    beard = bpy.context.active_object
    beard.name = "Block_Beard_Main"
    beard.rotation_euler = (math.radians(185), 0, 0)
    beard.scale = (0.95, 0.65, 1.0)
    bpy.ops.object.transform_apply(rotation=True, scale=True)
    assign_mat(beard, mats["Hair_White"])
    link_to_collection(beard, c_head)

    # Central tapered beard clump
    bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.048, depth=0.28, location=(0, -0.155, 0.90))
    b_tip = bpy.context.active_object
    b_tip.name = "Block_Beard_CenterClump"
    b_tip.rotation_euler = (math.radians(183), 0, 0)
    b_tip.scale = (0.85, 0.5, 1.0)
    bpy.ops.object.transform_apply(rotation=True, scale=True)
    assign_mat(b_tip, mats["Hair_White"])
    link_to_collection(b_tip, c_head)

    # -------------------------------------------------------------
    # 2. HOOD & SCARF
    # -------------------------------------------------------------
    hood = build_hood_mesh()
    assign_mat(hood, mats["Cloth_Green"])
    link_to_collection(hood, c_clothing)

    # Scarf / Cowl
    bpy.ops.mesh.primitive_torus_add(major_radius=0.145, minor_radius=0.052, major_segments=24, minor_segments=10, 
                                     location=(0, -0.01, 1.08))
    scarf = bpy.context.active_object
    scarf.name = "Block_Scarf_Cowl"
    scarf.rotation_euler = (math.radians(12), 0, 0)
    scarf.scale = (1.12, 0.95, 0.8)
    bpy.ops.object.transform_apply(rotation=True, scale=True)
    assign_mat(scarf, mats["Cloth_Rust"])
    link_to_collection(scarf, c_clothing)

    # -------------------------------------------------------------
    # 3. TORSO, TUNIC & PONCHO
    # -------------------------------------------------------------
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.15, depth=0.36, location=(0, 0, 0.91))
    torso = bpy.context.active_object
    torso.name = "Block_Torso"
    torso.scale = (1.05, 0.85, 1.0)
    bpy.ops.object.transform_apply(scale=True)
    assign_mat(torso, mats["Cloth_Beige"])
    link_to_collection(torso, c_body)

    poncho = build_poncho_mesh()
    assign_mat(poncho, mats["Cloth_Green"])
    link_to_collection(poncho, c_clothing)

    # Diagonal chest strap
    bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.165, depth=0.035, location=(0, -0.01, 0.90))
    strap = bpy.context.active_object
    strap.name = "Block_ChestStrap"
    strap.rotation_euler = (math.radians(15), math.radians(28), 0)
    strap.scale = (1.02, 0.85, 1.0)
    bpy.ops.object.transform_apply(rotation=True, scale=True)
    assign_mat(strap, mats["Leather_Brown"])
    link_to_collection(strap, c_clothing)

    # Pendant
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.016, depth=0.055, location=(-0.02, -0.13, 0.94))
    pendant = bpy.context.active_object
    pendant.name = "Block_ChestPendant"
    assign_mat(pendant, mats["Crystal_Blue"])
    link_to_collection(pendant, c_clothing)

    # Waist Belt
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.17, depth=0.065, location=(0, -0.005, 0.74))
    belt = bpy.context.active_object
    belt.name = "Block_Belt"
    belt.scale = (1.06, 0.88, 1.0)
    bpy.ops.object.transform_apply(scale=True)
    assign_mat(belt, mats["Leather_Brown"])
    link_to_collection(belt, c_clothing)

    # Rope tie
    bpy.ops.mesh.primitive_torus_add(major_radius=0.172, minor_radius=0.014, major_segments=20, minor_segments=8,
                                     location=(0, -0.005, 0.74))
    rope_belt = bpy.context.active_object
    rope_belt.name = "Block_RopeBelt"
    rope_belt.scale = (1.06, 0.88, 1.0)
    bpy.ops.object.transform_apply(scale=True)
    assign_mat(rope_belt, mats["Cloth_Beige"])
    link_to_collection(rope_belt, c_clothing)

    # Central front tunic sash
    bpy.ops.mesh.primitive_cube_add(size=0.10, location=(0, -0.115, 0.58))
    sash = bpy.context.active_object
    sash.name = "Block_Tunic_Sash"
    sash.scale = (1.1, 0.15, 2.5)
    bpy.ops.object.transform_apply(scale=True)
    assign_mat(sash, mats["Cloth_Beige"])
    link_to_collection(sash, c_clothing)

    # Tunic Skirt (flared lower robe)
    bpy.ops.mesh.primitive_cone_add(vertices=20, radius1=0.23, radius2=0.165, depth=0.36, location=(0, 0.01, 0.57))
    tunic_skirt = bpy.context.active_object
    tunic_skirt.name = "Block_Tunic_Skirt"
    tunic_skirt.scale = (1.06, 0.90, 1.0)
    bpy.ops.object.transform_apply(scale=True)
    assign_mat(tunic_skirt, mats["Cloth_Beige"])
    link_to_collection(tunic_skirt, c_clothing)

    # -------------------------------------------------------------
    # 4. ARMS & HANDS (A-Pose)
    # -------------------------------------------------------------
    for side, sign in [("L", 1), ("R", -1)]:
        # Upper Arm
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.050, depth=0.22, location=(sign * 0.23, -0.01, 0.90))
        u_arm = bpy.context.active_object
        u_arm.name = f"Block_UpperArm_{side}"
        u_arm.rotation_euler = (0, math.radians(sign * -36), 0)
        bpy.ops.object.transform_apply(rotation=True)
        assign_mat(u_arm, mats["Cloth_Beige"])
        link_to_collection(u_arm, c_body)

        # Forearm with leather wraps
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.044, depth=0.22, location=(sign * 0.34, -0.03, 0.75))
        f_arm = bpy.context.active_object
        f_arm.name = f"Block_Forearm_{side}"
        f_arm.rotation_euler = (math.radians(-4), math.radians(sign * -30), 0)
        bpy.ops.object.transform_apply(rotation=True)
        assign_mat(f_arm, mats["Leather_Brown"])
        link_to_collection(f_arm, c_body)

        # Palm
        bpy.ops.mesh.primitive_cube_add(size=0.065, location=(sign * 0.43, -0.045, 0.63))
        hand = bpy.context.active_object
        hand.name = f"Block_Hand_{side}"
        hand.scale = (0.75, 0.4, 1.1)
        hand.rotation_euler = (math.radians(-8), math.radians(sign * -22), math.radians(sign * 12))
        bpy.ops.object.transform_apply(rotation=True, scale=True)
        assign_mat(hand, mats["Skin_Elder"])
        link_to_collection(hand, c_body)

        # Fingers
        bpy.ops.mesh.primitive_cube_add(size=0.045, location=(sign * 0.46, -0.055, 0.56))
        fingers = bpy.context.active_object
        fingers.name = f"Block_Fingers_{side}"
        fingers.scale = (0.7, 0.35, 1.1)
        fingers.rotation_euler = (math.radians(-8), math.radians(sign * -22), math.radians(sign * 12))
        bpy.ops.object.transform_apply(rotation=True, scale=True)
        assign_mat(fingers, mats["Skin_Elder"])
        link_to_collection(fingers, c_body)

    # -------------------------------------------------------------
    # 5. LEGS & BOOTS BLOCKING
    # -------------------------------------------------------------
    for side, sign in [("L", 1), ("R", -1)]:
        # Baggy Sarouel Pants
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=0.12, location=(sign * 0.12, 0.02, 0.36))
        pants = bpy.context.active_object
        pants.name = f"Block_Pants_{side}"
        pants.scale = (1.08, 0.96, 1.38)
        bpy.ops.object.transform_apply(scale=True)
        assign_mat(pants, mats["Pants_Brown"])
        link_to_collection(pants, c_clothing)

        # Ankle wrap / cuff
        bpy.ops.mesh.primitive_torus_add(major_radius=0.060, minor_radius=0.018, major_segments=16, minor_segments=8, 
                                          location=(sign * 0.12, 0.015, 0.20))
        cuff = bpy.context.active_object
        cuff.name = f"Block_BootCuff_{side}"
        assign_mat(cuff, mats["Cloth_Beige"])
        link_to_collection(cuff, c_clothing)

        # Boot Shaft
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.052, depth=0.14, location=(sign * 0.12, 0.01, 0.12))
        b_shaft = bpy.context.active_object
        b_shaft.name = f"Block_BootShaft_{side}"
        assign_mat(b_shaft, mats["Leather_Brown"])
        link_to_collection(b_shaft, c_body)

        # Boot Foot / Sole with upturned toe and angled stance
        bpy.ops.mesh.primitive_cube_add(size=0.10, location=(sign * 0.12, -0.05, 0.05))
        foot = bpy.context.active_object
        foot.name = f"Block_BootFoot_{side}"
        foot.scale = (0.85, 1.7, 0.8)
        foot.rotation_euler = (0, 0, math.radians(sign * -10))
        bpy.ops.object.transform_apply(rotation=True, scale=True)
        assign_mat(foot, mats["Leather_Brown"])
        link_to_collection(foot, c_body)

    # -------------------------------------------------------------
    # 6. STAFF & CRYSTAL
    # -------------------------------------------------------------
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.024, depth=1.46, location=(-0.39, -0.04, 0.73))
    staff_pole = bpy.context.active_object
    staff_pole.name = "Block_Staff_Pole"
    staff_pole.rotation_euler = (math.radians(-1), math.radians(1.5), 0)
    bpy.ops.object.transform_apply(rotation=True)
    assign_mat(staff_pole, mats["Wood_Branch"])
    link_to_collection(staff_pole, c_props)

    for z_knot in [0.35, 0.85, 1.15]:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.034, location=(-0.39, -0.04, z_knot))
        knot = bpy.context.active_object
        knot.name = f"Block_Staff_Knot_{int(z_knot*100)}"
        assign_mat(knot, mats["Wood_Branch"])
        link_to_collection(knot, c_props)

    bpy.ops.mesh.primitive_torus_add(major_radius=0.082, minor_radius=0.025, major_segments=20, minor_segments=10,
                                     location=(-0.39, -0.04, 1.54))
    loop = bpy.context.active_object
    loop.name = "Block_Staff_LoopHead"
    loop.rotation_euler = (0, math.radians(90), 0)
    loop.scale = (1.3, 1.0, 1.0)
    bpy.ops.object.transform_apply(rotation=True, scale=True)
    assign_mat(loop, mats["Wood_Branch"])
    link_to_collection(loop, c_props)

    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.040, depth=0.13, location=(-0.39, -0.04, 1.54))
    crystal = bpy.context.active_object
    crystal.name = "Block_Staff_Crystal"
    bm = bmesh.new()
    bm.from_mesh(crystal.data)
    for v in bm.verts:
        if abs(v.co.z) > 0.045:
            v.co.x *= 0.1
            v.co.y *= 0.1
    bm.to_mesh(crystal.data)
    bm.free()
    assign_mat(crystal, mats["Crystal_Blue"])
    link_to_collection(crystal, c_props)

    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.032, depth=0.01, location=(-0.47, -0.04, 1.38))
    amulet = bpy.context.active_object
    amulet.name = "Block_Staff_Amulet"
    amulet.rotation_euler = (0, math.radians(90), 0)
    bpy.ops.object.transform_apply(rotation=True)
    assign_mat(amulet, mats["Gold_Brass"])
    link_to_collection(amulet, c_props)

    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.026, location=(-0.47, -0.04, 1.26))
    staff_bag = bpy.context.active_object
    staff_bag.name = "Block_Staff_Pouch"
    staff_bag.scale = (0.85, 0.85, 1.3)
    bpy.ops.object.transform_apply(scale=True)
    assign_mat(staff_bag, mats["Leather_Brown"])
    link_to_collection(staff_bag, c_props)

    # -------------------------------------------------------------
    # 7. BACKPACK & BELT ACCESSORIES
    # -------------------------------------------------------------
    bpy.ops.mesh.primitive_cube_add(size=0.24, location=(0.03, 0.21, 0.98))
    pack = bpy.context.active_object
    pack.name = "Block_Backpack_Body"
    pack.scale = (0.9, 0.7, 1.1)
    pack.rotation_euler = (math.radians(-10), 0, 0)
    bpy.ops.object.transform_apply(rotation=True, scale=True)
    assign_mat(pack, mats["Leather_Brown"])
    link_to_collection(pack, c_props)

    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.052, depth=0.30, location=(0.03, 0.25, 1.16))
    bedroll = bpy.context.active_object
    bedroll.name = "Block_Backpack_Bedroll"
    bedroll.rotation_euler = (0, math.radians(90), 0)
    bpy.ops.object.transform_apply(rotation=True)
    assign_mat(bedroll, mats["Cloth_Beige"])
    link_to_collection(bedroll, c_props)

    bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.075, depth=0.22, location=(0.13, 0.21, 1.22))
    herbs = bpy.context.active_object
    herbs.name = "Block_Backpack_Foliage"
    herbs.rotation_euler = (math.radians(-20), math.radians(15), 0)
    bpy.ops.object.transform_apply(rotation=True)
    assign_mat(herbs, mats["Herb_Green"])
    link_to_collection(herbs, c_props)

    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=0.038, location=(0.17, 0.18, 1.10))
    berries = bpy.context.active_object
    berries.name = "Block_Backpack_Berries"
    berries.scale = (0.8, 0.8, 1.3)
    bpy.ops.object.transform_apply(scale=True)
    assign_mat(berries, mats["Berries_Purple"])
    link_to_collection(berries, c_props)

    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=10, radius=0.055, location=(-0.14, -0.13, 0.70))
    pouch1 = bpy.context.active_object
    pouch1.name = "Block_WaistPouch_Leather"
    pouch1.scale = (0.9, 0.8, 1.2)
    bpy.ops.object.transform_apply(scale=True)
    assign_mat(pouch1, mats["Leather_Brown"])
    link_to_collection(pouch1, c_props)

    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=10, radius=0.048, location=(-0.19, -0.10, 0.66))
    pouch2 = bpy.context.active_object
    pouch2.name = "Block_WaistPouch_Sack"
    pouch2.scale = (0.85, 0.85, 1.35)
    bpy.ops.object.transform_apply(scale=True)
    assign_mat(pouch2, mats["Cloth_Beige"])
    link_to_collection(pouch2, c_props)

    bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.045, depth=0.16, location=(0.14, -0.12, 0.70))
    belt_herbs = bpy.context.active_object
    belt_herbs.name = "Block_Waist_Herbs"
    belt_herbs.rotation_euler = (math.radians(170), 0, 0)
    bpy.ops.object.transform_apply(rotation=True)
    assign_mat(belt_herbs, mats["Herb_Green"])
    link_to_collection(belt_herbs, c_props)

def setup_studio_and_cameras(preview_dir):
    c_studio = get_or_create_collection("Studio_Setup")
    
    key_data = bpy.data.lights.new(name="Key_Light", type='AREA')
    key_data.energy = 175.0
    key_data.size = 1.5
    key_data.color = (1.0, 0.96, 0.90)
    key_obj = bpy.data.objects.new("Key_Light", key_data)
    key_obj.location = (1.6, -3.0, 2.2)
    key_obj.rotation_euler = (math.radians(52), math.radians(15), math.radians(28))
    c_studio.objects.link(key_obj)

    fill_data = bpy.data.lights.new(name="Fill_Light", type='AREA')
    fill_data.energy = 75.0
    fill_data.size = 2.2
    fill_data.color = (0.85, 0.92, 1.0)
    fill_obj = bpy.data.objects.new("Fill_Light", fill_data)
    fill_obj.location = (-2.2, -2.6, 1.4)
    fill_obj.rotation_euler = (math.radians(45), math.radians(-15), math.radians(-38))
    c_studio.objects.link(fill_obj)

    rim_data = bpy.data.lights.new(name="Rim_Light", type='AREA')
    rim_data.energy = 230.0
    rim_data.size = 1.2
    rim_data.color = (1.0, 0.95, 0.85)
    rim_obj = bpy.data.objects.new("Rim_Light", rim_data)
    rim_obj.location = (-0.8, 2.4, 2.2)
    rim_obj.rotation_euler = (math.radians(-45), 0, math.radians(160))
    c_studio.objects.link(rim_obj)

    # Front Camera
    cam_front_data = bpy.data.cameras.new("Cam_Front")
    cam_front_data.lens = 58
    cam_front_obj = bpy.data.objects.new("Cam_Front", cam_front_data)
    cam_front_obj.location = (-0.05, -3.8, 0.82)
    cam_front_obj.rotation_euler = (math.radians(90), 0, 0)
    c_studio.objects.link(cam_front_obj)

    # Perspective 3/4 Camera - Pointed accurately at character center
    cam_persp_data = bpy.data.cameras.new("Cam_Perspective_34")
    cam_persp_data.lens = 52
    cam_persp_obj = bpy.data.objects.new("Cam_Perspective_34", cam_persp_data)
    cam_persp_obj.location = (2.3, -2.5, 1.25)
    dir_p = Vector((-0.05, 0.0, 0.82)) - cam_persp_obj.location
    cam_persp_obj.rotation_euler = dir_p.to_track_quat('-Z', 'Y').to_euler()
    c_studio.objects.link(cam_persp_obj)

    # Side Profile Camera (shows backpack, posture, hood drape)
    cam_side_data = bpy.data.cameras.new("Cam_Side")
    cam_side_data.lens = 60
    cam_side_obj = bpy.data.objects.new("Cam_Side", cam_side_data)
    cam_side_obj.location = (3.4, 0.0, 0.82)
    dir_s = Vector((-0.05, 0.0, 0.82)) - cam_side_obj.location
    cam_side_obj.rotation_euler = dir_s.to_track_quat('-Z', 'Y').to_euler()
    c_studio.objects.link(cam_side_obj)

    # Close-up Head/Bust Camera
    cam_close_data = bpy.data.cameras.new("Cam_Closeup")
    cam_close_data.lens = 85
    cam_close_obj = bpy.data.objects.new("Cam_Closeup", cam_close_data)
    cam_close_obj.location = (0.0, -1.8, 1.15)
    dir_c = Vector((0.0, 0.0, 1.15)) - cam_close_obj.location
    cam_close_obj.rotation_euler = dir_c.to_track_quat('-Z', 'Y').to_euler()
    c_studio.objects.link(cam_close_obj)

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
        bg_node.inputs["Color"].default_value = (0.04, 0.04, 0.045, 1.0)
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
        out_path = os.path.join(preview_dir, f"blocking_{name}.png").replace("\\", "/")
        scene.render.filepath = out_path
        print(f"Rendering {name} view to {out_path}...")
        bpy.ops.render.render(write_still=True)

def main():
    workspace = r"c:\Users\Utilisateur\Documents\Dev\Jeux\Relic of the fallen star"
    preview_dir = os.path.join(workspace, "3D MODELS", "Maelor", "previews")
    
    print("=== EXECUTING FIDELITY BLOCKING ===")
    reset_scene()
    mats = create_materials()
    build_maelor_character(mats)
    cams = setup_studio_and_cameras(preview_dir)
    render_previews(cams, preview_dir)
    
    blend_path = os.path.join(workspace, "3D MODELS", "Maelor", "Maelor_gemini_modeling test from ref image_001.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"Saved blend file to {blend_path}")
    print("=== BLOCKING COMPLETE ===")

if __name__ == "__main__":
    main()
