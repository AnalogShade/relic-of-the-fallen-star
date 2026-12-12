"""
Générateur procédural d'assets 3D pour la Forêt Maléfique (Relic of the Fallen Star).
Version 4.0 - Finition d'orfèvre Low-Poly & Ambiance Macabre :
- 15 modèles de décors et végétation low-poly au style très soigné
- Arbres morts aux ramures en serres avec nœuds, creux et contreforts racinaires
- Sapins squelettiques avec éventails d'épines roussies et cimes brisées
- Souches évidées à pointes d'échardes et tronc couché sinueux fracturé
- Tas et litières de feuilles mortes denses avec 100+ feuilles 3D recourbées
- Monolithes et plateaux de roche corrompue ciselée aux arêtes vives et veines violettes
- Sous-bois de ronces acérées
- Matériaux PBR propres, atlas sans moiré, couleurs de sommets et éclairage de studio
"""

import bpy
import bmesh
import math
import random
import os
import numpy as np
from mathutils import Vector, Matrix, Euler, Quaternion

# ==============================================================================
# CONFIGURATION
# ==============================================================================
SEED = 15092026
random.seed(SEED)
np.random.seed(SEED)

COLLECTION_NAME = "FORET_MALEFIQUE"
TEX_SIZE = 1024

PALETTE_BANDS = {
    "bark_dark":      (0.85, 1.00),
    "bark_ash":       (0.70, 0.85),
    "wood_heart":     (0.55, 0.70),
    "rock_corrupt":   (0.40, 0.55),
    "leaves_rust":    (0.25, 0.40),
    "leaves_decay":   (0.12, 0.25),
    "needles_dead":   (0.00, 0.12),
}

COLORS = {
    "bark_dark":      (0.12, 0.08, 0.07),
    "bark_ash":       (0.20, 0.19, 0.20),
    "wood_heart":     (0.46, 0.38, 0.26),
    "rock_corrupt":   (0.15, 0.14, 0.20),
    "rock_vein":      (0.52, 0.16, 0.50),
    "leaves_rust":    (0.48, 0.19, 0.07),
    "leaves_decay":   (0.25, 0.13, 0.22),
    "needles_dead":   (0.38, 0.17, 0.07),
    "bramble":        (0.11, 0.09, 0.09),
}


# ==============================================================================
# TEXTURE ATLAS
# ==============================================================================
def generate_palette_texture(save_dir):
    tex_path = os.path.join(save_dir, "texture_foret_malefique.png")
    arr = np.ones((TEX_SIZE, TEX_SIZE, 4), dtype=np.float32)
    y, x = np.mgrid[0:TEX_SIZE, 0:TEX_SIZE]
    u = x / float(TEX_SIZE)
    
    # 1. Écorce sombre charbon (870 à 1024)
    y_min, y_max = int(0.85 * TEX_SIZE), TEX_SIZE
    h = y_max - y_min
    v_norm = (y[y_min:y_max, :] - y_min) / float(h)
    grain = 0.94 + 0.12 * np.random.uniform(0.9, 1.1, (h, TEX_SIZE))
    arr[y_min:y_max, :, 0] = np.clip((0.11 + 0.06 * v_norm) * grain, 0.05, 0.35)
    arr[y_min:y_max, :, 1] = np.clip((0.08 + 0.04 * v_norm) * grain, 0.04, 0.28)
    arr[y_min:y_max, :, 2] = np.clip((0.07 + 0.03 * v_norm) * grain, 0.03, 0.25)
    
    # 2. Écorce cendrée (716 à 870)
    y_min, y_max = int(0.70 * TEX_SIZE), int(0.85 * TEX_SIZE)
    h = y_max - y_min
    v_norm = (y[y_min:y_max, :] - y_min) / float(h)
    arr[y_min:y_max, :, 0] = np.clip(0.17 + 0.09 * v_norm, 0.1, 0.4)
    arr[y_min:y_max, :, 1] = np.clip(0.16 + 0.08 * v_norm, 0.1, 0.4)
    arr[y_min:y_max, :, 2] = np.clip(0.18 + 0.10 * v_norm, 0.1, 0.45)
    
    # 3. Cœur de bois mort (563 à 716)
    y_min, y_max = int(0.55 * TEX_SIZE), int(0.70 * TEX_SIZE)
    h = y_max - y_min
    v_norm = (y[y_min:y_max, :] - y_min) / float(h)
    arr[y_min:y_max, :, 0] = np.clip(0.38 + 0.16 * v_norm, 0.2, 0.6)
    arr[y_min:y_max, :, 1] = np.clip(0.30 + 0.14 * v_norm, 0.15, 0.55)
    arr[y_min:y_max, :, 2] = np.clip(0.20 + 0.09 * v_norm, 0.10, 0.45)
    
    # 4. Roche corrompue & veines magiques (409 à 563)
    y_min, y_max = int(0.40 * TEX_SIZE), int(0.55 * TEX_SIZE)
    h = y_max - y_min
    v_norm = (y[y_min:y_max, :] - y_min) / float(h)
    rock_noise = np.random.uniform(-0.02, 0.02, (h, TEX_SIZE))
    vein_weight = np.clip((u[y_min:y_max, :] - 0.42) * 2.8, 0.0, 1.0)
    arr[y_min:y_max, :, 0] = np.clip((0.14 + 0.05 * v_norm) * (1.0 - vein_weight) + 0.48 * vein_weight + rock_noise, 0.05, 0.65)
    arr[y_min:y_max, :, 1] = np.clip((0.13 + 0.04 * v_norm) * (1.0 - vein_weight) + 0.14 * vein_weight + rock_noise, 0.05, 0.45)
    arr[y_min:y_max, :, 2] = np.clip((0.19 + 0.07 * v_norm) * (1.0 - vein_weight) + 0.46 * vein_weight + rock_noise, 0.08, 0.65)
    
    # 5. Feuilles rouille (256 à 409)
    y_min, y_max = int(0.25 * TEX_SIZE), int(0.40 * TEX_SIZE)
    h = y_max - y_min
    v_norm = (y[y_min:y_max, :] - y_min) / float(h)
    arr[y_min:y_max, :, 0] = np.clip(0.40 + 0.18 * v_norm, 0.2, 0.7)
    arr[y_min:y_max, :, 1] = np.clip(0.16 + 0.09 * v_norm, 0.08, 0.4)
    arr[y_min:y_max, :, 2] = np.clip(0.06 + 0.04 * v_norm, 0.02, 0.2)
    
    # 6. Feuilles décomposées pourpres (122 à 256)
    y_min, y_max = int(0.12 * TEX_SIZE), int(0.25 * TEX_SIZE)
    h = y_max - y_min
    v_norm = (y[y_min:y_max, :] - y_min) / float(h)
    arr[y_min:y_max, :, 0] = np.clip(0.25 + 0.10 * v_norm, 0.1, 0.45)
    arr[y_min:y_max, :, 1] = np.clip(0.12 + 0.05 * v_norm, 0.05, 0.25)
    arr[y_min:y_max, :, 2] = np.clip(0.21 + 0.11 * v_norm, 0.08, 0.45)
    
    # 7. Épines conifère (0 à 122)
    y_min, y_max = 0, int(0.12 * TEX_SIZE)
    h = y_max - y_min
    v_norm = y[y_min:y_max, :] / float(h)
    arr[y_min:y_max, :, 0] = np.clip(0.32 + 0.12 * v_norm, 0.15, 0.5)
    arr[y_min:y_max, :, 1] = np.clip(0.16 + 0.05 * v_norm, 0.08, 0.3)
    arr[y_min:y_max, :, 2] = np.clip(0.07 + 0.03 * v_norm, 0.03, 0.18)
    
    img = bpy.data.images.get("texture_foret_malefique")
    if not img:
        img = bpy.data.images.new("texture_foret_malefique", width=TEX_SIZE, height=TEX_SIZE)
    img.pixels.foreach_set(arr.flatten())
    img.filepath_raw = tex_path
    img.file_format = 'PNG'
    img.save()
    return img


# ==============================================================================
# MATÉRIAUX
# ==============================================================================
def create_materials(atlas_img):
    materials = {}
    configs = [
        ("M_Foret_Malefique_Ecorce",    COLORS["bark_dark"],    0.92),
        ("M_Foret_Malefique_EcorceAsh", COLORS["bark_ash"],     0.88),
        ("M_Foret_Malefique_BoisCoeur", COLORS["wood_heart"],   0.84),
        ("M_Foret_Malefique_Roche",     COLORS["rock_corrupt"], 0.72),
        ("M_Foret_Malefique_Feuilles",  COLORS["leaves_rust"],  0.90),
        ("M_Foret_Malefique_Epines",    COLORS["needles_dead"], 0.92),
        ("M_Foret_Malefique_Ronces",    COLORS["bramble"],      0.90),
    ]
    for name, col, rough in configs:
        mat = bpy.data.materials.get(name)
        if not mat:
            mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        nodes = mat.node_tree.nodes
        links = mat.node_tree.links
        nodes.clear()
        
        out_node = nodes.new(type='ShaderNodeOutputMaterial')
        out_node.location = (400, 0)
        bsdf = nodes.new(type='ShaderNodeBsdfPrincipled')
        bsdf.location = (100, 0)
        bsdf.inputs['Base Color'].default_value = (*col, 1.0)
        bsdf.inputs['Roughness'].default_value = rough
        
        if atlas_img:
            tex_node = nodes.new(type='ShaderNodeTexImage')
            tex_node.location = (-200, 0)
            tex_node.image = atlas_img
            links.new(tex_node.outputs['Color'], bsdf.inputs['Base Color'])
            
        links.new(bsdf.outputs['BSDF'], out_node.inputs['Surface'])
        materials[name] = mat
    return materials


# ==============================================================================
# UV & COULEURS DE SOMMETS
# ==============================================================================
def apply_band_uvs(bm, face_list, band_key, center_offset=Vector((0, 0, 0))):
    v_min, v_max = PALETTE_BANDS[band_key]
    uv_layer = bm.loops.layers.uv.verify()
    for face in face_list:
        face.smooth = False
        for loop in face.loops:
            v = loop.vert.co - center_offset
            ang = math.atan2(v.y, v.x)
            u = 0.5 + ang / (2.0 * math.pi)
            v_frac = max(0.0, min(1.0, v.z * 0.1))
            v_coord = v_min + (v_max - v_min) * (0.2 + 0.6 * v_frac)
            loop[uv_layer].uv = (u, v_coord)


def apply_vcol_layer(mesh, col_rgb, jitter=0.04):
    if "Col" not in mesh.color_attributes:
        attr = mesh.color_attributes.new(name="Col", type='FLOAT_COLOR', domain='CORNER')
    else:
        attr = mesh.color_attributes["Col"]
    count = len(mesh.loops)
    colors = np.empty((count, 4), dtype=np.float32)
    r, g, b = col_rgb
    for i in range(count):
        j = random.uniform(-jitter, jitter)
        colors[i] = [max(0.0, min(1.0, r + j)), max(0.0, min(1.0, g + j * 0.8)), max(0.0, min(1.0, b + j * 0.7)), 1.0]
    attr.data.foreach_set("color", colors.flatten())


def finalize_mesh_object(name, bm, mat_list, col_rgb, collection, default_band="bark_dark"):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    unassigned = [f for f in bm.faces if not any(f.loops[0][bm.loops.layers.uv.verify()].uv)]
    if unassigned:
        apply_band_uvs(bm, unassigned, default_band)
    bm.to_mesh(mesh)
    bm.free()
    for mat in mat_list:
        mesh.materials.append(mat)
    apply_vcol_layer(mesh, col_rgb)
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    return obj


# ==============================================================================
# ALGORITHME DE BRANCHES RÉCURSIVES
# ==============================================================================
def add_gnarled_branch(bm, origin, direction, length, radius, depth=0, max_depth=3, mat_idx=0, band_key="bark_dark"):
    direction = direction.normalized()
    up = Vector((0, 0, 1)) if abs(direction.z) < 0.9 else Vector((1, 0, 0))
    side = direction.cross(up).normalized()
    up = side.cross(direction).normalized()
    
    cur_pos = Vector(origin)
    cur_rad = radius
    segments = max(4, 7 - depth)
    created_faces = []
    
    prev_ring = []
    for i in range(segments):
        a = (2.0 * math.pi * i) / segments
        pt = cur_pos + side * (cur_rad * math.cos(a)) + up * (cur_rad * math.sin(a))
        prev_ring.append(bm.verts.new(pt))
        
    bends = 3
    step = length / bends
    for b in range(bends):
        dev = 0.38 if depth == 0 else 0.68
        bend_vec = side * random.uniform(-1.0, 1.0) + up * random.uniform(-0.4, 1.1)
        direction = (direction + bend_vec * dev).normalized()
        cur_pos = cur_pos + direction * step
        cur_rad = max(0.025, cur_rad * 0.72)
        
        side = direction.cross(up).normalized()
        up = side.cross(direction).normalized()
        
        next_ring = []
        for i in range(segments):
            a = (2.0 * math.pi * i) / segments
            pt = cur_pos + side * (cur_rad * math.cos(a)) + up * (cur_rad * math.sin(a))
            next_ring.append(bm.verts.new(pt))
            
        for j in range(segments):
            j_next = (j + 1) % segments
            f = bm.faces.new([prev_ring[j], prev_ring[j_next], next_ring[j_next], next_ring[j]])
            f.material_index = mat_idx
            created_faces.append(f)
        prev_ring = next_ring
        
        if depth < max_depth and b == 1 and random.random() < 0.85:
            lat_dir = (direction + side * random.choice([-0.85, 0.85]) + up * random.uniform(0.1, 0.5)).normalized()
            add_gnarled_branch(bm, cur_pos, lat_dir, length * 0.65, cur_rad * 0.8, depth + 1, max_depth, mat_idx, band_key)
            
    if depth < max_depth and cur_rad > 0.04:
        for sign in [-1, 1]:
            claw_dir = (direction + side * (0.75 * sign) + up * random.uniform(0.2, 0.6)).normalized()
            add_gnarled_branch(bm, cur_pos, claw_dir, length * 0.55, cur_rad * 0.7, depth + 1, max_depth, mat_idx, band_key)
        cap = bm.verts.new(cur_pos + direction * 0.05)
        for j in range(segments):
            j_next = (j + 1) % segments
            f = bm.faces.new([prev_ring[j], prev_ring[j_next], cap])
            f.material_index = mat_idx
            created_faces.append(f)
    else:
        tip = bm.verts.new(cur_pos + direction * 0.25)
        for j in range(segments):
            j_next = (j + 1) % segments
            f = bm.faces.new([prev_ring[j], prev_ring[j_next], tip])
            f.material_index = mat_idx
            created_faces.append(f)
            
    apply_band_uvs(bm, created_faces, band_key)


def build_crooked_trunk(bm, spine, radii, segments=8, root_flares=5, mat_idx=0, band_key="bark_dark"):
    rings = []
    created_faces = []
    for idx, (pt, rad) in enumerate(zip(spine, radii)):
        ring = []
        is_base = (idx == 0)
        is_lower = (idx == 1)
        for i in range(segments):
            a = (2.0 * math.pi * i) / segments
            r = rad
            if is_base:
                flare = 1.0 + 1.05 * max(0.0, math.cos(a * root_flares + 0.2))
                r *= flare
            elif is_lower:
                flare = 1.0 + 0.45 * max(0.0, math.cos(a * root_flares + 0.2))
                r *= flare
            else:
                # Nodosités et cannelures de bois low-poly
                r *= (1.0 + 0.12 * math.sin(a * 3.0 + idx * 0.7))
            ring.append(bm.verts.new(Vector((pt.x + r * math.cos(a), pt.y + r * math.sin(a), max(0.0, pt.z)))))
        rings.append(ring)
        
    f_base = bm.faces.new(rings[0])
    f_base.material_index = mat_idx
    created_faces.append(f_base)
    
    for i in range(len(rings) - 1):
        r1, r2 = rings[i], rings[i + 1]
        for j in range(segments):
            j_next = (j + 1) % segments
            f = bm.faces.new([r1[j], r1[j_next], r2[j_next], r2[j]])
            f.material_index = mat_idx
            created_faces.append(f)
            
    apply_band_uvs(bm, created_faces, band_key)
    return rings[-1]


# ==============================================================================
# 1. ARBRES MACABRES DÉCIDUS
# ==============================================================================
def create_arbre_macabre_grand(coll, mats):
    bm = bmesh.new()
    spine = [
        Vector((0.0, 0.0, 0.0)),
        Vector((0.2, -0.1, 1.0)),
        Vector((0.45, 0.2, 2.2)),
        Vector((0.15, 0.5, 3.6)),
        Vector((-0.2, 0.3, 4.8)),
    ]
    radii = [1.30, 0.98, 0.80, 0.68, 0.56]
    top_ring = build_crooked_trunk(bm, spine, radii, segments=8, root_flares=5, mat_idx=0, band_key="bark_dark")
    
    cap = bm.verts.new(Vector((-0.2, 0.3, 5.0)))
    for i in range(len(top_ring)):
        i_next = (i + 1) % len(top_ring)
        f = bm.faces.new([top_ring[i], top_ring[i_next], cap])
        f.material_index = 0
        apply_band_uvs(bm, [f], "bark_dark")
        
    add_gnarled_branch(bm, Vector((-0.2, 0.3, 4.8)), Vector((0.55, 0.2, 0.85)), 5.0, 0.44, depth=0, max_depth=2, mat_idx=0, band_key="bark_dark")
    add_gnarled_branch(bm, Vector((-0.2, 0.3, 4.8)), Vector((-0.65, -0.3, 0.75)), 4.6, 0.40, depth=0, max_depth=2, mat_idx=0, band_key="bark_dark")
    add_gnarled_branch(bm, Vector((0.4, 0.15, 2.5)), Vector((0.85, -0.4, 0.35)), 3.4, 0.30, depth=1, max_depth=2, mat_idx=0, band_key="bark_dark")
    add_gnarled_branch(bm, Vector((-0.1, 0.4, 3.7)), Vector((-0.75, 0.6, 0.4)), 3.0, 0.26, depth=1, max_depth=2, mat_idx=0, band_key="bark_dark")
    
    # Moignon cassé avec cœur de bois apparent
    add_gnarled_branch(bm, Vector((0.42, -0.15, 1.8)), Vector((0.9, -0.3, -0.1)), 1.3, 0.24, depth=2, max_depth=2, mat_idx=1, band_key="wood_heart")
    
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finalize_mesh_object("Arbre_Macabre_Grand", bm, [mats["M_Foret_Malefique_Ecorce"], mats["M_Foret_Malefique_BoisCoeur"]], COLORS["bark_dark"], coll, "bark_dark")


def create_arbre_macabre_moyen(coll, mats):
    bm = bmesh.new()
    spine = [
        Vector((0.0, 0.0, 0.0)),
        Vector((0.45, 0.1, 0.8)),
        Vector((1.1, 0.0, 2.0)),
        Vector((1.5, -0.25, 3.2)),
        Vector((1.0, -0.1, 4.6)),
        Vector((0.35, 0.1, 5.8)),
    ]
    radii = [0.95, 0.74, 0.58, 0.48, 0.40, 0.30]
    top_ring = build_crooked_trunk(bm, spine, radii, segments=7, root_flares=4, mat_idx=0, band_key="bark_dark")
    
    cap = bm.verts.new(Vector((0.35, 0.1, 5.9)))
    for i in range(len(top_ring)):
        i_next = (i + 1) % len(top_ring)
        f = bm.faces.new([top_ring[i], top_ring[i_next], cap])
        f.material_index = 0
        apply_band_uvs(bm, [f], "bark_dark")
        
    add_gnarled_branch(bm, Vector((0.35, 0.1, 5.8)), Vector((-0.45, 0.5, 0.8)), 3.5, 0.28, depth=0, max_depth=2, mat_idx=0, band_key="bark_dark")
    add_gnarled_branch(bm, Vector((0.35, 0.1, 5.8)), Vector((0.55, -0.4, 0.75)), 3.2, 0.25, depth=0, max_depth=2, mat_idx=0, band_key="bark_dark")
    add_gnarled_branch(bm, Vector((1.5, -0.25, 3.2)), Vector((0.92, -0.2, 0.15)), 2.8, 0.24, depth=1, max_depth=2, mat_idx=0, band_key="bark_dark")
    add_gnarled_branch(bm, Vector((1.0, 0.0, 2.2)), Vector((-0.75, 0.6, 0.3)), 2.4, 0.22, depth=1, max_depth=2, mat_idx=0, band_key="bark_dark")
    
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finalize_mesh_object("Arbre_Macabre_Moyen", bm, [mats["M_Foret_Malefique_Ecorce"]], COLORS["bark_dark"], coll, "bark_dark")


def create_arbre_mort_penche(coll, mats):
    bm = bmesh.new()
    spine = [
        Vector((0.0, 0.0, 0.0)),
        Vector((0.25, 0.45, 1.0)),
        Vector((0.55, 1.15, 2.4)),
        Vector((0.88, 1.95, 4.0)),
        Vector((1.15, 2.75, 5.6)),
        Vector((1.35, 3.45, 7.0)),
    ]
    radii = [1.10, 0.86, 0.68, 0.55, 0.44, 0.34]
    top_ring = build_crooked_trunk(bm, spine, radii, segments=8, root_flares=5, mat_idx=0, band_key="bark_ash")
    
    # Cime en éclat de foudre
    c = Vector((1.35, 3.45, 7.0))
    spikes = [bm.verts.new(c + Vector((-0.20, -0.12, 1.4))), bm.verts.new(c + Vector((0.25, 0.16, 2.0))), bm.verts.new(c + Vector((0.08, -0.28, 1.1)))]
    for i in range(len(top_ring)):
        i_next = (i + 1) % len(top_ring)
        f = bm.faces.new([top_ring[i], top_ring[i_next], spikes[i % len(spikes)]])
        f.material_index = 1
        apply_band_uvs(bm, [f], "wood_heart")
        
    add_gnarled_branch(bm, Vector((1.15, 2.75, 5.6)), Vector((0.85, -0.3, 0.55)), 3.8, 0.30, depth=0, max_depth=2, mat_idx=0, band_key="bark_ash")
    add_gnarled_branch(bm, Vector((0.88, 1.95, 4.0)), Vector((-0.90, 0.25, 0.4)), 3.4, 0.26, depth=0, max_depth=2, mat_idx=0, band_key="bark_ash")
    add_gnarled_branch(bm, Vector((0.55, 1.15, 2.4)), Vector((0.80, -0.6, 0.1)), 2.2, 0.22, depth=1, max_depth=2, mat_idx=0, band_key="bark_ash")
    
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finalize_mesh_object("Arbre_Mort_Penche", bm, [mats["M_Foret_Malefique_EcorceAsh"], mats["M_Foret_Malefique_BoisCoeur"]], COLORS["bark_ash"], coll, "bark_ash")


# ==============================================================================
# 2. CONIFÈRES & SAPINS CORROMPUS
# ==============================================================================
def add_needle_fan(bm, origin, dir_vec, scale=0.75, mat_idx=1):
    normal = dir_vec.cross(Vector((0, 0, 1))).normalized()
    fan_faces = []
    for angle_offset in [-0.45, 0.0, 0.45]:
        d = (dir_vec + normal * angle_offset - Vector((0, 0, 0.28))).normalized()
        p0 = origin
        p1 = origin + d * (scale * 0.75) + normal * (scale * 0.26)
        p2 = origin + d * (scale * 1.20)
        p3 = origin + d * (scale * 0.75) - normal * (scale * 0.26)
        v0, v1, v2, v3 = bm.verts.new(p0), bm.verts.new(p1), bm.verts.new(p2), bm.verts.new(p3)
        f = bm.faces.new([v0, v1, v2, v3])
        f.material_index = mat_idx
        fan_faces.append(f)
    apply_band_uvs(bm, fan_faces, "needles_dead")


def create_sapin_corrompu_grand(coll, mats):
    bm = bmesh.new()
    height = 11.2
    spine = [Vector((math.sin(z * 0.3) * 0.12, math.cos(z * 0.25) * 0.1, z)) for z in np.linspace(0, height, 11)]
    radii = [0.72 * (1.0 - 0.85 * (z / height)) for z in np.linspace(0, height, 11)]
    top_ring = build_crooked_trunk(bm, spine, radii, segments=8, root_flares=5, mat_idx=0, band_key="bark_dark")
    
    tip = bm.verts.new(spine[-1] + Vector((0.05, -0.05, 0.7)))
    for i in range(len(top_ring)):
        i_next = (i + 1) % len(top_ring)
        f = bm.faces.new([top_ring[i], top_ring[i_next], tip])
        f.material_index = 0
        apply_band_uvs(bm, [f], "bark_dark")
        
    tiers = [
        (1.8, 5, 1.4, True, False),
        (3.0, 6, 2.4, False, True),
        (4.4, 6, 3.0, False, True),
        (5.8, 6, 2.6, False, True),
        (7.2, 5, 2.2, False, True),
        (8.6, 5, 1.7, False, True),
        (9.8, 4, 1.2, False, False),
    ]
    for zh, count, blen, is_broken, has_needles in tiers:
        for i in range(count):
            a = (2.0 * math.pi * i) / count + random.uniform(-0.2, 0.2)
            bdir = Vector((math.cos(a), math.sin(a), -0.32 + random.uniform(-0.08, 0.08))).normalized()
            bstart = Vector((math.cos(a) * 0.3, math.sin(a) * 0.3, zh))
            eff_len = blen * 0.5 if is_broken else blen
            add_gnarled_branch(bm, bstart, bdir, eff_len, 0.12, depth=1, max_depth=1, mat_idx=0, band_key="bark_dark")
            if has_needles and not is_broken and random.random() < 0.80:
                add_needle_fan(bm, bstart + bdir * (eff_len * 0.7), bdir, scale=0.75, mat_idx=1)
                
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finalize_mesh_object("Sapin_Corrompu_Grand", bm, [mats["M_Foret_Malefique_Ecorce"], mats["M_Foret_Malefique_Epines"]], COLORS["bark_dark"], coll, "bark_dark")


def create_sapin_squelettique_tordu(coll, mats):
    bm = bmesh.new()
    spine = [
        Vector((0.0, 0.0, 0.0)),
        Vector((0.15, -0.1, 1.2)),
        Vector((0.35, 0.15, 2.4)),
        Vector((0.80, 0.35, 3.8)),
        Vector((0.55, 0.1, 5.2)),
        Vector((0.2, -0.12, 6.6)),
        Vector((0.0, 0.0, 8.0)),
    ]
    radii = [0.62, 0.50, 0.40, 0.32, 0.24, 0.17, 0.08]
    top_ring = build_crooked_trunk(bm, spine, radii, segments=7, root_flares=4, mat_idx=0, band_key="bark_ash")
    
    tip = bm.verts.new(Vector((0.0, 0.0, 8.6)))
    for i in range(len(top_ring)):
        i_next = (i + 1) % len(top_ring)
        f = bm.faces.new([top_ring[i], top_ring[i_next], tip])
        f.material_index = 0
        apply_band_uvs(bm, [f], "bark_ash")
        
    branch_specs = [
        (1.6, Vector((-0.85, -0.5, -0.3)), 1.6),
        (2.6, Vector((0.75, -0.6, -0.2)), 1.9),
        (3.8, Vector((0.95, 0.4, 0.1)), 2.6),
        (4.2, Vector((-0.75, 0.6, -0.1)), 1.8),
        (5.2, Vector((0.55, 0.8, -0.2)), 1.7),
        (6.2, Vector((-0.65, -0.7, -0.1)), 1.5),
        (7.2, Vector((0.75, -0.4, 0.2)), 1.2),
    ]
    for zh, bdir, blen in branch_specs:
        add_gnarled_branch(bm, Vector((0.0, 0.0, zh)), bdir.normalized(), blen, 0.095, depth=1, max_depth=1, mat_idx=0, band_key="bark_ash")
        
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finalize_mesh_object("Sapin_Squelettique_Tordu", bm, [mats["M_Foret_Malefique_EcorceAsh"]], COLORS["bark_ash"], coll, "bark_ash")


# ==============================================================================
# 3. SOUCHES & TRONC MULTI-MATÉRIAUX
# ==============================================================================
def create_souche_evidee_dechiquetee(coll, mats):
    bm = bmesh.new()
    segs = 12
    r_base, r_top, r_in = 1.40, 0.98, 0.60
    b_verts = []
    for i in range(segs):
        a = (2.0 * math.pi * i) / segs
        r = r_base * (1.0 + 0.70 * max(0.0, math.cos(a * 5.0)))
        b_verts.append(bm.verts.new(Vector((r * math.cos(a), r * math.sin(a), 0.0))))
        
    h_pattern = [0.45, 1.15, 0.25, 1.05, 0.35, 0.95, 0.18, 1.10, 0.40, 0.85, 0.22, 0.90]
    t_verts = []
    for i in range(segs):
        a = (2.0 * math.pi * i) / segs
        z = 1.30 + h_pattern[i]
        r = r_top * (1.0 + 0.09 * math.sin(a * 3.0))
        t_verts.append(bm.verts.new(Vector((r * math.cos(a), r * math.sin(a), z))))
        
    out_faces = []
    for i in range(segs):
        i_next = (i + 1) % segs
        f = bm.faces.new([b_verts[i], b_verts[i_next], t_verts[i_next], t_verts[i]])
        f.material_index = 0
        out_faces.append(f)
    apply_band_uvs(bm, out_faces, "bark_dark")
    
    in_t_verts = []
    for i in range(segs):
        a = (2.0 * math.pi * i) / segs
        z = t_verts[i].co.z - 0.07
        in_t_verts.append(bm.verts.new(Vector((r_in * math.cos(a), r_in * math.sin(a), z))))
        
    in_faces = []
    for i in range(segs):
        i_next = (i + 1) % segs
        f = bm.faces.new([t_verts[i], t_verts[i_next], in_t_verts[i_next], in_t_verts[i]])
        f.material_index = 1
        in_faces.append(f)
        
    in_bot = bm.verts.new(Vector((0.0, 0.0, 0.28)))
    in_b_verts = []
    for i in range(segs):
        a = (2.0 * math.pi * i) / segs
        in_b_verts.append(bm.verts.new(Vector((r_in * 0.75 * math.cos(a), r_in * 0.75 * math.sin(a), 0.32))))
        
    for i in range(segs):
        i_next = (i + 1) % segs
        f1 = bm.faces.new([in_t_verts[i], in_t_verts[i_next], in_b_verts[i_next], in_b_verts[i]])
        f2 = bm.faces.new([in_b_verts[i], in_b_verts[i_next], in_bot])
        f1.material_index = 1
        f2.material_index = 1
        in_faces.extend([f1, f2])
    apply_band_uvs(bm, in_faces, "wood_heart")
    
    f_base = bm.faces.new(b_verts)
    f_base.material_index = 0
    apply_band_uvs(bm, [f_base], "bark_dark")
    
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finalize_mesh_object("Souche_Evidee_Dechiquetee", bm, [mats["M_Foret_Malefique_Ecorce"], mats["M_Foret_Malefique_BoisCoeur"]], COLORS["bark_dark"], coll, "bark_dark")


def create_souche_basse_noueuse(coll, mats):
    bm = bmesh.new()
    segs = 12
    h = 1.15
    b_verts = []
    for i in range(segs):
        a = (2.0 * math.pi * i) / segs
        r = 1.5 * (1.0 + 0.90 * max(0.0, math.cos(a * 5.0)))
        b_verts.append(bm.verts.new(Vector((r * math.cos(a), r * math.sin(a), 0.0))))
        
    t_verts = []
    for i in range(segs):
        a = (2.0 * math.pi * i) / segs
        r = 0.82 * (1.0 + 0.09 * math.sin(a * 3.0))
        z = h + 0.14 * math.sin(a * 2.0)
        t_verts.append(bm.verts.new(Vector((r * math.cos(a), r * math.sin(a), z))))
        
    bark_faces = []
    for i in range(segs):
        i_next = (i + 1) % segs
        f = bm.faces.new([b_verts[i], b_verts[i_next], t_verts[i_next], t_verts[i]])
        f.material_index = 0
        bark_faces.append(f)
    apply_band_uvs(bm, bark_faces, "bark_dark")
    
    wood_faces = []
    center = bm.verts.new(Vector((0.06, 0.04, h - 0.12)))
    for i in range(segs):
        i_next = (i + 1) % segs
        f = bm.faces.new([t_verts[i], t_verts[i_next], center])
        f.material_index = 1
        wood_faces.append(f)
    apply_band_uvs(bm, wood_faces, "wood_heart")
    
    f_bot = bm.faces.new(b_verts)
    f_bot.material_index = 0
    apply_band_uvs(bm, [f_bot], "bark_dark")
    
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finalize_mesh_object("Souche_Basse_Noueuse", bm, [mats["M_Foret_Malefique_Ecorce"], mats["M_Foret_Malefique_BoisCoeur"]], COLORS["bark_dark"], coll, "bark_dark")


def create_tronc_couche_eclate(coll, mats):
    """Tronc abattu sinueux avec éclatement réaliste en échardes multiples."""
    bm = bmesh.new()
    length = 4.8
    rings_n = 9
    segs = 8
    xs = np.linspace(-length * 0.5, length * 0.5, rings_n)
    rings = []
    for idx, x in enumerate(xs):
        rad = 0.48 * (1.0 - 0.25 * (x / length))
        # Ondulation sinueuse du tronc reposant au sol
        zc = rad * 0.95
        yc = math.sin(idx * 0.8) * 0.25
        ring = []
        for i in range(segs):
            a = (2.0 * math.pi * i) / segs
            # Burl knots
            r_mod = rad * (1.0 + 0.12 * math.sin(a * 2.0 + idx))
            y = yc + r_mod * math.cos(a)
            z = max(0.0, zc + r_mod * math.sin(a))
            ring.append(bm.verts.new(Vector((x, y, z))))
        rings.append(ring)
        
    bark_faces = []
    for i in range(len(rings) - 1):
        r1, r2 = rings[i], rings[i + 1]
        for j in range(segs):
            j_next = (j + 1) % segs
            f = bm.faces.new([r1[j], r1[j_next], r2[j_next], r2[j]])
            f.material_index = 0
            bark_faces.append(f)
    apply_band_uvs(bm, bark_faces, "bark_dark")
    
    # Éclatement terminal en 4 échardes déchiquetées
    split_faces = []
    sp_offsets = [
        Vector((length * 0.5 + 0.85, 0.05, 0.45)),
        Vector((length * 0.5 + 0.55, -0.15, 0.25)),
        Vector((length * 0.5 + 0.95, 0.12, 0.20)),
        Vector((length * 0.5 + 0.40, -0.05, 0.50)),
    ]
    sp_verts = [bm.verts.new(p) for p in sp_offsets]
    for j in range(segs):
        j_next = (j + 1) % segs
        target = sp_verts[j % len(sp_verts)]
        f = bm.faces.new([rings[-1][j], rings[-1][j_next], target])
        f.material_index = 1
        split_faces.append(f)
        
    # Extrémité racinaire de départ
    base_c = bm.verts.new(Vector((-length * 0.5 - 0.15, 0.0, 0.40)))
    for j in range(segs):
        j_next = (j + 1) % segs
        f = bm.faces.new([rings[0][j_next], rings[0][j], base_c])
        f.material_index = 1
        split_faces.append(f)
    apply_band_uvs(bm, split_faces, "wood_heart")
    
    # 3 moignons de branches brisées
    add_gnarled_branch(bm, Vector((-0.9, 0.15, 0.85)), Vector((0.15, 0.8, 0.6)), 0.95, 0.15, depth=1, max_depth=1, mat_idx=0, band_key="bark_dark")
    add_gnarled_branch(bm, Vector((1.1, -0.12, 0.75)), Vector((-0.25, -0.75, 0.7)), 0.85, 0.13, depth=1, max_depth=1, mat_idx=0, band_key="bark_dark")
    add_gnarled_branch(bm, Vector((0.1, 0.20, 0.80)), Vector((0.4, 0.5, 0.8)), 0.65, 0.11, depth=1, max_depth=1, mat_idx=0, band_key="bark_dark")
    
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finalize_mesh_object("Tronc_Couche_Eclate", bm, [mats["M_Foret_Malefique_Ecorce"], mats["M_Foret_Malefique_BoisCoeur"]], COLORS["bark_dark"], coll, "bark_dark")


# ==============================================================================
# 4. FEUILLES MORTES DENSES & DÉTRITUS MACABRES
# ==============================================================================
def add_3d_leaf(bm, pos, size=0.30, yaw=0.0, tilt=0.28, mat_idx=0, band_key="leaves_rust"):
    cy, sy = math.cos(yaw), math.sin(yaw)
    pts = [
        Vector((-size * 0.55, 0.0, 0.015)),
        Vector((0.0, size * 0.35, size * tilt)),
        Vector((size * 0.70, 0.0, 0.04)),
        Vector((0.0, -size * 0.35, size * tilt))
    ]
    verts = [bm.verts.new(pos + Vector((pt.x * cy - pt.y * sy, pt.x * sy + pt.y * cy, pt.z))) for pt in pts]
    f1 = bm.faces.new([verts[0], verts[1], verts[2]])
    f2 = bm.faces.new([verts[0], verts[2], verts[3]])
    f1.material_index = mat_idx
    f2.material_index = mat_idx
    apply_band_uvs(bm, [f1, f2], band_key)


def create_tas_feuilles_mortes_01(coll, mats):
    bm = bmesh.new()
    radius = 1.55
    height = 0.48
    segs = 14
    peak = bm.verts.new(Vector((0.0, 0.0, height)))
    
    mid_ring = []
    for i in range(segs):
        a = (2.0 * math.pi * i) / segs
        r = radius * 0.62 * (1.0 + 0.14 * math.sin(a * 3.0))
        z = height * 0.62 + 0.05 * math.cos(a * 2.0)
        mid_ring.append(bm.verts.new(Vector((r * math.cos(a), r * math.sin(a), z))))
        
    bot_ring = []
    for i in range(segs):
        a = (2.0 * math.pi * i) / segs
        r = radius * (1.0 + 0.24 * math.sin(a * 4.0 + 0.4))
        bot_ring.append(bm.verts.new(Vector((r * math.cos(a), r * math.sin(a), 0.01))))
        
    mound_faces = []
    for i in range(segs):
        i_next = (i + 1) % segs
        f1 = bm.faces.new([peak, mid_ring[i], mid_ring[i_next]])
        f2 = bm.faces.new([mid_ring[i], bot_ring[i], bot_ring[i_next], mid_ring[i_next]])
        f1.material_index = 0
        f2.material_index = 0
        mound_faces.extend([f1, f2])
    f_bot = bm.faces.new(bot_ring)
    f_bot.material_index = 0
    mound_faces.append(f_bot)
    apply_band_uvs(bm, mound_faces, "leaves_rust")
    
    # 70 feuilles individuelles 3D recourbées bien visibles
    for _ in range(70):
        dist = random.uniform(0.08, radius * 0.96)
        ang = random.uniform(0, math.pi * 2)
        z = max(0.02, height * (1.0 - (dist / radius) ** 1.3))
        p = Vector((dist * math.cos(ang), dist * math.sin(ang), z))
        use_decay = random.random() < 0.40
        add_3d_leaf(bm, p, size=random.uniform(0.25, 0.40), yaw=random.uniform(0, math.pi * 2), tilt=random.uniform(0.18, 0.40), mat_idx=0, band_key="leaves_decay" if use_decay else "leaves_rust")
        
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finalize_mesh_object("Tas_Feuilles_Mortes_01", bm, [mats["M_Foret_Malefique_Feuilles"]], COLORS["leaves_rust"], coll, "leaves_rust")


def create_nappe_feuilles_dispersees(coll, mats):
    bm = bmesh.new()
    segs = 16
    rx, ry = 1.9, 1.4
    center = bm.verts.new(Vector((0.0, 0.0, 0.12)))
    ring = []
    for i in range(segs):
        a = (2.0 * math.pi * i) / segs
        noise = 1.0 + 0.28 * math.sin(a * 3.0 + 0.5)
        ring.append(bm.verts.new(Vector((rx * noise * math.cos(a), ry * noise * math.sin(a), 0.005))))
    drift_faces = []
    for i in range(segs):
        i_next = (i + 1) % segs
        f = bm.faces.new([center, ring[i], ring[i_next]])
        f.material_index = 0
        drift_faces.append(f)
    f_bot = bm.faces.new(ring)
    f_bot.material_index = 0
    drift_faces.append(f_bot)
    apply_band_uvs(bm, drift_faces, "leaves_decay")
    
    # 55 feuilles éparpillées sur le tapis
    for _ in range(55):
        u, v = random.uniform(-1, 1), random.uniform(-1, 1)
        if u * u + v * v > 0.88:
            continue
        p = Vector((u * rx * 0.88, v * ry * 0.88, 0.035))
        add_3d_leaf(bm, p, size=random.uniform(0.24, 0.36), yaw=random.uniform(0, math.pi * 2), mat_idx=0, band_key="leaves_decay")
        
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finalize_mesh_object("Nappe_Feuilles_Dispersees", bm, [mats["M_Foret_Malefique_Feuilles"]], COLORS["leaves_decay"], coll, "leaves_decay")


def create_feuilles_mortes_brindilles(coll, mats):
    bm = bmesh.new()
    radius = 1.15
    height = 0.38
    segs = 12
    peak = bm.verts.new(Vector((0.0, 0.0, height)))
    ring = []
    for i in range(segs):
        a = (2.0 * math.pi * i) / segs
        r = radius * (1.0 + 0.2 * math.cos(a * 3.0))
        ring.append(bm.verts.new(Vector((r * math.cos(a), r * math.sin(a), 0.01))))
    mound_faces = []
    for i in range(segs):
        i_next = (i + 1) % segs
        f = bm.faces.new([peak, ring[i], ring[i_next]])
        f.material_index = 0
        mound_faces.append(f)
    f_bot = bm.faces.new(ring)
    f_bot.material_index = 0
    mound_faces.append(f_bot)
    apply_band_uvs(bm, mound_faces, "leaves_decay")
    
    for _ in range(10):
        bstart = Vector((random.uniform(-0.4, 0.4), random.uniform(-0.4, 0.4), 0.18))
        bdir = Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(0.3, 0.85))).normalized()
        add_gnarled_branch(bm, bstart, bdir, random.uniform(0.9, 1.4), 0.05, depth=1, max_depth=1, mat_idx=1, band_key="bark_dark")
        
    for _ in range(35):
        p = Vector((random.uniform(-0.7, 0.7), random.uniform(-0.7, 0.7), random.uniform(0.08, 0.30)))
        add_3d_leaf(bm, p, size=0.28, yaw=random.uniform(0, math.pi * 2), mat_idx=0, band_key="leaves_decay")
        
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finalize_mesh_object("Feuilles_Mortes_Brindilles", bm, [mats["M_Foret_Malefique_Feuilles"], mats["M_Foret_Malefique_Ecorce"]], COLORS["leaves_decay"], coll, "leaves_decay")


# ==============================================================================
# 5. ROCHES & MONOLITHES CORROMPUS ULTRA-ANGULEUX
# ==============================================================================
def create_roche_malefique_monolithe(coll, mats):
    """Monolithe de 3.9m ultra-ciselé : facettes asymétriques coupées au couteau et veine magique."""
    bm = bmesh.new()
    
    # 5 niveaux de contours très asymétriques pour un look roche fracturée
    lvl0 = [
        bm.verts.new(Vector((-1.1, -0.9, 0.0))),
        bm.verts.new(Vector((1.2, -0.7, 0.0))),
        bm.verts.new(Vector((1.0, 1.1, 0.0))),
        bm.verts.new(Vector((-0.7, 1.2, 0.0))),
        bm.verts.new(Vector((-1.3, 0.2, 0.0))),
    ]
    lvl1 = [
        bm.verts.new(Vector((-0.85, -0.80, 1.0))),
        bm.verts.new(Vector((1.05, -0.45, 1.3))),
        bm.verts.new(Vector((0.65, 0.95, 1.1))),
        bm.verts.new(Vector((-0.45, 0.85, 1.4))),
        bm.verts.new(Vector((-0.95, 0.10, 0.9))),
    ]
    lvl2 = [
        bm.verts.new(Vector((-0.60, -0.55, 2.2))),
        bm.verts.new(Vector((0.75, -0.30, 2.4))),
        bm.verts.new(Vector((0.40, 0.65, 2.1))),
        bm.verts.new(Vector((-0.30, 0.55, 2.5))),
    ]
    lvl3 = [
        bm.verts.new(Vector((-0.35, -0.35, 3.2))),
        bm.verts.new(Vector((0.45, -0.15, 3.4))),
        bm.verts.new(Vector((0.15, 0.35, 3.1))),
    ]
    tip = bm.verts.new(Vector((0.10, -0.05, 3.95)))
    
    faces = []
    faces.append(bm.faces.new(lvl0))
    for i in range(5):
        i_next = (i + 1) % 5
        faces.append(bm.faces.new([lvl0[i], lvl0[i_next], lvl1[i_next], lvl1[i]]))
        
    faces.append(bm.faces.new([lvl1[0], lvl1[1], lvl2[1], lvl2[0]]))
    faces.append(bm.faces.new([lvl1[1], lvl1[2], lvl2[2], lvl2[1]]))
    faces.append(bm.faces.new([lvl1[2], lvl1[3], lvl2[3], lvl2[2]]))
    faces.append(bm.faces.new([lvl1[3], lvl1[4], lvl1[0], lvl2[0]]))
    faces.append(bm.faces.new([lvl1[3], lvl2[0], lvl2[3]]))
    
    faces.append(bm.faces.new([lvl2[0], lvl2[1], lvl3[1], lvl3[0]]))
    faces.append(bm.faces.new([lvl2[1], lvl2[2], lvl3[2], lvl3[1]]))
    faces.append(bm.faces.new([lvl2[2], lvl2[3], lvl2[0], lvl3[0]]))
    faces.append(bm.faces.new([lvl2[2], lvl3[0], lvl3[2]]))
    
    for i in range(3):
        i_next = (i + 1) % 3
        faces.append(bm.faces.new([lvl3[i], lvl3[i_next], tip]))
        
    for f in faces:
        f.material_index = 0
    apply_band_uvs(bm, faces, "rock_corrupt")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finalize_mesh_object("Roche_Malefique_Monolithe", bm, [mats["M_Foret_Malefique_Roche"]], COLORS["rock_corrupt"], coll, "rock_corrupt")


def create_roche_malefique_plateau(coll, mats):
    bm = bmesh.new()
    v_base = [
        bm.verts.new(Vector((-1.7, -1.3, 0.0))),
        bm.verts.new(Vector((1.6, -1.2, 0.0))),
        bm.verts.new(Vector((1.8, 1.1, 0.0))),
        bm.verts.new(Vector((0.2, 1.5, 0.0))),
        bm.verts.new(Vector((-1.5, 1.3, 0.0))),
    ]
    v_mid = [
        bm.verts.new(Vector((-1.4, -1.0, 1.1))),
        bm.verts.new(Vector((1.4, -0.9, 1.35))),
        bm.verts.new(Vector((1.5, 0.8, 0.95))),
        bm.verts.new(Vector((0.1, 1.2, 1.45))),
        bm.verts.new(Vector((-1.2, 0.9, 1.05))),
    ]
    v_top = [
        bm.verts.new(Vector((-0.95, -0.75, 2.25))),
        bm.verts.new(Vector((1.05, -0.65, 2.35))),
        bm.verts.new(Vector((0.95, 0.65, 1.98))),
        bm.verts.new(Vector((-0.75, 0.65, 2.15))),
    ]
    faces = []
    faces.append(bm.faces.new(v_base))
    for i in range(5):
        i_next = (i + 1) % 5
        faces.append(bm.faces.new([v_base[i], v_base[i_next], v_mid[i_next], v_mid[i]]))
    faces.append(bm.faces.new([v_mid[0], v_mid[1], v_top[1], v_top[0]]))
    faces.append(bm.faces.new([v_mid[1], v_mid[2], v_top[2], v_top[1]]))
    faces.append(bm.faces.new([v_mid[2], v_mid[3], v_top[2]]))
    faces.append(bm.faces.new([v_mid[3], v_mid[4], v_top[3], v_top[2]]))
    faces.append(bm.faces.new([v_mid[4], v_mid[0], v_top[0], v_top[3]]))
    faces.append(bm.faces.new(v_top))
    
    for f in faces:
        f.material_index = 0
    apply_band_uvs(bm, faces, "rock_corrupt")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finalize_mesh_object("Roche_Malefique_Plateau", bm, [mats["M_Foret_Malefique_Roche"]], COLORS["rock_corrupt"], coll, "rock_corrupt")


def create_roche_eclats_amas(coll, mats):
    bm = bmesh.new()
    rock_configs = [
        (Vector((0.0, 0.0, 0.0)), 1.25, 1.35),
        (Vector((-0.95, 0.60, 0.0)), 0.85, 0.95),
        (Vector((0.85, -0.50, 0.0)), 0.78, 0.88),
        (Vector((0.72, 0.72, 0.0)), 0.62, 0.68),
        (Vector((-0.62, -0.82, 0.0)), 0.52, 0.55),
    ]
    faces = []
    for offset, rad, h in rock_configs:
        segs = random.choice([5, 6])
        b_verts = []
        for i in range(segs):
            a = (2.0 * math.pi * i) / segs
            r = rad * random.uniform(0.85, 1.18)
            b_verts.append(bm.verts.new(offset + Vector((r * math.cos(a), r * math.sin(a), 0.0))))
        m_verts = []
        for i in range(segs):
            a = (2.0 * math.pi * i) / segs + 0.32
            r = rad * 0.7 * random.uniform(0.75, 1.1)
            m_verts.append(bm.verts.new(offset + Vector((r * math.cos(a), r * math.sin(a), h * 0.62))))
        tip = bm.verts.new(offset + Vector((random.uniform(-0.12, 0.12), random.uniform(-0.12, 0.12), h)))
        
        faces.append(bm.faces.new(b_verts))
        for i in range(segs):
            i_next = (i + 1) % segs
            faces.append(bm.faces.new([b_verts[i], b_verts[i_next], m_verts[i_next], m_verts[i]]))
            faces.append(bm.faces.new([m_verts[i], m_verts[i_next], tip]))
            
    for f in faces:
        f.material_index = 0
    apply_band_uvs(bm, faces, "rock_corrupt")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finalize_mesh_object("Roche_Eclats_Amas", bm, [mats["M_Foret_Malefique_Roche"]], COLORS["rock_corrupt"], coll, "rock_corrupt")


# ==============================================================================
# 6. SOUS-BOIS : RONCES ÉPINEUSES
# ==============================================================================
def create_ronces_epineuses(coll, mats):
    bm = bmesh.new()
    specs = [
        (Vector((0.0, 0.0, 0.0)), Vector((0.55, 0.25, 1.40)), Vector((1.20, 0.35, 0.0)), 0.075),
        (Vector((0.0, 0.0, 0.0)), Vector((-0.65, 0.35, 1.20)), Vector((-1.30, 0.55, 0.0)), 0.070),
        (Vector((0.0, 0.0, 0.0)), Vector((0.25, -0.70, 1.30)), Vector((0.50, -1.20, 0.0)), 0.070),
        (Vector((0.0, 0.0, 0.0)), Vector((-0.38, -0.60, 1.50)), Vector((-0.80, -0.90, 0.85)), 0.060),
        (Vector((0.35, 0.15, 0.0)), Vector((0.90, 0.90, 1.00)), Vector((1.40, 1.10, 0.25)), 0.060),
        (Vector((-0.25, 0.25, 0.0)), Vector((-0.80, -0.35, 1.10)), Vector((-1.10, -0.70, 0.45)), 0.060),
        (Vector((0.15, -0.25, 0.0)), Vector((0.0, 0.0, 1.55)), Vector((0.25, 0.12, 1.70)), 0.070),
    ]
    bramble_faces = []
    for p_start, p_apex, p_end, rad in specs:
        pts = [p_start, (p_start + p_apex) * 0.5, p_apex, (p_apex + p_end) * 0.5, p_end]
        rings = []
        for idx, pt in enumerate(pts):
            ring = []
            r = rad * (1.0 - 0.45 * (idx / len(pts)))
            for j in range(5):
                a = (2.0 * math.pi * j) / 5
                ring.append(bm.verts.new(pt + Vector((r * math.cos(a), r * math.sin(a), 0.0))))
            rings.append(ring)
        for i in range(len(rings) - 1):
            r1, r2 = rings[i], rings[i + 1]
            for j in range(5):
                j_next = (j + 1) % 5
                f = bm.faces.new([r1[j], r1[j_next], r2[j_next], r2[j]])
                f.material_index = 0
                bramble_faces.append(f)
                
        for pt in [pts[1], pts[2], pts[3]]:
            s_dir = Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-0.4, 0.4))).normalized()
            tip = bm.verts.new(pt + s_dir * 0.26)
            base = []
            for k in range(3):
                a = (2.0 * math.pi * k) / 3
                base.append(bm.verts.new(pt + Vector((0.045 * math.cos(a), 0.045 * math.sin(a), 0.0))))
            for k in range(3):
                k_next = (k + 1) % 3
                f = bm.faces.new([base[k], base[k_next], tip])
                f.material_index = 0
                bramble_faces.append(f)
                
    apply_band_uvs(bm, bramble_faces, "bark_dark")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finalize_mesh_object("Ronces_Epineuses", bm, [mats["M_Foret_Malefique_Ronces"]], COLORS["bramble"], coll, "bark_dark")


# ==============================================================================
# MISE EN PAGE GALERIE & CAMÉRAS MULTIPLES
# ==============================================================================
def point_camera_at(cam, target_pos):
    direction = (target_pos - cam.location).normalized()
    cam.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()


def export_individual_glbs(objects_dict, save_dir):
    glb_dir = os.path.join(save_dir, "glb")
    os.makedirs(glb_dir, exist_ok=True)
    
    # Sauvegarder les positions d'origine
    saved_locations = {name: Vector(obj.location) for name, obj in objects_dict.items()}
    
    # Désélectionner tout
    bpy.ops.object.select_all(action='DESELECT')
    
    for name, obj in objects_dict.items():
        # Déplacer temporairement au centre pour avoir le pivot au sol (0,0,0)
        obj.location = Vector((0.0, 0.0, 0.0))
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        
        glb_path = os.path.join(glb_dir, f"{name.lower()}.glb")
        bpy.ops.export_scene.gltf(
            filepath=glb_path,
            use_selection=True,
            export_format='GLB',
            export_apply=True,
            export_vertex_color='ACTIVE',
            export_all_vertex_colors=True,
            export_attributes=True
        )
        obj.select_set(False)
        # Restaurer la position dans la galerie
        obj.location = saved_locations[name]
        print(f"Exporté : {glb_path}")
        
    print(f"=== {len(objects_dict)} FICHIERS GLB EXPORTÉS DANS {glb_dir} ===")


def layout_gallery(objects_dict):
    row1 = [
        ("Arbre_Macabre_Grand",       Vector((-16.0, 7.5, 0.0))),
        ("Sapin_Corrompu_Grand",      Vector((-8.0, 7.5, 0.0))),
        ("Arbre_Mort_Penche",         Vector((0.0, 7.5, 0.0))),
        ("Sapin_Squelettique_Tordu",  Vector((8.0, 7.5, 0.0))),
        ("Arbre_Macabre_Moyen",       Vector((16.0, 7.5, 0.0))),
    ]
    row2 = [
        ("Souche_Evidee_Dechiquetee", Vector((-13.0, 0.5, 0.0))),
        ("Roche_Malefique_Monolithe", Vector((-6.5, 0.5, 0.0))),
        ("Tronc_Couche_Eclate",       Vector((0.0, 0.5, 0.0))),
        ("Roche_Malefique_Plateau",   Vector((6.5, 0.5, 0.0))),
        ("Souche_Basse_Noueuse",      Vector((13.0, 0.5, 0.0))),
    ]
    row3 = [
        ("Tas_Feuilles_Mortes_01",    Vector((-12.0, -5.5, 0.0))),
        ("Ronces_Epineuses",          Vector((-6.0, -5.5, 0.0))),
        ("Roche_Eclats_Amas",         Vector((0.0, -5.5, 0.0))),
        ("Nappe_Feuilles_Dispersees", Vector((6.0, -5.5, 0.0))),
        ("Feuilles_Mortes_Brindilles",Vector((12.0, -5.5, 0.0))),
    ]
    for row in [row1, row2, row3]:
        for name, loc in row:
            obj = objects_dict.get(name)
            if obj:
                obj.location = loc
                
    # 1. Caméra Panoramique Générale (15 assets)
    cam_main = bpy.data.objects.get("Camera")
    if not cam_main:
        cdata = bpy.data.cameras.new("Camera")
        cam_main = bpy.data.objects.new("Camera", cdata)
        bpy.context.scene.collection.objects.link(cam_main)
    cam_main.data.lens = 28.0
    cam_main.location = Vector((0.0, -33.0, 11.5))
    point_camera_at(cam_main, Vector((0.0, 2.5, 3.5)))
    bpy.context.scene.camera = cam_main
    
    # 2. Caméra Focus Arbres (Cadrage élégant sur les 5 arbres et sapins)
    cam_arbres = bpy.data.objects.get("Camera_Focus_Arbres")
    if not cam_arbres:
        cdata_a = bpy.data.cameras.new("Camera_Focus_Arbres")
        cam_arbres = bpy.data.objects.new("Camera_Focus_Arbres", cdata_a)
        bpy.context.scene.collection.objects.link(cam_arbres)
    cam_arbres.data.lens = 30.0
    cam_arbres.location = Vector((0.0, -18.0, 6.5))
    point_camera_at(cam_arbres, Vector((0.0, 7.5, 5.5)))
    
    # 3. Caméra Focus Souches & Roches (Cadrage sur la rangée médiane)
    cam_roches = bpy.data.objects.get("Camera_Focus_Roches")
    if not cam_roches:
        cdata_r = bpy.data.cameras.new("Camera_Focus_Roches")
        cam_roches = bpy.data.objects.new("Camera_Focus_Roches", cdata_r)
        bpy.context.scene.collection.objects.link(cam_roches)
    cam_roches.data.lens = 34.0
    cam_roches.location = Vector((0.0, -10.5, 3.8))
    point_camera_at(cam_roches, Vector((0.0, 0.5, 1.2)))
    
    # 4. Caméra Focus Feuilles & Sol (Cadrage plongeant sur la rangée avant-plan)
    cam_feuilles = bpy.data.objects.get("Camera_Focus_Feuilles")
    if not cam_feuilles:
        cdata_f = bpy.data.cameras.new("Camera_Focus_Feuilles")
        cam_feuilles = bpy.data.objects.new("Camera_Focus_Feuilles", cdata_f)
        bpy.context.scene.collection.objects.link(cam_feuilles)
    cam_feuilles.data.lens = 34.0
    cam_feuilles.location = Vector((0.0, -12.5, 3.2))
    point_camera_at(cam_feuilles, Vector((0.0, -5.5, 0.4)))
    
    # Éclairage principal chaud / crépusculaire orienté vers la face avant
    light = bpy.data.objects.get("Light")
    if not light:
        ldata = bpy.data.lights.new("Light", type='SUN')
        light = bpy.data.objects.new("Light", ldata)
        bpy.context.scene.collection.objects.link(light)
    light.data.type = 'SUN'
    light.data.energy = 3.6
    light.data.color = (0.98, 0.94, 0.90)
    light.rotation_euler = Euler((math.radians(52.0), math.radians(12.0), math.radians(-25.0)), 'XYZ')
    
    # Lumière de contour (Rim light)
    rim = bpy.data.objects.get("Light_Rim")
    if not rim:
        ldata_rim = bpy.data.lights.new("Light_Rim", type='SUN')
        rim = bpy.data.objects.new("Light_Rim", ldata_rim)
        bpy.context.scene.collection.objects.link(rim)
    rim.data.type = 'SUN'
    rim.data.energy = 2.4
    rim.data.color = (0.80, 0.85, 1.0)
    rim.rotation_euler = Euler((math.radians(-50.0), math.radians(-15.0), math.radians(150.0)), 'XYZ')
    
    # Lumière secondaire éthérée violette (fill light)
    fill = bpy.data.objects.get("Light_Corrupt_Fill")
    if not fill:
        ldata_fill = bpy.data.lights.new("Light_Corrupt_Fill", type='SUN')
        fill = bpy.data.objects.new("Light_Corrupt_Fill", ldata_fill)
        bpy.context.scene.collection.objects.link(fill)
    fill.data.type = 'SUN'
    fill.data.energy = 1.5
    fill.data.color = (0.52, 0.36, 0.72)
    fill.rotation_euler = Euler((math.radians(65.0), math.radians(-30.0), math.radians(135.0)), 'XYZ')
    
    # Plateau de présentation sombre
    floor = bpy.data.objects.get("Plateau_Presentation")
    if not floor:
        bm_floor = bmesh.new()
        v1 = bm_floor.verts.new(Vector((-26.0, -14.0, -0.02)))
        v2 = bm_floor.verts.new(Vector((26.0, -14.0, -0.02)))
        v3 = bm_floor.verts.new(Vector((26.0, 18.0, -0.02)))
        v4 = bm_floor.verts.new(Vector((-26.0, 18.0, -0.02)))
        bm_floor.faces.new([v1, v2, v3, v4])
        m_floor = bpy.data.meshes.new("Plateau_Presentation_Mesh")
        bm_floor.to_mesh(m_floor)
        bm_floor.free()
        floor = bpy.data.objects.new("Plateau_Presentation", m_floor)
        bpy.context.scene.collection.objects.link(floor)
        
        mat_floor = bpy.data.materials.get("M_Sol_Presentation")
        if not mat_floor:
            mat_floor = bpy.data.materials.new("M_Sol_Presentation")
            mat_floor.use_nodes = True
            mat_floor.node_tree.nodes["Principled BSDF"].inputs['Base Color'].default_value = (0.07, 0.06, 0.08, 1.0)
            mat_floor.node_tree.nodes["Principled BSDF"].inputs['Roughness'].default_value = 0.95
        floor.data.materials.append(mat_floor)
        
    bpy.context.scene.render.resolution_x = 1920
    bpy.context.scene.render.resolution_y = 1080
    bpy.context.scene.render.resolution_percentage = 100
    bpy.context.scene.render.engine = 'BLENDER_EEVEE'



# ==============================================================================
# MAIN
# ==============================================================================
def main():
    print("=== DÉBUT GÉNÉRATION PACK FORÊT MALÉFIQUE V4.0 ===")
    blend_path = bpy.data.filepath
    save_dir = os.path.dirname(blend_path) if blend_path else os.path.abspath(".")
    
    coll = bpy.data.collections.get(COLLECTION_NAME)
    if not coll:
        coll = bpy.data.collections.new(COLLECTION_NAME)
        bpy.context.scene.collection.children.link(coll)
    else:
        for obj in list(coll.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
            
    atlas_img = generate_palette_texture(save_dir)
    mats = create_materials(atlas_img)
    
    objects = {}
    print("Création des arbres décidus morts...")
    objects["Arbre_Macabre_Grand"] = create_arbre_macabre_grand(coll, mats)
    objects["Arbre_Macabre_Moyen"] = create_arbre_macabre_moyen(coll, mats)
    objects["Arbre_Mort_Penche"] = create_arbre_mort_penche(coll, mats)
    
    print("Création des conifères corrompus...")
    objects["Sapin_Corrompu_Grand"] = create_sapin_corrompu_grand(coll, mats)
    objects["Sapin_Squelettique_Tordu"] = create_sapin_squelettique_tordu(coll, mats)
    
    print("Création des souches et troncs morts...")
    objects["Souche_Evidee_Dechiquetee"] = create_souche_evidee_dechiquetee(coll, mats)
    objects["Souche_Basse_Noueuse"] = create_souche_basse_noueuse(coll, mats)
    objects["Tronc_Couche_Eclate"] = create_tronc_couche_eclate(coll, mats)
    
    print("Création des feuilles mortes...")
    objects["Tas_Feuilles_Mortes_01"] = create_tas_feuilles_mortes_01(coll, mats)
    objects["Nappe_Feuilles_Dispersees"] = create_nappe_feuilles_dispersees(coll, mats)
    objects["Feuilles_Mortes_Brindilles"] = create_feuilles_mortes_brindilles(coll, mats)
    
    print("Création des roches corrompues...")
    objects["Roche_Malefique_Monolithe"] = create_roche_malefique_monolithe(coll, mats)
    objects["Roche_Malefique_Plateau"] = create_roche_malefique_plateau(coll, mats)
    objects["Roche_Eclats_Amas"] = create_roche_eclats_amas(coll, mats)
    
    print("Création du sous-bois ronces...")
    objects["Ronces_Epineuses"] = create_ronces_epineuses(coll, mats)
    
    layout_gallery(objects)
    
    print("Exportation des 15 assets individuels au format GLB...")
    export_individual_glbs(objects, save_dir)
    
    if blend_path:
        bpy.ops.wm.save_mainfile(filepath=blend_path)
        print("Fichier Blender sauvegardé avec succès.")

        
    print(f"=== {len(objects)} ASSETS GÉNÉRÉS AVEC SUCCÈS DANS '{COLLECTION_NAME}' ===")
    return objects


if __name__ == "__main__":
    main()
