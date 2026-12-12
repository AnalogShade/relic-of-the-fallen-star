"""
build_insects.py
Génération de la faune d'insectes stylisés pour 'Relic of the fallen star'.
Modélisation bmesh, matériaux Principled BSDF, armatures prêtes à l'animation,
et mise en scène studio pour rendu.
"""

import bpy
import bmesh
import math
from mathutils import Vector, Matrix, Euler

# ---------------------------------------------------------------------------
# UTILITAIRES COLLECTIONS & MATÉRIAUX
# ---------------------------------------------------------------------------

def get_or_create_collection(name, parent_col=None):
    if name in bpy.data.collections:
        col = bpy.data.collections[name]
    else:
        col = bpy.data.collections.new(name)
        if parent_col:
            parent_col.children.link(col)
        else:
            bpy.context.scene.collection.children.link(col)
    return col

def clean_collection(col):
    for obj in list(col.objects):
        bpy.data.objects.remove(obj, do_unlink=True)

def create_stylized_material(name, base_color, roughness=0.7, specular=0.5, 
                             metallic=0.0, emission_color=(0,0,0,1), emission_strength=0.0,
                             transmission=0.0, alpha=1.0):
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    tree = mat.node_tree
    bsdf = tree.nodes.get("Principled BSDF")
    if bsdf:
        if "Base Color" in bsdf.inputs:
            bsdf.inputs["Base Color"].default_value = base_color
        if "Roughness" in bsdf.inputs:
            bsdf.inputs["Roughness"].default_value = roughness
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = specular
        elif "Specular" in bsdf.inputs:
            bsdf.inputs["Specular"].default_value = specular
        if "Metallic" in bsdf.inputs:
            bsdf.inputs["Metallic"].default_value = metallic
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = emission_color
        elif "Emission" in bsdf.inputs:
            bsdf.inputs["Emission"].default_value = emission_color
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength
        if "Transmission Weight" in bsdf.inputs:
            bsdf.inputs["Transmission Weight"].default_value = transmission
        elif "Transmission" in bsdf.inputs:
            bsdf.inputs["Transmission"].default_value = transmission
        if "Alpha" in bsdf.inputs:
            bsdf.inputs["Alpha"].default_value = alpha
            
    if alpha < 1.0 or transmission > 0.0:
        if hasattr(mat, 'blend_method'):
            mat.blend_method = 'BLEND'
        if hasattr(mat, 'use_transparent_shadow'):
            mat.use_transparent_shadow = True
            
    return mat

# ---------------------------------------------------------------------------
# MATÉRIAUX
# ---------------------------------------------------------------------------

def init_materials():
    mats = {}
    # Yeux & Chitin générale
    mats['eyes_glossy'] = create_stylized_material("Mat_Insect_Eyes_Glossy", 
        (0.02, 0.02, 0.03, 1.0), roughness=0.08, specular=1.0)
    mats['eyes_catchlight'] = create_stylized_material("Mat_Insect_Catchlight", 
        (1.0, 1.0, 1.0, 1.0), roughness=0.1, specular=1.0, emission_color=(1,1,1,1), emission_strength=2.0)
    mats['chitin_dark'] = create_stylized_material("Mat_Chitin_Dark", 
        (0.06, 0.05, 0.05, 1.0), roughness=0.7, specular=0.4)

    # 1. PAPILLONS
    # Morpho Azure
    mats['morpho_wing'] = create_stylized_material("Mat_Morpho_Wing", 
        (0.04, 0.55, 0.95, 1.0), roughness=0.35, specular=0.8,
        emission_color=(0.02, 0.35, 0.85, 1.0), emission_strength=0.6)
    mats['morpho_border'] = create_stylized_material("Mat_Morpho_Border", 
        (0.015, 0.02, 0.06, 1.0), roughness=0.6, specular=0.4)
    mats['morpho_spots'] = create_stylized_material("Mat_Morpho_Spots", 
        (0.9, 0.98, 1.0, 1.0), roughness=0.2, specular=0.9,
        emission_color=(0.7, 0.95, 1.0, 1.0), emission_strength=1.8)

    # Monarque Sunset
    mats['monarque_wing'] = create_stylized_material("Mat_Monarque_Wing", 
        (0.95, 0.42, 0.03, 1.0), roughness=0.4, specular=0.6,
        emission_color=(0.85, 0.28, 0.01, 1.0), emission_strength=0.5)
    mats['monarque_border'] = create_stylized_material("Mat_Monarque_Border", 
        (0.05, 0.02, 0.02, 1.0), roughness=0.65, specular=0.3)
    mats['monarque_spots'] = create_stylized_material("Mat_Monarque_Spots", 
        (1.0, 0.95, 0.85, 1.0), roughness=0.25, specular=0.8,
        emission_color=(1.0, 0.95, 0.8, 1.0), emission_strength=1.2)

    # Émeraude Sylvestre
    mats['emeraude_wing'] = create_stylized_material("Mat_Emeraude_Wing", 
        (0.12, 0.85, 0.52, 1.0), roughness=0.35, specular=0.7,
        emission_color=(0.08, 0.65, 0.38, 1.0), emission_strength=0.6)
    mats['emeraude_border'] = create_stylized_material("Mat_Emeraude_Border", 
        (0.02, 0.12, 0.06, 1.0), roughness=0.6, specular=0.4)
    mats['emeraude_spots'] = create_stylized_material("Mat_Emeraude_Spots", 
        (1.0, 0.92, 0.35, 1.0), roughness=0.2, specular=0.9,
        emission_color=(1.0, 0.88, 0.3, 1.0), emission_strength=1.6)

    # 2. LUCIOLES
    # Solaire Dorée
    mats['firefly_body_solar'] = create_stylized_material("Mat_Firefly_Body_Solar", 
        (0.15, 0.18, 0.12, 1.0), roughness=0.65, specular=0.5)
    mats['firefly_elytra_solar'] = create_stylized_material("Mat_Firefly_Elytra_Solar", 
        (0.24, 0.16, 0.09, 1.0), roughness=0.5, specular=0.6)
    mats['firefly_lantern_solar'] = create_stylized_material("Mat_Firefly_Lantern_Solar", 
        (0.9, 1.0, 0.3, 1.0), roughness=0.2, specular=0.9,
        emission_color=(0.95, 1.0, 0.25, 1.0), emission_strength=8.0)
    mats['firefly_underwing'] = create_stylized_material("Mat_Firefly_Underwing", 
        (0.9, 0.95, 1.0, 0.6), roughness=0.3, specular=0.7, alpha=0.5, transmission=0.4)

    # Céleste Nuit
    mats['firefly_body_celestial'] = create_stylized_material("Mat_Firefly_Body_Celestial", 
        (0.08, 0.09, 0.18, 1.0), roughness=0.6, specular=0.6)
    mats['firefly_elytra_celestial'] = create_stylized_material("Mat_Firefly_Elytra_Celestial", 
        (0.12, 0.14, 0.28, 1.0), roughness=0.45, specular=0.7)
    mats['firefly_lantern_celestial'] = create_stylized_material("Mat_Firefly_Lantern_Celestial", 
        (0.3, 0.85, 1.0, 1.0), roughness=0.2, specular=0.9,
        emission_color=(0.25, 0.9, 1.0, 1.0), emission_strength=9.0)

    # 3. FOURMIS
    # Rousse des bois
    mats['ant_red_head'] = create_stylized_material("Mat_Ant_Red_Head", 
        (0.55, 0.20, 0.08, 1.0), roughness=0.6, specular=0.5)
    mats['ant_red_body'] = create_stylized_material("Mat_Ant_Red_Body", 
        (0.42, 0.15, 0.06, 1.0), roughness=0.65, specular=0.4)
    mats['ant_red_gaster'] = create_stylized_material("Mat_Ant_Red_Gaster", 
        (0.28, 0.09, 0.04, 1.0), roughness=0.55, specular=0.6)
    mats['ant_mandibles'] = create_stylized_material("Mat_Ant_Mandibles", 
        (0.20, 0.07, 0.03, 1.0), roughness=0.7, specular=0.3)

    # Noire Obsidienne
    mats['ant_black_chitin'] = create_stylized_material("Mat_Ant_Black_Chitin", 
        (0.08, 0.08, 0.10, 1.0), roughness=0.35, specular=0.8)
    mats['ant_black_gaster'] = create_stylized_material("Mat_Ant_Black_Gaster", 
        (0.05, 0.05, 0.07, 1.0), roughness=0.3, specular=0.9)

    # 4. ARAIGNÉES
    # Écorce & Mousse
    mats['spider_bark_body'] = create_stylized_material("Mat_Spider_Bark_Body", 
        (0.28, 0.19, 0.13, 1.0), roughness=0.8, specular=0.3)
    mats['spider_moss_pattern'] = create_stylized_material("Mat_Spider_Moss_Pattern", 
        (0.35, 0.55, 0.22, 1.0), roughness=0.85, specular=0.2)
    mats['spider_belly_cream'] = create_stylized_material("Mat_Spider_Belly_Cream", 
        (0.75, 0.68, 0.55, 1.0), roughness=0.75, specular=0.3)

    # Bijou Velours
    mats['spider_jewel_body'] = create_stylized_material("Mat_Spider_Jewel_Body", 
        (0.12, 0.08, 0.20, 1.0), roughness=0.5, specular=0.6)
    mats['spider_jewel_accent'] = create_stylized_material("Mat_Spider_Jewel_Accent", 
        (0.10, 0.70, 0.65, 1.0), roughness=0.35, specular=0.9,
        emission_color=(0.08, 0.60, 0.55, 1.0), emission_strength=1.0)
    mats['spider_jewel_gold'] = create_stylized_material("Mat_Spider_Jewel_Gold", 
        (0.95, 0.80, 0.25, 1.0), roughness=0.3, specular=0.9,
        emission_color=(0.95, 0.80, 0.20, 1.0), emission_strength=1.5)

    return mats

# ---------------------------------------------------------------------------
# 1. BUTTERFLY BUILDER
# ---------------------------------------------------------------------------

def build_butterfly(name_prefix, col, loc=(0,0,0), rot=(0,0,0),
                    m_wing=None, m_border=None, m_spots=None, 
                    m_body=None, m_eyes=None, m_catch=None):
    
    # Armature
    arm_data = bpy.data.armatures.new(f"{name_prefix}_ArmatureData")
    arm_obj = bpy.data.objects.new(f"{name_prefix}_Armature", arm_data)
    col.objects.link(arm_obj)
    arm_obj.location = loc
    arm_obj.rotation_euler = rot
    arm_obj.show_in_front = True

    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm_data.edit_bones

    b_root = eb.new("Thorax")
    b_root.head = Vector((0, -0.03, 0))
    b_root.tail = Vector((0, 0.03, 0.01))

    b_ab = eb.new("Abdomen")
    b_ab.head = Vector((0, -0.04, 0))
    b_ab.tail = Vector((0, -0.16, -0.01))
    b_ab.parent = b_root

    b_head = eb.new("Head")
    b_head.head = Vector((0, 0.04, 0.005))
    b_head.tail = Vector((0, 0.08, 0.015))
    b_head.parent = b_root

    b_wf_l = eb.new("Wing_Fore_L")
    b_wf_l.head = Vector((0.015, 0.015, 0.012))
    b_wf_l.tail = Vector((0.15, 0.08, 0.022))
    b_wf_l.parent = b_root

    b_wh_l = eb.new("Wing_Hind_L")
    b_wh_l.head = Vector((0.014, -0.020, 0.008))
    b_wh_l.tail = Vector((0.10, -0.08, 0.006))
    b_wh_l.parent = b_root

    b_wf_r = eb.new("Wing_Fore_R")
    b_wf_r.head = Vector((-0.015, 0.015, 0.012))
    b_wf_r.tail = Vector((-0.15, 0.08, 0.022))
    b_wf_r.parent = b_root

    b_wh_r = eb.new("Wing_Hind_R")
    b_wh_r.head = Vector((-0.014, -0.020, 0.008))
    b_wh_r.tail = Vector((-0.10, -0.08, 0.006))
    b_wh_r.parent = b_root

    bpy.ops.object.mode_set(mode='OBJECT')

    # Mesh
    mesh = bpy.data.meshes.new(f"{name_prefix}_Mesh")
    obj = bpy.data.objects.new(f"{name_prefix}", mesh)
    col.objects.link(obj)
    obj.location = (0, 0, 0)
    obj.rotation_euler = (0, 0, 0)

    bm = bmesh.new()
    for m in [m_wing, m_border, m_spots, m_body, m_eyes, m_catch]:
        if m:
            obj.data.materials.append(m)

    vg_map = {
        "Thorax": [], "Abdomen": [], "Head": [],
        "Wing_Fore_L": [], "Wing_Fore_R": [],
        "Wing_Hind_L": [], "Wing_Hind_R": []
    }

    # Thorax
    t_rings = 5
    t_sectors = 8
    t_verts = []
    for r in range(t_rings + 1):
        v = r / t_rings
        y = (v - 0.5) * 0.08
        rad = math.sin(v * math.pi) * 0.022 + 0.004
        ring = []
        for s in range(t_sectors):
            ang = s * 2 * math.pi / t_sectors
            x = math.cos(ang) * rad * 0.85
            z = math.sin(ang) * rad * 1.1
            vert = bm.verts.new(Vector((x, y, z)))
            ring.append(vert)
            vg_map["Thorax"].append(vert)
        t_verts.append(ring)
    
    for r in range(t_rings):
        for s in range(t_sectors):
            s_next = (s + 1) % t_sectors
            f = bm.faces.new([t_verts[r][s], t_verts[r+1][s], t_verts[r+1][s_next], t_verts[r][s_next]])
            f.material_index = 3

    # Abdomen
    ab_rings = 6
    ab_sectors = 8
    ab_verts = []
    for r in range(ab_rings + 1):
        v = r / ab_rings
        y = -0.04 - v * 0.12
        rad = math.sin((1.0 - v * 0.85) * math.pi * 0.5) * (0.018 * (1.0 - v * 0.6) + 0.003)
        z_offset = - math.sin(v * math.pi * 0.7) * 0.01
        ring = []
        for s in range(ab_sectors):
            ang = s * 2 * math.pi / ab_sectors
            x = math.cos(ang) * rad * 0.9
            z = math.sin(ang) * rad + z_offset
            vert = bm.verts.new(Vector((x, y, z)))
            ring.append(vert)
            vg_map["Abdomen"].append(vert)
        ab_verts.append(ring)

    for r in range(ab_rings):
        for s in range(ab_sectors):
            s_next = (s + 1) % ab_sectors
            f = bm.faces.new([ab_verts[r][s], ab_verts[r+1][s], ab_verts[r+1][s_next], ab_verts[r][s_next]])
            f.material_index = 3

    cap_ab = bm.verts.new(Vector((0, -0.165, -0.01)))
    vg_map["Abdomen"].append(cap_ab)
    for s in range(ab_sectors):
        s_next = (s + 1) % ab_sectors
        f = bm.faces.new([ab_verts[ab_rings][s], cap_ab, ab_verts[ab_rings][s_next]])
        f.material_index = 3

    # Head
    head_rings = 4
    head_sectors = 8
    h_verts = []
    for r in range(head_rings + 1):
        v = r / head_rings
        theta = v * math.pi
        rad = math.sin(theta) * 0.016
        y = 0.052 + math.cos(theta) * 0.016
        ring = []
        for s in range(head_sectors):
            ang = s * 2 * math.pi / head_sectors
            x = math.cos(ang) * rad
            z = 0.005 + math.sin(ang) * rad * 1.05
            vert = bm.verts.new(Vector((x, y, z)))
            ring.append(vert)
            vg_map["Head"].append(vert)
        h_verts.append(ring)

    for r in range(head_rings):
        for s in range(head_sectors):
            s_next = (s + 1) % head_sectors
            f = bm.faces.new([h_verts[r][s], h_verts[r+1][s], h_verts[r+1][s_next], h_verts[r][s_next]])
            f.material_index = 3

    h_cap = bm.verts.new(Vector((0, 0.069, 0.005)))
    vg_map["Head"].append(h_cap)
    for s in range(head_sectors):
        s_next = (s + 1) % head_sectors
        f = bm.faces.new([h_verts[0][s], h_verts[0][s_next], h_cap])
        f.material_index = 3

    # Eyes & Antennae
    for side, s_sign in [("L", 1), ("R", -1)]:
        eye_c = Vector((s_sign * 0.013, 0.055, 0.012))
        eye_r = 0.008
        e_verts = []
        for er in range(3):
            ev = (er + 1) / 3.0
            erad = math.sin(ev * math.pi * 0.5) * eye_r
            ey = eye_c.y + math.cos(ev * math.pi * 0.5) * eye_r * 0.6
            ring = []
            for es in range(6):
                ang = es * 2 * math.pi / 6
                ex = eye_c.x + s_sign * math.cos(ang) * erad * 0.8
                ez = eye_c.z + math.sin(ang) * erad
                v = bm.verts.new(Vector((ex, ey, ez)))
                ring.append(v)
                vg_map["Head"].append(v)
            e_verts.append(ring)
        for er in range(2):
            for es in range(6):
                es_next = (es + 1) % 6
                f = bm.faces.new([e_verts[er][es], e_verts[er+1][es], e_verts[er+1][es_next], e_verts[er][es_next]])
                f.material_index = 4

        p_front = bm.verts.new(Vector((eye_c.x + s_sign * 0.004, eye_c.y + 0.007, eye_c.z + 0.002)))
        vg_map["Head"].append(p_front)
        for es in range(6):
            es_next = (es + 1) % 6
            f = bm.faces.new([e_verts[0][es], p_front, e_verts[0][es_next]])
            f.material_index = 5

        # Antenna
        pts = [
            Vector((s_sign * 0.006, 0.060, 0.018)),
            Vector((s_sign * 0.020, 0.075, 0.040)),
            Vector((s_sign * 0.038, 0.085, 0.060)),
            Vector((s_sign * 0.055, 0.080, 0.072)),
        ]
        prev_ring = None
        for i, pt in enumerate(pts):
            w = 0.002 if i < 3 else 0.005
            r_v = [
                bm.verts.new(pt + Vector((-w*0.5, 0, -w*0.5))),
                bm.verts.new(pt + Vector((w*0.5, 0, -w*0.5))),
                bm.verts.new(pt + Vector((w*0.5, 0, w*0.5))),
                bm.verts.new(pt + Vector((-w*0.5, 0, w*0.5)))
            ]
            for rv in r_v:
                vg_map["Head"].append(rv)
            if prev_ring:
                mat_idx = 2 if i == 3 else 3
                for q in range(4):
                    q_next = (q + 1) % 4
                    f = bm.faces.new([prev_ring[q], r_v[q], r_v[q_next], prev_ring[q_next]])
                    f.material_index = mat_idx
            prev_ring = r_v

    # Wings
    for side, s_sign in [("L", 1), ("R", -1)]:
        vg_fore = f"Wing_Fore_{side}"
        vg_hind = f"Wing_Hind_{side}"
        
        # Forewing
        hub_f = bm.verts.new(Vector((s_sign * 0.015, 0.015, 0.012)))
        vg_map[vg_fore].append(hub_f)
        
        inner_f = [
            Vector((s_sign * 0.025, 0.015, 0.012)),
            Vector((s_sign * 0.060, 0.040, 0.016)),
            Vector((s_sign * 0.110, 0.070, 0.020)),
            Vector((s_sign * 0.150, 0.075, 0.022)),
            Vector((s_sign * 0.155, 0.045, 0.020)),
            Vector((s_sign * 0.135, 0.015, 0.018)),
            Vector((s_sign * 0.100, -0.015, 0.015)),
            Vector((s_sign * 0.055, -0.015, 0.013)),
        ]
        outer_f = [
            Vector((s_sign * 0.025, 0.018, 0.012)),
            Vector((s_sign * 0.070, 0.052, 0.017)),
            Vector((s_sign * 0.130, 0.090, 0.022)),
            Vector((s_sign * 0.180, 0.095, 0.024)),
            Vector((s_sign * 0.185, 0.055, 0.021)),
            Vector((s_sign * 0.160, 0.015, 0.019)),
            Vector((s_sign * 0.115, -0.025, 0.015)),
            Vector((s_sign * 0.060, -0.022, 0.013)),
        ]
        in_verts = [bm.verts.new(p) for p in inner_f]
        out_verts = [bm.verts.new(p) for p in outer_f]
        for v in in_verts + out_verts:
            vg_map[vg_fore].append(v)
            
        for i in range(len(in_verts) - 1):
            if s_sign == 1:
                f = bm.faces.new([hub_f, in_verts[i], in_verts[i+1]])
            else:
                f = bm.faces.new([hub_f, in_verts[i+1], in_verts[i]])
            f.material_index = 0
            
        for i in range(len(in_verts) - 1):
            mat_idx = 2 if (i in [2, 4, 5]) else 1
            if s_sign == 1:
                f = bm.faces.new([in_verts[i], out_verts[i], out_verts[i+1], in_verts[i+1]])
            else:
                f = bm.faces.new([in_verts[i], in_verts[i+1], out_verts[i+1], out_verts[i]])
            f.material_index = mat_idx

        # Hindwing
        hub_h = bm.verts.new(Vector((s_sign * 0.014, -0.020, 0.008)))
        vg_map[vg_hind].append(hub_h)
        
        inner_h = [
            Vector((s_sign * 0.025, -0.020, 0.008)),
            Vector((s_sign * 0.065, -0.015, 0.010)),
            Vector((s_sign * 0.095, -0.040, 0.008)),
            Vector((s_sign * 0.100, -0.075, 0.006)),
            Vector((s_sign * 0.075, -0.100, 0.004)),
            Vector((s_sign * 0.045, -0.090, 0.004)),
            Vector((s_sign * 0.025, -0.055, 0.006)),
        ]
        outer_h = [
            Vector((s_sign * 0.025, -0.022, 0.008)),
            Vector((s_sign * 0.075, -0.018, 0.011)),
            Vector((s_sign * 0.115, -0.048, 0.009)),
            Vector((s_sign * 0.120, -0.090, 0.006)),
            Vector((s_sign * 0.090, -0.120, 0.003)),
            Vector((s_sign * 0.050, -0.108, 0.003)),
            Vector((s_sign * 0.025, -0.062, 0.006)),
        ]
        h_in_verts = [bm.verts.new(p) for p in inner_h]
        h_out_verts = [bm.verts.new(p) for p in outer_h]
        for v in h_in_verts + h_out_verts:
            vg_map[vg_hind].append(v)
            
        for i in range(len(h_in_verts) - 1):
            if s_sign == 1:
                f = bm.faces.new([hub_h, h_in_verts[i], h_in_verts[i+1]])
            else:
                f = bm.faces.new([hub_h, h_in_verts[i+1], h_in_verts[i]])
            f.material_index = 0
            
        for i in range(len(h_in_verts) - 1):
            mat_idx = 2 if (i in [2, 3, 4]) else 1
            if s_sign == 1:
                f = bm.faces.new([h_in_verts[i], h_out_verts[i], h_out_verts[i+1], h_in_verts[i+1]])
            else:
                f = bm.faces.new([h_in_verts[i], h_in_verts[i+1], h_out_verts[i+1], h_out_verts[i]])
            f.material_index = mat_idx

    # Collect indices BEFORE bm.free()!
    bm.verts.ensure_lookup_table()
    vg_indices = {
        grp_name: [v.index for v in v_list if v.is_valid]
        for grp_name, v_list in vg_map.items()
    }

    bm.to_mesh(mesh)
    bm.free()

    for p in mesh.polygons:
        p.use_smooth = True

    # Assign vertex groups
    for grp_name, idx_list in vg_indices.items():
        if idx_list:
            vg = obj.vertex_groups.new(name=grp_name)
            vg.add(idx_list, 1.0, 'REPLACE')

    obj.parent = arm_obj
    mod = obj.modifiers.new(name="Armature", type='ARMATURE')
    mod.object = arm_obj

    # Pose default
    p_bones = arm_obj.pose.bones
    if "Wing_Fore_L" in p_bones and "Wing_Hind_L" in p_bones:
        p_bones["Wing_Fore_L"].rotation_mode = 'XYZ'
        p_bones["Wing_Fore_L"].rotation_euler = (0, 0, math.radians(18))
        p_bones["Wing_Hind_L"].rotation_mode = 'XYZ'
        p_bones["Wing_Hind_L"].rotation_euler = (0, 0, math.radians(15))
        p_bones["Wing_Fore_R"].rotation_mode = 'XYZ'
        p_bones["Wing_Fore_R"].rotation_euler = (0, 0, math.radians(-18))
        p_bones["Wing_Hind_R"].rotation_mode = 'XYZ'
        p_bones["Wing_Hind_R"].rotation_euler = (0, 0, math.radians(-15))

    return arm_obj, obj

# ---------------------------------------------------------------------------
# 2. FIREFLY BUILDER
# ---------------------------------------------------------------------------

def build_firefly(name_prefix, col, loc=(0,0,0), rot=(0,0,0),
                  m_body=None, m_elytra=None, m_lantern=None, m_underwing=None,
                  m_eyes=None, m_catch=None, light_color=(0.95, 1.0, 0.3), light_energy=1.2):
    
    # Armature
    arm_data = bpy.data.armatures.new(f"{name_prefix}_ArmatureData")
    arm_obj = bpy.data.objects.new(f"{name_prefix}_Armature", arm_data)
    col.objects.link(arm_obj)
    arm_obj.location = loc
    arm_obj.rotation_euler = rot
    arm_obj.show_in_front = True

    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm_data.edit_bones

    b_root = eb.new("Thorax")
    b_root.head = Vector((0, -0.02, 0))
    b_root.tail = Vector((0, 0.03, 0.01))

    b_ab = eb.new("Abdomen")
    b_ab.head = Vector((0, -0.02, 0.005))
    b_ab.tail = Vector((0, -0.08, -0.005))
    b_ab.parent = b_root

    b_lan = eb.new("Lantern")
    b_lan.head = Vector((0, -0.08, -0.005))
    b_lan.tail = Vector((0, -0.14, -0.01))
    b_lan.parent = b_ab

    b_head = eb.new("Head")
    b_head.head = Vector((0, 0.03, 0.005))
    b_head.tail = Vector((0, 0.07, 0.005))
    b_head.parent = b_root

    b_el_l = eb.new("Elytron_L")
    b_el_l.head = Vector((0.015, 0.01, 0.02))
    b_el_l.tail = Vector((0.05, -0.10, 0.015))
    b_el_l.parent = b_root

    b_el_r = eb.new("Elytron_R")
    b_el_r.head = Vector((-0.015, 0.01, 0.02))
    b_el_r.tail = Vector((-0.05, -0.10, 0.015))
    b_el_r.parent = b_root

    b_w_l = eb.new("FlightWing_L")
    b_w_l.head = Vector((0.01, 0.00, 0.015))
    b_w_l.tail = Vector((0.09, -0.06, 0.015))
    b_w_l.parent = b_root

    b_w_r = eb.new("FlightWing_R")
    b_w_r.head = Vector((-0.01, 0.00, 0.015))
    b_w_r.tail = Vector((-0.09, -0.06, 0.015))
    b_w_r.parent = b_root

    for side, s_sign in [("L", 1), ("R", -1)]:
        for i, y_pos in enumerate([0.02, 0.00, -0.02]):
            b_leg = eb.new(f"Leg_{i+1}_{side}")
            b_leg.head = Vector((s_sign * 0.015, y_pos, -0.005))
            b_leg.tail = Vector((s_sign * 0.045, y_pos - 0.01, -0.035))
            b_leg.parent = b_root

    bpy.ops.object.mode_set(mode='OBJECT')

    # Mesh
    mesh = bpy.data.meshes.new(f"{name_prefix}_Mesh")
    obj = bpy.data.objects.new(f"{name_prefix}", mesh)
    col.objects.link(obj)
    obj.location = (0, 0, 0)
    obj.rotation_euler = (0, 0, 0)

    bm = bmesh.new()
    for m in [m_body, m_elytra, m_lantern, m_underwing, m_eyes, m_catch]:
        if m:
            obj.data.materials.append(m)

    vg_map = {
        "Thorax": [], "Abdomen": [], "Lantern": [], "Head": [],
        "Elytron_L": [], "Elytron_R": [],
        "FlightWing_L": [], "FlightWing_R": []
    }
    for side in ["L", "R"]:
        for i in range(1, 4):
            vg_map[f"Leg_{i}_{side}"] = []

    # 1. Pronotum / Thorax
    t_rings = 4
    t_sec = 8
    t_verts = []
    for r in range(t_rings + 1):
        v = r / t_rings
        y = (v - 0.4) * 0.06
        rad_x = math.sin(v * math.pi) * 0.028 + 0.006
        rad_z = math.sin(v * math.pi) * 0.022 + 0.005
        ring = []
        for s in range(t_sec):
            ang = s * 2 * math.pi / t_sec
            x = math.cos(ang) * rad_x
            z = 0.005 + math.sin(ang) * rad_z
            vert = bm.verts.new(Vector((x, y, z)))
            ring.append(vert)
            vg_map["Thorax"].append(vert)
        t_verts.append(ring)

    for r in range(t_rings):
        for s in range(t_sec):
            s_next = (s + 1) % t_sec
            f = bm.faces.new([t_verts[r][s], t_verts[r+1][s], t_verts[r+1][s_next], t_verts[r][s_next]])
            f.material_index = 0

    # 2. Abdomen upper base
    ab_rings = 3
    ab_verts = []
    for r in range(ab_rings + 1):
        v = r / ab_rings
        y = -0.02 - v * 0.05
        rad_x = (0.030 - v * 0.005)
        rad_z = (0.020 - v * 0.003)
        ring = []
        for s in range(t_sec):
            ang = s * 2 * math.pi / t_sec
            x = math.cos(ang) * rad_x
            z = -0.002 + math.sin(ang) * rad_z
            vert = bm.verts.new(Vector((x, y, z)))
            ring.append(vert)
            vg_map["Abdomen"].append(vert)
        ab_verts.append(ring)

    for r in range(ab_rings):
        for s in range(t_sec):
            s_next = (s + 1) % t_sec
            f = bm.faces.new([ab_verts[r][s], ab_verts[r+1][s], ab_verts[r+1][s_next], ab_verts[r][s_next]])
            f.material_index = 0

    # 3. LANTERNE (Luminescent Organ)
    lan_rings = 4
    lan_verts = []
    for r in range(lan_rings + 1):
        v = r / lan_rings
        y = -0.07 - v * 0.065
        rad = math.sin(v * math.pi) * 0.026 + (1.0 - v) * 0.015
        ring = []
        for s in range(t_sec):
            ang = s * 2 * math.pi / t_sec
            x = math.cos(ang) * rad
            z = -0.005 + math.sin(ang) * rad * 0.95
            vert = bm.verts.new(Vector((x, y, z)))
            ring.append(vert)
            vg_map["Lantern"].append(vert)
        lan_verts.append(ring)

    for r in range(lan_rings):
        for s in range(t_sec):
            s_next = (s + 1) % t_sec
            f = bm.faces.new([lan_verts[r][s], lan_verts[r+1][s], lan_verts[r+1][s_next], lan_verts[r][s_next]])
            f.material_index = 2

    tip_vert = bm.verts.new(Vector((0, -0.138, -0.006)))
    vg_map["Lantern"].append(tip_vert)
    for s in range(t_sec):
        s_next = (s + 1) % t_sec
        f = bm.faces.new([lan_verts[lan_rings][s], tip_vert, lan_verts[lan_rings][s_next]])
        f.material_index = 2

    # 4. Head & Eyes
    h_rings = 3
    h_verts = []
    for r in range(h_rings + 1):
        v = r / h_rings
        theta = v * math.pi
        rad = math.sin(theta) * 0.018
        y = 0.038 + math.cos(theta) * 0.016
        ring = []
        for s in range(t_sec):
            ang = s * 2 * math.pi / t_sec
            x = math.cos(ang) * rad * 0.9
            z = 0.005 + math.sin(ang) * rad * 0.9
            vert = bm.verts.new(Vector((x, y, z)))
            ring.append(vert)
            vg_map["Head"].append(vert)
        h_verts.append(ring)

    for r in range(h_rings):
        for s in range(t_sec):
            s_next = (s + 1) % t_sec
            f = bm.faces.new([h_verts[r][s], h_verts[r+1][s], h_verts[r+1][s_next], h_verts[r][s_next]])
            f.material_index = 0

    h_front = bm.verts.new(Vector((0, 0.055, 0.005)))
    vg_map["Head"].append(h_front)
    for s in range(t_sec):
        s_next = (s + 1) % t_sec
        f = bm.faces.new([h_verts[0][s], h_verts[0][s_next], h_front])
        f.material_index = 0

    for side, s_sign in [("L", 1), ("R", -1)]:
        eye_c = Vector((s_sign * 0.013, 0.042, 0.012))
        eye_r = 0.009
        e_verts = []
        for er in range(3):
            ev = (er + 1) / 3.0
            erad = math.sin(ev * math.pi * 0.5) * eye_r
            ey = eye_c.y + math.cos(ev * math.pi * 0.5) * eye_r * 0.6
            ring = []
            for es in range(6):
                ang = es * 2 * math.pi / 6
                ex = eye_c.x + s_sign * math.cos(ang) * erad * 0.8
                ez = eye_c.z + math.sin(ang) * erad
                v = bm.verts.new(Vector((ex, ey, ez)))
                ring.append(v)
                vg_map["Head"].append(v)
            e_verts.append(ring)
        for er in range(2):
            for es in range(6):
                es_next = (es + 1) % 6
                f = bm.faces.new([e_verts[er][es], e_verts[er+1][es], e_verts[er+1][es_next], e_verts[er][es_next]])
                f.material_index = 4

        p_pupil = bm.verts.new(Vector((eye_c.x + s_sign * 0.003, eye_c.y + 0.006, eye_c.z + 0.003)))
        vg_map["Head"].append(p_pupil)
        for es in range(6):
            es_next = (es + 1) % 6
            f = bm.faces.new([e_verts[0][es], p_pupil, e_verts[0][es_next]])
            f.material_index = 5

        # Antennae
        pts = [
            Vector((s_sign * 0.006, 0.048, 0.018)),
            Vector((s_sign * 0.014, 0.062, 0.030)),
            Vector((s_sign * 0.024, 0.072, 0.038))
        ]
        prev_r = None
        for i, pt in enumerate(pts):
            w = 0.0018
            r_v = [
                bm.verts.new(pt + Vector((-w, 0, -w))),
                bm.verts.new(pt + Vector((w, 0, -w))),
                bm.verts.new(pt + Vector((w, 0, w))),
                bm.verts.new(pt + Vector((-w, 0, w)))
            ]
            for rv in r_v:
                vg_map["Head"].append(rv)
            if prev_r:
                for q in range(4):
                    q_next = (q + 1) % 4
                    f = bm.faces.new([prev_r[q], r_v[q], r_v[q_next], prev_r[q_next]])
                    f.material_index = 0
            prev_r = r_v

    # 5. ELYTRA
    for side, s_sign in [("L", 1), ("R", -1)]:
        vg_el = f"Elytron_{side}"
        el_rings = 4
        el_strip = []
        for r in range(el_rings + 1):
            v = r / el_rings
            y = 0.015 - v * 0.12
            rad = math.sin((1.0 - v * 0.6) * math.pi * 0.5) * 0.026
            z_arch = 0.024 - v * 0.012 + math.sin(v * math.pi) * 0.006
            
            p_inner = Vector((s_sign * 0.003, y, z_arch))
            p_mid   = Vector((s_sign * (rad * 0.6 + 0.006), y, z_arch + 0.004))
            p_outer = Vector((s_sign * (rad + 0.008), y, z_arch - 0.012))
            
            v0 = bm.verts.new(p_inner)
            v1 = bm.verts.new(p_mid)
            v2 = bm.verts.new(p_outer)
            for v_obj in [v0, v1, v2]:
                vg_map[vg_el].append(v_obj)
            el_strip.append([v0, v1, v2])

        for r in range(el_rings):
            for col_i in range(2):
                if s_sign == 1:
                    f = bm.faces.new([el_strip[r][col_i], el_strip[r+1][col_i], 
                                      el_strip[r+1][col_i+1], el_strip[r][col_i+1]])
                else:
                    f = bm.faces.new([el_strip[r][col_i], el_strip[r][col_i+1], 
                                      el_strip[r+1][col_i+1], el_strip[r+1][col_i]])
                f.material_index = 1

    # 6. FLIGHT WINGS
    for side, s_sign in [("L", 1), ("R", -1)]:
        vg_w = f"FlightWing_{side}"
        root_w = bm.verts.new(Vector((s_sign * 0.01, 0.00, 0.015)))
        vg_map[vg_w].append(root_w)
        
        w_pts = [
            Vector((s_sign * 0.02, 0.01, 0.016)),
            Vector((s_sign * 0.05, 0.00, 0.016)),
            Vector((s_sign * 0.09, -0.03, 0.015)),
            Vector((s_sign * 0.08, -0.07, 0.014)),
            Vector((s_sign * 0.04, -0.06, 0.014)),
        ]
        w_verts = [bm.verts.new(p) for p in w_pts]
        for wv in w_verts:
            vg_map[vg_w].append(wv)
        for i in range(len(w_verts) - 1):
            if s_sign == 1:
                f = bm.faces.new([root_w, w_verts[i], w_verts[i+1]])
            else:
                f = bm.faces.new([root_w, w_verts[i+1], w_verts[i]])
            f.material_index = 3

    # 7. LEGS (Solid jointed legs without loose vertices)
    for side, s_sign in [("L", 1), ("R", -1)]:
        for leg_i, (y_pos, spread_ang) in enumerate([
            (0.018, 0.4),
            (0.002, 0.0),
            (-0.016, -0.4)
        ]):
            vg_leg = f"Leg_{leg_i+1}_{side}"
            p_base = Vector((s_sign * 0.012, y_pos, -0.006))
            p_knee = Vector((s_sign * 0.028, y_pos + spread_ang * 0.015, 0.006))
            p_foot = Vector((s_sign * 0.044, y_pos + spread_ang * 0.025, -0.026))

            w = 0.0022
            v_b = [bm.verts.new(p_base + Vector((0, -w, -w))), bm.verts.new(p_base + Vector((0, w, -w))),
                   bm.verts.new(p_base + Vector((0, w, w))), bm.verts.new(p_base + Vector((0, -w, w)))]
            v_k = [bm.verts.new(p_knee + Vector((0, -w, -w))), bm.verts.new(p_knee + Vector((0, w, -w))),
                   bm.verts.new(p_knee + Vector((0, w, w))), bm.verts.new(p_knee + Vector((0, -w, w)))]
            v_f = [bm.verts.new(p_foot + Vector((0, -w*0.7, -w*0.7))), bm.verts.new(p_foot + Vector((0, w*0.7, -w*0.7))),
                   bm.verts.new(p_foot + Vector((0, w*0.7, w*0.7))), bm.verts.new(p_foot + Vector((0, -w*0.7, w*0.7)))]

            for v in v_b + v_k + v_f:
                vg_map[vg_leg].append(v)

            for q in range(4):
                q_next = (q + 1) % 4
                f1 = bm.faces.new([v_b[q], v_k[q], v_k[q_next], v_b[q_next]])
                f2 = bm.faces.new([v_k[q], v_f[q], v_f[q_next], v_k[q_next]])
                f1.material_index = 0
                f2.material_index = 0

    # Collect indices BEFORE bm.free()!
    bm.verts.ensure_lookup_table()
    vg_indices = {
        grp_name: [v.index for v in v_list if v.is_valid]
        for grp_name, v_list in vg_map.items()
    }

    bm.to_mesh(mesh)
    bm.free()

    for p in mesh.polygons:
        p.use_smooth = True

    for grp_name, idx_list in vg_indices.items():
        if idx_list:
            vg = obj.vertex_groups.new(name=grp_name)
            vg.add(idx_list, 1.0, 'REPLACE')

    obj.parent = arm_obj
    mod = obj.modifiers.new(name="Armature", type='ARMATURE')
    mod.object = arm_obj

    # Light child
    light_data = bpy.data.lights.new(name=f"{name_prefix}_Light", type='POINT')
    light_data.color = light_color
    light_data.energy = light_energy
    light_data.shadow_soft_size = 0.05
    light_obj = bpy.data.objects.new(f"{name_prefix}_Light", light_data)
    col.objects.link(light_obj)
    light_obj.parent = arm_obj
    light_obj.parent_type = 'BONE'
    light_obj.parent_bone = 'Lantern'
    light_obj.location = Vector((0, 0, 0))

    # Pose default
    p_bones = arm_obj.pose.bones
    if "Elytron_L" in p_bones:
        p_bones["Elytron_L"].rotation_mode = 'XYZ'
        p_bones["Elytron_L"].rotation_euler = (math.radians(-10), math.radians(25), math.radians(15))
        p_bones["Elytron_R"].rotation_mode = 'XYZ'
        p_bones["Elytron_R"].rotation_euler = (math.radians(-10), math.radians(-25), math.radians(-15))
    if "FlightWing_L" in p_bones:
        p_bones["FlightWing_L"].rotation_mode = 'XYZ'
        p_bones["FlightWing_L"].rotation_euler = (0, math.radians(10), math.radians(20))
        p_bones["FlightWing_R"].rotation_mode = 'XYZ'
        p_bones["FlightWing_R"].rotation_euler = (0, math.radians(-10), math.radians(-20))

    return arm_obj, obj, light_obj

# ---------------------------------------------------------------------------
# 3. ANT BUILDER
# ---------------------------------------------------------------------------

def build_ant(name_prefix, col, loc=(0,0,0), rot=(0,0,0),
              m_head=None, m_thorax=None, m_gaster=None, m_mandibles=None,
              m_eyes=None, m_catch=None):
    
    # Armature
    arm_data = bpy.data.armatures.new(f"{name_prefix}_ArmatureData")
    arm_obj = bpy.data.objects.new(f"{name_prefix}_Armature", arm_data)
    col.objects.link(arm_obj)
    arm_obj.location = loc
    arm_obj.rotation_euler = rot
    arm_obj.show_in_front = True

    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm_data.edit_bones

    b_root = eb.new("Thorax")
    b_root.head = Vector((0, -0.02, 0.015))
    b_root.tail = Vector((0, 0.03, 0.02))

    b_pet = eb.new("Petiole")
    b_pet.head = Vector((0, -0.02, 0.015))
    b_pet.tail = Vector((0, -0.045, 0.012))
    b_pet.parent = b_root

    b_gas = eb.new("Gaster")
    b_gas.head = Vector((0, -0.045, 0.012))
    b_gas.tail = Vector((0, -0.12, 0.005))
    b_gas.parent = b_pet

    b_head = eb.new("Head")
    b_head.head = Vector((0, 0.03, 0.02))
    b_head.tail = Vector((0, 0.075, 0.018))
    b_head.parent = b_root

    b_m_l = eb.new("Mandible_L")
    b_m_l.head = Vector((0.01, 0.075, 0.012))
    b_m_l.tail = Vector((0.006, 0.095, 0.010))
    b_m_l.parent = b_head

    b_m_r = eb.new("Mandible_R")
    b_m_r.head = Vector((-0.01, 0.075, 0.012))
    b_m_r.tail = Vector((-0.006, 0.095, 0.010))
    b_m_r.parent = b_head

    b_ant_l = eb.new("Antenna_L")
    b_ant_l.head = Vector((0.008, 0.065, 0.025))
    b_ant_l.tail = Vector((0.025, 0.095, 0.045))
    b_ant_l.parent = b_head

    b_ant_r = eb.new("Antenna_R")
    b_ant_r.head = Vector((-0.008, 0.065, 0.025))
    b_ant_r.tail = Vector((-0.025, 0.095, 0.045))
    b_ant_r.parent = b_head

    for side, s_sign in [("L", 1), ("R", -1)]:
        for leg_i, (y_pos, spread_ang) in enumerate([
            (0.022, 0.5),
            (0.005, 0.0),
            (-0.012, -0.6)
        ]):
            b_femur = eb.new(f"Leg_{leg_i+1}_Femur_{side}")
            b_femur.head = Vector((s_sign * 0.012, y_pos, 0.012))
            knee_x = s_sign * (0.035 + leg_i * 0.008)
            knee_y = y_pos + spread_ang * 0.025
            knee_z = 0.035
            b_femur.tail = Vector((knee_x, knee_y, knee_z))
            b_femur.parent = b_root

            b_tibia = eb.new(f"Leg_{leg_i+1}_Tibia_{side}")
            b_tibia.head = Vector((knee_x, knee_y, knee_z))
            foot_x = s_sign * (0.055 + leg_i * 0.012)
            foot_y = y_pos + spread_ang * 0.045
            foot_z = 0.000
            b_tibia.tail = Vector((foot_x, foot_y, foot_z))
            b_tibia.parent = b_femur

    bpy.ops.object.mode_set(mode='OBJECT')

    # Mesh
    mesh = bpy.data.meshes.new(f"{name_prefix}_Mesh")
    obj = bpy.data.objects.new(f"{name_prefix}", mesh)
    col.objects.link(obj)
    obj.location = (0, 0, 0)
    obj.rotation_euler = (0, 0, 0)

    bm = bmesh.new()
    for m in [m_head, m_thorax, m_gaster, m_mandibles, m_eyes, m_catch]:
        if m:
            obj.data.materials.append(m)

    vg_map = {
        "Thorax": [], "Petiole": [], "Gaster": [], "Head": [],
        "Mandible_L": [], "Mandible_R": [], "Antenna_L": [], "Antenna_R": []
    }
    for side in ["L", "R"]:
        for i in range(1, 4):
            vg_map[f"Leg_{i}_Femur_{side}"] = []
            vg_map[f"Leg_{i}_Tibia_{side}"] = []

    # Thorax
    t_rings = 4
    t_sec = 8
    t_verts = []
    for r in range(t_rings + 1):
        v = r / t_rings
        y = (v - 0.4) * 0.05
        rad_x = math.sin(v * math.pi) * 0.016 + 0.004
        rad_z = math.sin(v * math.pi) * 0.018 + 0.005
        ring = []
        for s in range(t_sec):
            ang = s * 2 * math.pi / t_sec
            x = math.cos(ang) * rad_x
            z = 0.015 + math.sin(ang) * rad_z
            vert = bm.verts.new(Vector((x, y, z)))
            ring.append(vert)
            vg_map["Thorax"].append(vert)
        t_verts.append(ring)

    for r in range(t_rings):
        for s in range(t_sec):
            s_next = (s + 1) % t_sec
            f = bm.faces.new([t_verts[r][s], t_verts[r+1][s], t_verts[r+1][s_next], t_verts[r][s_next]])
            f.material_index = 1

    # Petiole
    pet_verts = []
    for s in range(6):
        ang = s * 2 * math.pi / 6
        p1 = Vector((math.cos(ang) * 0.005, -0.025, 0.014 + math.sin(ang) * 0.005))
        p2 = Vector((math.cos(ang) * 0.007, -0.035, 0.016 + math.sin(ang) * 0.007))
        p3 = Vector((math.cos(ang) * 0.005, -0.045, 0.013 + math.sin(ang) * 0.005))
        v1 = bm.verts.new(p1)
        v2 = bm.verts.new(p2)
        v3 = bm.verts.new(p3)
        for v in [v1, v2, v3]:
            vg_map["Petiole"].append(v)
        pet_verts.append((v1, v2, v3))

    for s in range(6):
        s_next = (s + 1) % 6
        f1 = bm.faces.new([pet_verts[s][0], pet_verts[s_next][0], pet_verts[s_next][1], pet_verts[s][1]])
        f2 = bm.faces.new([pet_verts[s][1], pet_verts[s_next][1], pet_verts[s_next][2], pet_verts[s][2]])
        f1.material_index = 1
        f2.material_index = 1

    # Gaster
    g_rings = 5
    g_sec = 8
    g_verts = []
    for r in range(g_rings + 1):
        v = r / g_rings
        y = -0.045 - v * 0.08
        rad = math.sin(v * math.pi * 0.85 + 0.15) * 0.026 + 0.004
        ring = []
        for s in range(g_sec):
            ang = s * 2 * math.pi / g_sec
            x = math.cos(ang) * rad * 0.95
            z = 0.012 + math.sin(ang) * rad - v * 0.008
            vert = bm.verts.new(Vector((x, y, z)))
            ring.append(vert)
            vg_map["Gaster"].append(vert)
        g_verts.append(ring)

    for r in range(g_rings):
        for s in range(g_sec):
            s_next = (s + 1) % g_sec
            f = bm.faces.new([g_verts[r][s], g_verts[r+1][s], g_verts[r+1][s_next], g_verts[r][s_next]])
            f.material_index = 2

    tip_g = bm.verts.new(Vector((0, -0.128, 0.003)))
    vg_map["Gaster"].append(tip_g)
    for s in range(g_sec):
        s_next = (s + 1) % g_sec
        f = bm.faces.new([g_verts[g_rings][s], tip_g, g_verts[g_rings][s_next]])
        f.material_index = 2

    # Head
    h_rings = 4
    h_sec = 8
    h_verts = []
    for r in range(h_rings + 1):
        v = r / h_rings
        theta = v * math.pi
        rad = math.sin(theta) * 0.020
        y = 0.055 + math.cos(theta) * 0.018
        ring = []
        for s in range(h_sec):
            ang = s * 2 * math.pi / h_sec
            x = math.cos(ang) * rad * 1.1
            z = 0.018 + math.sin(ang) * rad * 0.95
            vert = bm.verts.new(Vector((x, y, z)))
            ring.append(vert)
            vg_map["Head"].append(vert)
        h_verts.append(ring)

    for r in range(h_rings):
        for s in range(h_sec):
            s_next = (s + 1) % h_sec
            f = bm.faces.new([h_verts[r][s], h_verts[r+1][s], h_verts[r+1][s_next], h_verts[r][s_next]])
            f.material_index = 0

    h_front = bm.verts.new(Vector((0, 0.074, 0.018)))
    vg_map["Head"].append(h_front)
    for s in range(h_sec):
        s_next = (s + 1) % h_sec
        f = bm.faces.new([h_verts[0][s], h_verts[0][s_next], h_front])
        f.material_index = 0

    for side, s_sign in [("L", 1), ("R", -1)]:
        eye_c = Vector((s_sign * 0.018, 0.056, 0.024))
        eye_r = 0.007
        e_verts = []
        for er in range(2):
            ev = (er + 1) / 2.0
            erad = math.sin(ev * math.pi * 0.5) * eye_r
            ey = eye_c.y + math.cos(ev * math.pi * 0.5) * eye_r * 0.5
            ring = []
            for es in range(6):
                ang = es * 2 * math.pi / 6
                ex = eye_c.x + s_sign * math.cos(ang) * erad * 0.8
                ez = eye_c.z + math.sin(ang) * erad
                v = bm.verts.new(Vector((ex, ey, ez)))
                ring.append(v)
                vg_map["Head"].append(v)
            e_verts.append(ring)
        for es in range(6):
            es_next = (es + 1) % 6
            f = bm.faces.new([e_verts[0][es], e_verts[1][es], e_verts[1][es_next], e_verts[0][es_next]])
            f.material_index = 4

        p_pupil = bm.verts.new(Vector((eye_c.x + s_sign * 0.003, eye_c.y + 0.005, eye_c.z + 0.002)))
        vg_map["Head"].append(p_pupil)
        for es in range(6):
            es_next = (es + 1) % 6
            f = bm.faces.new([e_verts[0][es], p_pupil, e_verts[0][es_next]])
            f.material_index = 5

        # Mandibles
        vg_m = f"Mandible_{side}"
        m_pts = [
            Vector((s_sign * 0.010, 0.072, 0.012)),
            Vector((s_sign * 0.014, 0.082, 0.011)),
            Vector((s_sign * 0.005, 0.092, 0.010)),
            Vector((s_sign * 0.001, 0.090, 0.010))
        ]
        m_v = [bm.verts.new(p) for p in m_pts]
        for mv in m_v:
            vg_map[vg_m].append(mv)
        f_m = bm.faces.new(m_v if s_sign == 1 else m_v[::-1])
        f_m.material_index = 3

        # Antennae
        vg_ant = f"Antenna_{side}"
        ant_pts = [
            Vector((s_sign * 0.008, 0.065, 0.024)),
            Vector((s_sign * 0.020, 0.080, 0.038)),
            Vector((s_sign * 0.030, 0.098, 0.046)),
            Vector((s_sign * 0.040, 0.112, 0.050))
        ]
        prev_ring = None
        for i, pt in enumerate(ant_pts):
            w = 0.0018 if i < 3 else 0.0035
            r_v = [
                bm.verts.new(pt + Vector((-w*0.5, 0, -w*0.5))),
                bm.verts.new(pt + Vector((w*0.5, 0, -w*0.5))),
                bm.verts.new(pt + Vector((w*0.5, 0, w*0.5))),
                bm.verts.new(pt + Vector((-w*0.5, 0, w*0.5)))
            ]
            for rv in r_v:
                vg_map[vg_ant].append(rv)
            if prev_ring:
                for q in range(4):
                    q_next = (q + 1) % 4
                    f = bm.faces.new([prev_ring[q], r_v[q], r_v[q_next], prev_ring[q_next]])
                    f.material_index = 0
            prev_ring = r_v

    # 6 Legs
    for side, s_sign in [("L", 1), ("R", -1)]:
        for leg_i, (y_pos, spread_ang) in enumerate([
            (0.022, 0.5),
            (0.005, 0.0),
            (-0.012, -0.6)
        ]):
            vg_f = f"Leg_{leg_i+1}_Femur_{side}"
            vg_t = f"Leg_{leg_i+1}_Tibia_{side}"

            p_base = Vector((s_sign * 0.012, y_pos, 0.012))
            knee_x = s_sign * (0.035 + leg_i * 0.008)
            knee_y = y_pos + spread_ang * 0.025
            knee_z = 0.035
            p_knee = Vector((knee_x, knee_y, knee_z))

            foot_x = s_sign * (0.055 + leg_i * 0.012)
            foot_y = y_pos + spread_ang * 0.045
            foot_z = 0.000
            p_foot = Vector((foot_x, foot_y, foot_z))

            w = 0.0022
            f_v1 = [bm.verts.new(p_base + Vector((0, -w, -w))), bm.verts.new(p_base + Vector((0, w, -w))),
                    bm.verts.new(p_base + Vector((0, w, w))), bm.verts.new(p_base + Vector((0, -w, w)))]
            f_v2 = [bm.verts.new(p_knee + Vector((0, -w, -w))), bm.verts.new(p_knee + Vector((0, w, -w))),
                    bm.verts.new(p_knee + Vector((0, w, w))), bm.verts.new(p_knee + Vector((0, -w, w)))]
            for v in f_v1 + f_v2:
                vg_map[vg_f].append(v)
            for q in range(4):
                q_next = (q + 1) % 4
                f = bm.faces.new([f_v1[q], f_v2[q], f_v2[q_next], f_v1[q_next]])
                f.material_index = 1

            t_v2 = [bm.verts.new(p_foot + Vector((0, -w*0.7, -w*0.7))), bm.verts.new(p_foot + Vector((0, w*0.7, -w*0.7))),
                    bm.verts.new(p_foot + Vector((0, w*0.7, w*0.7))), bm.verts.new(p_foot + Vector((0, -w*0.7, w*0.7)))]
            for v in f_v2 + t_v2:
                vg_map[vg_t].append(v)
            for q in range(4):
                q_next = (q + 1) % 4
                f = bm.faces.new([f_v2[q], t_v2[q], t_v2[q_next], f_v2[q_next]])
                f.material_index = 1

    # Collect indices BEFORE bm.free()!
    bm.verts.ensure_lookup_table()
    vg_indices = {
        grp_name: [v.index for v in v_list if v.is_valid]
        for grp_name, v_list in vg_map.items()
    }

    bm.to_mesh(mesh)
    bm.free()

    for p in mesh.polygons:
        p.use_smooth = True

    for grp_name, idx_list in vg_indices.items():
        if idx_list:
            vg = obj.vertex_groups.new(name=grp_name)
            vg.add(idx_list, 1.0, 'REPLACE')

    obj.parent = arm_obj
    mod = obj.modifiers.new(name="Armature", type='ARMATURE')
    mod.object = arm_obj

    return arm_obj, obj

# ---------------------------------------------------------------------------
# 4. SPIDER BUILDER (LUCAS STYLE)
# ---------------------------------------------------------------------------

def build_spider(name_prefix, col, loc=(0,0,0), rot=(0,0,0),
                 m_body=None, m_pattern=None, m_accent=None,
                 m_eyes=None, m_catch=None):
    
    # Armature
    arm_data = bpy.data.armatures.new(f"{name_prefix}_ArmatureData")
    arm_obj = bpy.data.objects.new(f"{name_prefix}_Armature", arm_data)
    col.objects.link(arm_obj)
    arm_obj.location = loc
    arm_obj.rotation_euler = rot
    arm_obj.show_in_front = True

    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm_data.edit_bones

    b_root = eb.new("Cephalothorax")
    b_root.head = Vector((0, -0.015, 0.018))
    b_root.tail = Vector((0, 0.035, 0.022))

    b_ab = eb.new("Abdomen")
    b_ab.head = Vector((0, -0.015, 0.018))
    b_ab.tail = Vector((0, -0.085, 0.028))
    b_ab.parent = b_root

    b_palp_l = eb.new("Palp_L")
    b_palp_l.head = Vector((0.012, 0.038, 0.012))
    b_palp_l.tail = Vector((0.008, 0.065, 0.008))
    b_palp_l.parent = b_root

    b_palp_r = eb.new("Palp_R")
    b_palp_r.head = Vector((-0.012, 0.038, 0.012))
    b_palp_r.tail = Vector((-0.008, 0.065, 0.008))
    b_palp_r.parent = b_root

    leg_spreads = [
        (0.025, 0.7, 0.045),
        (0.010, 0.25, 0.048),
        (-0.005, -0.25, 0.048),
        (-0.020, -0.7, 0.052),
    ]

    for side, s_sign in [("L", 1), ("R", -1)]:
        for leg_i, (y_pos, spread_ang, leg_len) in enumerate(leg_spreads):
            b_femur = eb.new(f"Leg_{leg_i+1}_Femur_{side}")
            b_femur.head = Vector((s_sign * 0.018, y_pos, 0.015))
            knee_x = s_sign * (0.038 + leg_i * 0.004)
            knee_y = y_pos + spread_ang * 0.032
            knee_z = 0.038
            b_femur.tail = Vector((knee_x, knee_y, knee_z))
            b_femur.parent = b_root

            b_tibia = eb.new(f"Leg_{leg_i+1}_Tibia_{side}")
            b_tibia.head = Vector((knee_x, knee_y, knee_z))
            foot_x = s_sign * (0.062 + leg_i * 0.006)
            foot_y = y_pos + spread_ang * 0.055
            foot_z = 0.000
            b_tibia.tail = Vector((foot_x, foot_y, foot_z))
            b_tibia.parent = b_femur

    bpy.ops.object.mode_set(mode='OBJECT')

    # Mesh
    mesh = bpy.data.meshes.new(f"{name_prefix}_Mesh")
    obj = bpy.data.objects.new(f"{name_prefix}", mesh)
    col.objects.link(obj)
    obj.location = (0, 0, 0)
    obj.rotation_euler = (0, 0, 0)

    bm = bmesh.new()
    for m in [m_body, m_pattern, m_accent, m_eyes, m_catch]:
        if m:
            obj.data.materials.append(m)

    vg_map = {
        "Cephalothorax": [], "Abdomen": [], "Palp_L": [], "Palp_R": []
    }
    for side in ["L", "R"]:
        for i in range(1, 5):
            vg_map[f"Leg_{i}_Femur_{side}"] = []
            vg_map[f"Leg_{i}_Tibia_{side}"] = []

    # Cephalothorax
    c_rings = 4
    c_sec = 8
    c_verts = []
    for r in range(c_rings + 1):
        v = r / c_rings
        y = (v - 0.4) * 0.055
        rad_x = math.sin(v * math.pi) * 0.024 + 0.005
        rad_z = math.sin(v * math.pi) * 0.020 + 0.004
        ring = []
        for s in range(c_sec):
            ang = s * 2 * math.pi / c_sec
            x = math.cos(ang) * rad_x * 1.15
            z = 0.016 + math.sin(ang) * rad_z
            vert = bm.verts.new(Vector((x, y, z)))
            ring.append(vert)
            vg_map["Cephalothorax"].append(vert)
        c_verts.append(ring)

    for r in range(c_rings):
        for s in range(c_sec):
            s_next = (s + 1) % c_sec
            f = bm.faces.new([c_verts[r][s], c_verts[r+1][s], c_verts[r+1][s_next], c_verts[r][s_next]])
            f.material_index = 0

    # Abdomen
    ab_rings = 5
    ab_sec = 8
    ab_verts = []
    for r in range(ab_rings + 1):
        v = r / ab_rings
        y = -0.015 - v * 0.075
        rad = math.sin(v * math.pi) * 0.034 + (1.0 - v) * 0.008
        z_offset = 0.020 + math.sin(v * math.pi) * 0.008
        ring = []
        for s in range(ab_sec):
            ang = s * 2 * math.pi / ab_sec
            x = math.cos(ang) * rad * 1.05
            z = z_offset + math.sin(ang) * rad * 0.95
            vert = bm.verts.new(Vector((x, y, z)))
            ring.append(vert)
            vg_map["Abdomen"].append(vert)
        ab_verts.append(ring)

    for r in range(ab_rings):
        for s in range(ab_sec):
            s_next = (s + 1) % ab_sec
            f = bm.faces.new([ab_verts[r][s], ab_verts[r+1][s], ab_verts[r+1][s_next], ab_verts[r][s_next]])
            if (s in [1, 2, 3]) and (r in [1, 2, 3]):
                f.material_index = 1
            else:
                f.material_index = 0

    tip_ab = bm.verts.new(Vector((0, -0.092, 0.020)))
    vg_map["Abdomen"].append(tip_ab)
    for s in range(ab_sec):
        s_next = (s + 1) % ab_sec
        f = bm.faces.new([ab_verts[ab_rings][s], tip_ab, ab_verts[ab_rings][s_next]])
        f.material_index = 0

    # Big Eyes
    for side, s_sign in [("L", 1), ("R", -1)]:
        eye_c = Vector((s_sign * 0.008, 0.038, 0.024))
        eye_r = 0.0095
        e_verts = []
        for er in range(2):
            ev = (er + 1) / 2.0
            erad = math.sin(ev * math.pi * 0.5) * eye_r
            ey = eye_c.y + math.cos(ev * math.pi * 0.5) * eye_r * 0.6
            ring = []
            for es in range(6):
                ang = es * 2 * math.pi / 6
                ex = eye_c.x + s_sign * math.cos(ang) * erad * 0.85
                ez = eye_c.z + math.sin(ang) * erad
                v = bm.verts.new(Vector((ex, ey, ez)))
                ring.append(v)
                vg_map["Cephalothorax"].append(v)
            e_verts.append(ring)
        for es in range(6):
            es_next = (es + 1) % 6
            f = bm.faces.new([e_verts[0][es], e_verts[1][es], e_verts[1][es_next], e_verts[0][es_next]])
            f.material_index = 3

        p_catch = bm.verts.new(Vector((eye_c.x + s_sign * 0.003, eye_c.y + 0.007, eye_c.z + 0.003)))
        vg_map["Cephalothorax"].append(p_catch)
        for es in range(6):
            es_next = (es + 1) % 6
            f = bm.faces.new([e_verts[0][es], p_catch, e_verts[0][es_next]])
            f.material_index = 4

        sec_c = Vector((s_sign * 0.018, 0.034, 0.026))
        sec_r = 0.0055
        s_v = []
        for es in range(5):
            ang = es * 2 * math.pi / 5
            v = bm.verts.new(Vector((sec_c.x + math.cos(ang) * sec_r * 0.8,
                                    sec_c.y + 0.004,
                                    sec_c.z + math.sin(ang) * sec_r)))
            s_v.append(v)
            vg_map["Cephalothorax"].append(v)
        s_pupil = bm.verts.new(sec_c + Vector((s_sign * 0.002, 0.006, 0.001)))
        vg_map["Cephalothorax"].append(s_pupil)
        for es in range(5):
            es_next = (es + 1) % 5
            f = bm.faces.new([s_v[es], s_pupil, s_v[es_next]])
            f.material_index = 3

    # Pedipalps
    for side, s_sign in [("L", 1), ("R", -1)]:
        vg_p = f"Palp_{side}"
        pts = [
            Vector((s_sign * 0.010, 0.038, 0.012)),
            Vector((s_sign * 0.014, 0.052, 0.014)),
            Vector((s_sign * 0.008, 0.065, 0.010)),
            Vector((s_sign * 0.004, 0.068, 0.008))
        ]
        prev_r = None
        for i, pt in enumerate(pts):
            w = 0.003 if i < 2 else 0.005
            r_v = [
                bm.verts.new(pt + Vector((-w*0.5, 0, -w*0.5))),
                bm.verts.new(pt + Vector((w*0.5, 0, -w*0.5))),
                bm.verts.new(pt + Vector((w*0.5, 0, w*0.5))),
                bm.verts.new(pt + Vector((-w*0.5, 0, w*0.5)))
            ]
            for rv in r_v:
                vg_map[vg_p].append(rv)
            if prev_r:
                mat_i = 2 if i >= 2 else 0
                for q in range(4):
                    q_next = (q + 1) % 4
                    f = bm.faces.new([prev_r[q], r_v[q], r_v[q_next], prev_r[q_next]])
                    f.material_index = mat_i
            prev_r = r_v

    # 8 Legs
    for side, s_sign in [("L", 1), ("R", -1)]:
        for leg_i, (y_pos, spread_ang, leg_len) in enumerate(leg_spreads):
            vg_f = f"Leg_{leg_i+1}_Femur_{side}"
            vg_t = f"Leg_{leg_i+1}_Tibia_{side}"

            p_base = Vector((s_sign * 0.018, y_pos, 0.015))
            knee_x = s_sign * (0.038 + leg_i * 0.004)
            knee_y = y_pos + spread_ang * 0.032
            knee_z = 0.038
            p_knee = Vector((knee_x, knee_y, knee_z))

            foot_x = s_sign * (0.062 + leg_i * 0.006)
            foot_y = y_pos + spread_ang * 0.055
            foot_z = 0.000
            p_foot = Vector((foot_x, foot_y, foot_z))

            w = 0.0028
            f_v1 = [bm.verts.new(p_base + Vector((0, -w, -w))), bm.verts.new(p_base + Vector((0, w, -w))),
                    bm.verts.new(p_base + Vector((0, w, w))), bm.verts.new(p_base + Vector((0, -w, w)))]
            f_v2 = [bm.verts.new(p_knee + Vector((0, -w, -w))), bm.verts.new(p_knee + Vector((0, w, -w))),
                    bm.verts.new(p_knee + Vector((0, w, w))), bm.verts.new(p_knee + Vector((0, -w, w)))]
            for v in f_v1 + f_v2:
                vg_map[vg_f].append(v)
            for q in range(4):
                q_next = (q + 1) % 4
                f = bm.faces.new([f_v1[q], f_v2[q], f_v2[q_next], f_v1[q_next]])
                f.material_index = 0

            t_v2 = [bm.verts.new(p_foot + Vector((0, -w*0.7, -w*0.7))), bm.verts.new(p_foot + Vector((0, w*0.7, -w*0.7))),
                    bm.verts.new(p_foot + Vector((0, w*0.7, w*0.7))), bm.verts.new(p_foot + Vector((0, -w*0.7, w*0.7)))]
            for v in f_v2 + t_v2:
                vg_map[vg_t].append(v)
            for q in range(4):
                q_next = (q + 1) % 4
                f = bm.faces.new([f_v2[q], t_v2[q], t_v2[q_next], f_v2[q_next]])
                f.material_index = 0

    # Collect indices BEFORE bm.free()!
    bm.verts.ensure_lookup_table()
    vg_indices = {
        grp_name: [v.index for v in v_list if v.is_valid]
        for grp_name, v_list in vg_map.items()
    }

    bm.to_mesh(mesh)
    bm.free()

    for p in mesh.polygons:
        p.use_smooth = True

    for grp_name, idx_list in vg_indices.items():
        if idx_list:
            vg = obj.vertex_groups.new(name=grp_name)
            vg.add(idx_list, 1.0, 'REPLACE')

    obj.parent = arm_obj
    mod = obj.modifiers.new(name="Armature", type='ARMATURE')
    mod.object = arm_obj

    p_bones = arm_obj.pose.bones
    if "Palp_L" in p_bones:
        p_bones["Palp_L"].rotation_mode = 'XYZ'
        p_bones["Palp_L"].rotation_euler = (math.radians(-15), math.radians(10), 0)
        p_bones["Palp_R"].rotation_mode = 'XYZ'
        p_bones["Palp_R"].rotation_euler = (math.radians(-15), math.radians(-10), 0)

    return arm_obj, obj

# ---------------------------------------------------------------------------
# 5. STUDIO SHOWCASE SETUP
# ---------------------------------------------------------------------------

def setup_studio_showcase():
    col_studio = get_or_create_collection("99_Showcase_Studio")
    clean_collection(col_studio)

    mesh_floor = bpy.data.meshes.new("Showcase_Floor_Mesh")
    obj_floor = bpy.data.objects.new("Showcase_Floor", mesh_floor)
    col_studio.objects.link(obj_floor)

    bm = bmesh.new()
    bmesh.ops.create_circle(bm, cap_ends=True, radius=1.6, segments=32)
    bm.to_mesh(mesh_floor)
    bm.free()

    mat_floor = create_stylized_material("Mat_Showcase_Floor", 
        (0.14, 0.18, 0.12, 1.0), roughness=0.85, specular=0.2)
    obj_floor.data.materials.append(mat_floor)
    obj_floor.location = (0, 0, -0.002)

    # Key Light
    key_data = bpy.data.lights.new("Studio_Key", type='SUN')
    key_data.energy = 3.5
    key_data.color = (1.0, 0.95, 0.88)
    key_obj = bpy.data.objects.new("Studio_Key", key_data)
    key_obj.rotation_euler = (math.radians(48), math.radians(18), math.radians(-42))
    col_studio.objects.link(key_obj)

    # Fill Light
    fill_data = bpy.data.lights.new("Studio_Fill", type='SUN')
    fill_data.energy = 1.6
    fill_data.color = (0.75, 0.85, 1.0)
    fill_obj = bpy.data.objects.new("Studio_Fill", fill_data)
    fill_obj.rotation_euler = (math.radians(55), math.radians(-30), math.radians(130))
    col_studio.objects.link(fill_obj)

    # Rim Light
    rim_data = bpy.data.lights.new("Studio_Rim", type='SUN')
    rim_data.energy = 2.2
    rim_data.color = (1.0, 0.92, 0.75)
    rim_obj = bpy.data.objects.new("Studio_Rim", rim_data)
    rim_obj.rotation_euler = (math.radians(-35), math.radians(40), math.radians(-160))
    col_studio.objects.link(rim_obj)

    # Camera
    cam_data = bpy.data.cameras.new("Showcase_Camera")
    cam_data.lens = 38
    cam_obj = bpy.data.objects.new("Showcase_Camera", cam_data)
    cam_obj.location = (0.0, -1.20, 0.82)
    cam_obj.rotation_euler = (math.radians(60), 0, 0)
    col_studio.objects.link(cam_obj)
    bpy.context.scene.camera = cam_obj

    scene = bpy.context.scene
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.film_transparent = False

    return cam_obj

# ---------------------------------------------------------------------------
# MAIN BUILDER FUNCTION
# ---------------------------------------------------------------------------

def build_all_insects():
    mats = init_materials()

    col_bf = get_or_create_collection("01_Papillons")
    col_ff = get_or_create_collection("02_Lucioles")
    col_ant = get_or_create_collection("03_Fourmis")
    col_spd = get_or_create_collection("04_Araignees")

    clean_collection(col_bf)
    clean_collection(col_ff)
    clean_collection(col_ant)
    clean_collection(col_spd)

    created_manifest = {}

    # 1. BUTTERFLIES (Elevated back row, tilted forward to reveal wings)
    bf_configs = [
        ("Papillon_Morpho", (-0.40, 0.16, 0.22), (math.radians(35), 0, math.radians(18)),
         mats['morpho_wing'], mats['morpho_border'], mats['morpho_spots']),
        ("Papillon_Monarque", (0.00, 0.19, 0.25), (math.radians(35), 0, 0),
         mats['monarque_wing'], mats['monarque_border'], mats['monarque_spots']),
        ("Papillon_Emeraude", (0.40, 0.16, 0.22), (math.radians(35), 0, math.radians(-18)),
         mats['emeraude_wing'], mats['emeraude_border'], mats['emeraude_spots']),
    ]
    created_manifest["butterflies"] = []
    for name, loc, rot, mw, mb, ms in bf_configs:
        arm, mesh_obj = build_butterfly(name, col_bf, loc=loc, rot=rot,
                                        m_wing=mw, m_border=mb, m_spots=ms,
                                        m_body=mats['chitin_dark'], 
                                        m_eyes=mats['eyes_glossy'], 
                                        m_catch=mats['eyes_catchlight'])
        created_manifest["butterflies"].append(name)

    # 2. FIREFLIES (Mid row hovering, tilted forward to reveal open elytra & glowing lantern)
    ff_configs = [
        ("Luciole_Solaire", (-0.20, -0.02, 0.11), (math.radians(25), 0, math.radians(15)),
         mats['firefly_body_solar'], mats['firefly_elytra_solar'],
         mats['firefly_lantern_solar'], mats['firefly_underwing'], mats['eyes_glossy'], mats['eyes_catchlight'],
         (1.0, 0.95, 0.35), 2.2),
        ("Luciole_Celeste", (0.20, -0.02, 0.11), (math.radians(25), 0, math.radians(-15)),
         mats['firefly_body_celestial'], mats['firefly_elytra_celestial'],
         mats['firefly_lantern_celestial'], mats['firefly_underwing'], mats['eyes_glossy'], mats['eyes_catchlight'],
         (0.35, 0.85, 1.0), 2.2),
    ]
    created_manifest["fireflies"] = []
    for name, loc, rot, mb, mel, mlan, muw, me, mc, lcol, lpow in ff_configs:
        arm, mesh_obj, light_obj = build_firefly(name, col_ff, loc=loc, rot=rot,
                                                 m_body=mb, m_elytra=mel, m_lantern=mlan, m_underwing=muw,
                                                 m_eyes=me, m_catch=mc, light_color=lcol, light_energy=lpow)
        created_manifest["fireflies"].append(name)

    # 3. ANTS (Ground front row left)
    ant_configs = [
        ("Fourmi_Rousse", (-0.36, -0.22, 0.0), (0, 0, math.radians(25)),
         mats['ant_red_head'], mats['ant_red_body'],
         mats['ant_red_gaster'], mats['ant_mandibles'], mats['eyes_glossy'], mats['eyes_catchlight']),
        ("Fourmi_Noire", (-0.12, -0.25, 0.0), (0, 0, math.radians(15)),
         mats['ant_black_chitin'], mats['ant_black_chitin'],
         mats['ant_black_gaster'], mats['ant_mandibles'], mats['eyes_glossy'], mats['eyes_catchlight']),
    ]
    created_manifest["ants"] = []
    for name, loc, rot, mh, mt, mg, mm, me, mc in ant_configs:
        arm, mesh_obj = build_ant(name, col_ant, loc=loc, rot=rot,
                                  m_head=mh, m_thorax=mt, m_gaster=mg, m_mandibles=mm,
                                  m_eyes=me, m_catch=mc)
        created_manifest["ants"].append(name)

    # 4. SPIDERS (Ground front row right)
    spider_configs = [
        ("Araignee_Mousse", (0.12, -0.25, 0.0), (0, 0, math.radians(-15)),
         mats['spider_bark_body'], mats['spider_moss_pattern'],
         mats['spider_belly_cream'], mats['eyes_glossy'], mats['eyes_catchlight']),
        ("Araignee_Bijou", (0.36, -0.22, 0.0), (0, 0, math.radians(-25)),
         mats['spider_jewel_body'], mats['spider_jewel_accent'],
         mats['spider_jewel_gold'], mats['eyes_glossy'], mats['eyes_catchlight']),
    ]
    created_manifest["spiders"] = []
    for name, loc, rot, mb, mp, ma, me, mc in spider_configs:
        arm, mesh_obj = build_spider(name, col_spd, loc=loc, rot=rot,
                                     m_body=mb, m_pattern=mp, m_accent=ma,
                                     m_eyes=me, m_catch=mc)
        created_manifest["spiders"].append(name)

    cam = setup_studio_showcase()

    return created_manifest

if __name__ == "__main__":
    result_manifest = build_all_insects()
    print("Build complete:", result_manifest)
