"""Upgrade & expand all Evil Forest (Forêt Maléfique) 3D assets in Blender 5.1
with Diablo IV-inspired 1024x1024 PBR texture sets (Albedo, OpenGL Normal,
Roughness, Emission, and Alpha-Cutout Dead Leaf Atlas).

Exports 18 GLB files (15 upgraded/rebuilt + 3 brand-new dead tree varieties)
to both:
  - environments/VEGETATION FORET MALÉFIQUE/glb/
  - godot/assets/environment/vegetation_corrompue/
and saves VEGETATION FORET MALÉFIQUE_002.blend with packed textures.
"""

from __future__ import annotations

import math
import os
import random
from pathlib import Path

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector, noise


SCRIPT_DIR = Path(__file__).resolve().parent
ROOT = SCRIPT_DIR.parents[1]
TEX_DIR = SCRIPT_DIR / "textures"
GLB_LOCAL_DIR = SCRIPT_DIR / "glb"
GLB_GODOT_DIR = ROOT / "godot" / "assets" / "environment" / "vegetation_corrompue"
ROCK_LIB_GLB = ROOT / "godot" / "assets" / "environment" / "rocks_blender" / "roches_bibliotheque.glb"
BLEND_OUT = SCRIPT_DIR / "VEGETATION FORET MALÉFIQUE_002.blend"

COLLECTION_NAME = "FORET_MALEFIQUE_PBR"
SEED = 20261213
random.seed(SEED)


# ==============================================================================
# PBR MATERIAL BUILDERS (glTF 2.0 COMPLIANT)
# ==============================================================================
def load_packed_image(filename: str, colorspace: str = "sRGB") -> bpy.types.Image:
    path = TEX_DIR / filename
    assert path.exists(), f"Missing PBR texture: {path}"
    for img in list(bpy.data.images):
        if img.name == filename:
            bpy.data.images.remove(img)
    img = bpy.data.images.load(str(path))
    img.name = filename
    img.colorspace_settings.name = colorspace
    img.pack()
    return img


def make_pbr_material(
    name: str,
    prefix: str,
    normal_strength: float = 1.30,
    emission_file: str | None = None,
    emission_strength: float = 0.0,
    alpha_cutout: bool = False,
    double_sided: bool = False,
    metallic: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (520, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (160, 0)
    bsdf.inputs["Metallic"].default_value = metallic
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_c = nt.nodes.new("ShaderNodeTexImage")
    tex_c.location = (-360, 320)
    tex_c.image = load_packed_image(f"{prefix}_albedo.png", "sRGB")
    nt.links.new(tex_c.outputs["Color"], bsdf.inputs["Base Color"])

    if alpha_cutout:
        nt.links.new(tex_c.outputs["Alpha"], bsdf.inputs["Alpha"])
        # Blender 4.2+ / 5.1 glTF alpha mask export properties
        if hasattr(mat, "blend_method"):
            mat.blend_method = "CLIP"
        if hasattr(mat, "alpha_threshold"):
            mat.alpha_threshold = 0.42
        if hasattr(mat, "surface_render_method"):
            mat.surface_render_method = "DITHERED"

    mat.use_backface_culling = not double_sided

    tex_r = nt.nodes.new("ShaderNodeTexImage")
    tex_r.location = (-360, 20)
    tex_r.image = load_packed_image(f"{prefix}_roughness.png", "Non-Color")
    nt.links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])

    tex_n = nt.nodes.new("ShaderNodeTexImage")
    tex_n.location = (-460, -280)
    tex_n.image = load_packed_image(f"{prefix}_normal.png", "Non-Color")
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.location = (-120, -280)
    nm.space = "TANGENT"
    nm.inputs["Strength"].default_value = normal_strength
    nt.links.new(tex_n.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

    if emission_file and emission_strength > 0.0:
        tex_e = nt.nodes.new("ShaderNodeTexImage")
        tex_e.location = (-360, -560)
        tex_e.image = load_packed_image(emission_file, "sRGB")
        em_in = bsdf.inputs.get("Emission Color") or bsdf.inputs.get("Emission")
        if em_in is not None:
            nt.links.new(tex_e.outputs["Color"], em_in)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength

    return mat


def create_all_materials() -> dict[str, bpy.types.Material]:
    return {
        "bark_dark": make_pbr_material("M_Corrupt_Bark_Dark", "corrupt_bark_dark", normal_strength=1.40),
        "bark_ash": make_pbr_material("M_Corrupt_Bark_Ash", "corrupt_bark_ash", normal_strength=1.35),
        "wood_heart": make_pbr_material("M_Corrupt_Wood_Heart", "corrupt_wood_heart", normal_strength=1.25),
        "rock_dark": make_pbr_material("M_Corrupt_Rock_Dark", "corrupt_rock_dark", normal_strength=1.40),
        "rock_ember": make_pbr_material(
            "M_Corrupt_Rock_Ember",
            "corrupt_rock_ember",
            normal_strength=1.45,
            emission_file="corrupt_rock_ember_emission.png",
            emission_strength=3.2,
        ),
        "leaves_litter": make_pbr_material(
            "M_Corrupt_Leaves_Litter",
            "corrupt_leaves_litter",
            normal_strength=1.25,
        ),
        "leaves_atlas": make_pbr_material(
            "M_Corrupt_Leaves_Atlas",
            "corrupt_leaves_atlas",
            normal_strength=1.15,
            alpha_cutout=True,
            double_sided=True,
        ),
    }


# ==============================================================================
# UV PROJECTION & GEOMETRY HELPERS
# ==============================================================================
def apply_box_uvs(bm: bmesh.types.BMesh, faces, scale: float = 2.2, smooth: bool = True) -> None:
    uv_layer = bm.loops.layers.uv.verify()
    for f in faces:
        f.smooth = smooth
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            v = loop.vert.co
            if az >= ax and az >= ay:
                u, w = v.x / scale, v.y / scale
            elif ax >= ay:
                u, w = v.y / scale, v.z / scale
            else:
                u, w = v.x / scale, v.z / scale
            loop[uv_layer].uv = (u, w)


def apply_tube_uvs(bm: bmesh.types.BMesh, ring_a, ring_b, v0: float, v1: float, u_reps: float = 1.0, mat_idx: int = 0) -> list:
    uv_layer = bm.loops.layers.uv.verify()
    segs = len(ring_a)
    faces = []
    for i in range(segs):
        i_next = (i + 1) % segs
        f = bm.faces.new([ring_a[i], ring_a[i_next], ring_b[i_next], ring_b[i]])
        f.material_index = mat_idx
        f.smooth = True
        u0 = (i / float(segs)) * u_reps
        u1 = ((i + 1) / float(segs)) * u_reps
        f.loops[0][uv_layer].uv = (u0, v0)
        f.loops[1][uv_layer].uv = (u1, v0)
        f.loops[2][uv_layer].uv = (u1, v1)
        f.loops[3][uv_layer].uv = (u0, v1)
        faces.append(f)
    return faces


def finalize_mesh(name: str, bm: bmesh.types.BMesh, mat_list: list, coll, triangulate: bool = True) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if triangulate:
        bmesh.ops.triangulate(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    for mat in mat_list:
        mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    coll.objects.link(obj)
    return obj


# ==============================================================================
# ORGANIC GNARLED TRUNK & BRANCH GENERATORS (SMOOTH + CONTINUOUS UVs)
# ==============================================================================
def add_gnarled_branch(
    bm: bmesh.types.BMesh,
    origin: Vector,
    direction: Vector,
    length: float,
    radius: float,
    depth: int = 0,
    max_depth: int = 3,
    mat_idx: int = 0,
    leaf_mat_idx: int = -1,
    leaf_chance: float = 0.0,
) -> None:
    direction = direction.normalized()
    up = Vector((0, 0, 1)) if abs(direction.z) < 0.9 else Vector((1, 0, 0))
    side = direction.cross(up).normalized()
    up = side.cross(direction).normalized()

    cur_pos = Vector(origin)
    cur_rad = radius
    segs = max(5, 9 - depth * 2)
    v_coord = 0.0
    v_scale = 0.45

    prev_ring = []
    for i in range(segs):
        a = (math.tau * i) / segs
        wobble = 1.0 + 0.09 * math.sin(a * 3.0 + depth)
        pt = cur_pos + (side * math.cos(a) + up * math.sin(a)) * (cur_rad * wobble)
        prev_ring.append(bm.verts.new(pt))

    bends = 4 if depth == 0 else 3
    step = length / bends
    for b in range(bends):
        dev = 0.34 if depth == 0 else 0.62
        bend_vec = side * random.uniform(-1.0, 1.0) + up * random.uniform(-0.35, 1.05)
        direction = (direction + bend_vec * dev).normalized()
        cur_pos = cur_pos + direction * step
        next_rad = max(0.022, cur_rad * (0.74 if depth == 0 else 0.68))

        side = direction.cross(up).normalized()
        up = side.cross(direction).normalized()

        ring = []
        for i in range(segs):
            a = (math.tau * i) / segs
            wobble = 1.0 + 0.11 * math.sin(a * 3.0 + b * 1.4 + depth)
            pt = cur_pos + (side * math.cos(a) + up * math.sin(a)) * (next_rad * wobble)
            ring.append(bm.verts.new(pt))

        next_v = v_coord + step * v_scale
        u_reps = max(1.0, round((cur_rad * math.tau) / 1.35))
        apply_tube_uvs(bm, prev_ring, ring, v_coord, next_v, u_reps=u_reps, mat_idx=mat_idx)
        v_coord = next_v
        prev_ring = ring
        cur_rad = next_rad

        # Sub-branches
        if depth < max_depth and b >= 1 and random.random() < (0.88 if depth < 2 else 0.55):
            sub_dir = (direction * 0.55 + side * random.choice([-1.0, 1.0]) * random.uniform(0.45, 0.95) + Vector((0, 0, random.uniform(0.15, 0.65)))).normalized()
            add_gnarled_branch(
                bm,
                cur_pos,
                sub_dir,
                length * random.uniform(0.55, 0.76),
                cur_rad * 0.72,
                depth + 1,
                max_depth,
                mat_idx=mat_idx,
                leaf_mat_idx=leaf_mat_idx,
                leaf_chance=leaf_chance,
            )

    # Tapered claw tip
    tip = bm.verts.new(cur_pos + direction * (step * 0.45))
    uv_layer = bm.loops.layers.uv.verify()
    for i in range(segs):
        i_next = (i + 1) % segs
        f = bm.faces.new([prev_ring[i], prev_ring[i_next], tip])
        f.material_index = mat_idx
        f.smooth = True
        f.loops[0][uv_layer].uv = (i / float(segs), v_coord)
        f.loops[1][uv_layer].uv = ((i + 1) / float(segs), v_coord)
        f.loops[2][uv_layer].uv = ((i + 0.5) / float(segs), v_coord + 0.2)

    # Optional clinging withered dead leaves at twig tips
    if leaf_mat_idx >= 0 and depth >= max_depth - 1 and random.random() < leaf_chance:
        for _ in range(random.randint(2, 4)):
            ofs = Vector((random.uniform(-0.22, 0.22), random.uniform(-0.22, 0.22), random.uniform(-0.18, 0.14)))
            add_leaf_card(
                bm,
                cur_pos + ofs,
                size=random.uniform(0.22, 0.36),
                yaw=random.uniform(0, math.tau),
                pitch=random.uniform(-0.6, 0.6),
                roll=random.uniform(-0.5, 0.5),
                mat_idx=leaf_mat_idx,
                cell=random.choice(LEAF_CELLS),
            )


def build_trunk(
    bm: bmesh.types.BMesh,
    height: float,
    base_radius: float,
    top_radius: float,
    lean: Vector = Vector((0, 0, 0)),
    twist: float = 0.45,
    root_flares: int = 5,
    rings_n: int = 11,
    segs: int = 12,
    mat_idx: int = 0,
) -> tuple[list[Vector], list[float], list]:
    """Build an organic flared, knotted, smoothly UV-mapped dead tree trunk."""
    centers = []
    radii = []
    rings = []
    v_acc = 0.0

    for r_idx in range(rings_n):
        t = r_idx / float(rings_n - 1)
        z = -0.18 + t * (height + 0.18)
        cx = lean.x * (t ** 1.35) + math.sin(t * 4.2) * 0.18 * t
        cy = lean.y * (t ** 1.35) + math.cos(t * 3.5) * 0.15 * t
        center = Vector((cx, cy, z))
        rad = base_radius * (1.0 - t) + top_radius * t
        flare = max(0.0, 1.0 - t * 3.8) ** 1.7
        ring = []
        for i in range(segs):
            a = (math.tau * i) / segs + t * twist
            buttress = 1.0 + flare * (0.48 * max(0.0, math.cos(a * root_flares)) + 0.12 * math.sin(a * (root_flares + 2)))
            knot = 1.0 + 0.08 * math.sin(a * 3.0 + t * 8.0) + 0.05 * math.cos(a * 5.0 - t * 6.0)
            r_local = rad * buttress * knot
            pt = center + Vector((r_local * math.cos(a), r_local * math.sin(a), 0.0))
            ring.append(bm.verts.new(pt))
        centers.append(center)
        radii.append(rad)
        rings.append(ring)

    u_reps = max(1.0, round((base_radius * math.tau) / 1.45))
    for i in range(rings_n - 1):
        dz = (centers[i + 1] - centers[i]).length
        next_v = v_acc + dz * 0.44
        apply_tube_uvs(bm, rings[i], rings[i + 1], v_acc, next_v, u_reps=u_reps, mat_idx=mat_idx)
        v_acc = next_v

    return centers, radii, rings


def add_surface_roots(bm: bmesh.types.BMesh, count: int, base_rad: float, mat_idx: int = 0) -> None:
    for i in range(count):
        ang = (math.tau * i) / count + random.uniform(-0.28, 0.28)
        p0 = Vector((math.cos(ang) * base_rad * 0.55, math.sin(ang) * base_rad * 0.55, 0.32))
        root_len = random.uniform(1.1, 2.0) * (base_rad / 0.55)
        r_dir = Vector((math.cos(ang), math.sin(ang), -0.18)).normalized()
        # Arching root that dives into the soil
        pts = [
            p0,
            p0 + Vector((math.cos(ang) * root_len * 0.35, math.sin(ang) * root_len * 0.35, 0.12)),
            p0 + Vector((math.cos(ang + 0.12) * root_len * 0.72, math.sin(ang + 0.12) * root_len * 0.72, -0.16)),
            p0 + Vector((math.cos(ang + 0.2) * root_len, math.sin(ang + 0.2) * root_len, -0.38)),
        ]
        rads = [base_rad * 0.34, base_rad * 0.26, base_rad * 0.16, 0.05]
        segs = 6
        prev = None
        v_c = 0.0
        for idx, (pt, rr) in enumerate(zip(pts, rads)):
            tangent = (pts[min(idx + 1, len(pts) - 1)] - pts[max(idx - 1, 0)]).normalized()
            up = Vector((0, 0, 1))
            side = tangent.cross(up)
            if side.length < 1e-4:
                side = Vector((1, 0, 0))
            side.normalize()
            up = side.cross(tangent).normalized()
            ring = [
                bm.verts.new(pt + (side * math.cos(math.tau * j / segs) + up * math.sin(math.tau * j / segs)) * rr)
                for j in range(segs)
            ]
            if prev is not None:
                seg_l = (pt - pts[idx - 1]).length
                apply_tube_uvs(bm, prev, ring, v_c, v_c + seg_l * 0.6, u_reps=1.0, mat_idx=mat_idx)
                v_c += seg_l * 0.6
            prev = ring


# ==============================================================================
# REALISTIC 3D CURVED LEAF & TWIG CARDS (3x3 ALPHA ATLAS)
# ==============================================================================
# Atlas 3x3 cells: (col, row_from_bottom) where row 2 = top, row 0 = bottom
LEAF_CELLS = [(0, 2), (1, 2), (2, 2), (1, 1), (2, 1), (1, 0), (2, 0)]
TWIG_CELLS = [(0, 1), (0, 0)]


def add_leaf_card(
    bm: bmesh.types.BMesh,
    pos: Vector,
    size: float = 0.34,
    yaw: float = 0.0,
    pitch: float = 0.0,
    roll: float = 0.0,
    curl: float = 0.16,
    mat_idx: int = 0,
    cell: tuple[int, int] = (0, 2),
) -> None:
    """Create a subtly cupped 2x2 quad card mapped to one crisp cell of the 3x3 leaf atlas."""
    col, row = cell
    pad = 0.012
    u0 = col / 3.0 + pad
    u1 = (col + 1) / 3.0 - pad
    v0 = row / 3.0 + pad
    v1 = (row + 1) / 3.0 - pad
    um = 0.5 * (u0 + u1)
    vm = 0.5 * (v0 + v1)

    rot = Euler((pitch, roll, yaw), "XYZ").to_matrix()
    h = size * 0.5
    c_z = size * curl

    # 3x3 vertex grid for natural curled dried leaf silhouette
    local_pts = [
        [Vector((-h, -h, c_z)), Vector((0.0, -h, c_z * 0.35)), Vector((h, -h, c_z * 1.1))],
        [Vector((-h, 0.0, c_z * 0.3)), Vector((0.0, 0.0, 0.0)), Vector((h, 0.0, c_z * 0.4))],
        [Vector((-h, h, c_z * 1.15)), Vector((0.0, h, c_z * 0.4)), Vector((h, h, c_z * 0.9))],
    ]
    uv_grid = [
        [(u0, v0), (um, v0), (u1, v0)],
        [(u0, vm), (um, vm), (u1, vm)],
        [(u0, v1), (um, v1), (u1, v1)],
    ]
    verts = [[bm.verts.new(pos + rot @ p) for p in row_pts] for row_pts in local_pts]
    uv_layer = bm.loops.layers.uv.verify()
    for r in range(2):
        for c in range(2):
            f = bm.faces.new([verts[r][c], verts[r][c + 1], verts[r + 1][c + 1], verts[r + 1][c]])
            f.material_index = mat_idx
            f.smooth = True
            f.loops[0][uv_layer].uv = uv_grid[r][c]
            f.loops[1][uv_layer].uv = uv_grid[r][c + 1]
            f.loops[2][uv_layer].uv = uv_grid[r + 1][c + 1]
            f.loops[3][uv_layer].uv = uv_grid[r + 1][c]


# ==============================================================================
# 1. DEAD DECIDUOUS & CORRUPTED TREES (5 UPGRADED + 3 BRAND NEW)
# ==============================================================================
def create_arbre_macabre_grand(coll, mats):
    bm = bmesh.new()
    centers, radii, rings = build_trunk(bm, height=5.8, base_radius=0.68, top_radius=0.28, lean=Vector((0.35, -0.25, 0)), twist=0.72, root_flares=6, mat_idx=0)
    add_surface_roots(bm, 6, 0.68, mat_idx=0)
    # 5 heavy claw limbs bursting from upper trunk
    top = centers[-1]
    limb_specs = [
        (0.82, Vector((0.9, 0.35, 0.95)), 4.6, 0.26),
        (0.86, Vector((-0.85, 0.45, 0.92)), 4.3, 0.25),
        (0.92, Vector((0.15, -0.95, 0.88)), 4.1, 0.24),
        (0.96, Vector((-0.40, -0.70, 1.15)), 3.8, 0.22),
        (1.00, Vector((0.25, 0.65, 1.25)), 3.6, 0.20),
    ]
    for frac, d, ln, r in limb_specs:
        idx = min(len(centers) - 1, int(frac * (len(centers) - 1)))
        add_gnarled_branch(bm, centers[idx], d, ln, r, depth=0, max_depth=3, mat_idx=0)
    # Cap top cleanly with jagged broken heartwood
    tip = bm.verts.new(top + Vector((0, 0, 0.42)))
    cap_faces = []
    segs = len(rings[-1])
    for i in range(segs):
        f = bm.faces.new([rings[-1][i], rings[-1][(i + 1) % segs], tip])
        f.material_index = 1
        cap_faces.append(f)
    apply_box_uvs(bm, cap_faces, scale=1.4, smooth=False)
    return finalize_mesh("Arbre_Macabre_Grand", bm, [mats["bark_dark"], mats["wood_heart"]], coll)


def create_arbre_macabre_moyen(coll, mats):
    bm = bmesh.new()
    centers, radii, rings = build_trunk(bm, height=4.4, base_radius=0.48, top_radius=0.20, lean=Vector((-0.30, 0.22, 0)), twist=-0.65, root_flares=5, mat_idx=0)
    add_surface_roots(bm, 5, 0.48, mat_idx=0)
    for frac, d, ln, r in [
        (0.76, Vector((0.85, -0.45, 0.85)), 3.3, 0.19),
        (0.84, Vector((-0.90, -0.25, 0.95)), 3.4, 0.18),
        (0.92, Vector((0.10, 0.90, 0.92)), 3.1, 0.17),
        (1.00, Vector((-0.25, 0.45, 1.25)), 2.8, 0.15),
    ]:
        idx = min(len(centers) - 1, int(frac * (len(centers) - 1)))
        add_gnarled_branch(bm, centers[idx], d, ln, r, depth=0, max_depth=3, mat_idx=0)
    tip = bm.verts.new(centers[-1] + Vector((0, 0, 0.3)))
    cap = [bm.faces.new([rings[-1][i], rings[-1][(i + 1) % len(rings[-1])], tip]) for i in range(len(rings[-1]))]
    for f in cap:
        f.material_index = 1
    apply_box_uvs(bm, cap, scale=1.2, smooth=False)
    return finalize_mesh("Arbre_Macabre_Moyen", bm, [mats["bark_ash"], mats["wood_heart"]], coll)


def create_arbre_mort_penche(coll, mats):
    bm = bmesh.new()
    centers, radii, rings = build_trunk(bm, height=4.5, base_radius=0.52, top_radius=0.24, lean=Vector((1.75, 0.40, 0)), twist=0.85, root_flares=5, mat_idx=0)
    add_surface_roots(bm, 5, 0.52, mat_idx=0)
    # Jagged splintered break at top
    top = centers[-1]
    shards = [
        bm.verts.new(top + Vector((0.45, 0.12, 0.72))),
        bm.verts.new(top + Vector((0.20, -0.18, 0.48))),
        bm.verts.new(top + Vector((0.55, -0.05, 0.35))),
    ]
    cap = []
    segs = len(rings[-1])
    for i in range(segs):
        f = bm.faces.new([rings[-1][i], rings[-1][(i + 1) % segs], shards[i % len(shards)]])
        f.material_index = 1
        cap.append(f)
    apply_box_uvs(bm, cap, scale=1.1, smooth=False)
    for frac, d, ln, r in [
        (0.60, Vector((0.85, 0.65, 0.55)), 2.8, 0.16),
        (0.75, Vector((-0.35, -0.85, 0.80)), 2.5, 0.15),
        (0.88, Vector((0.75, -0.45, 0.85)), 2.3, 0.14),
    ]:
        idx = int(frac * (len(centers) - 1))
        add_gnarled_branch(bm, centers[idx], d, ln, r, depth=0, max_depth=2, mat_idx=0)
    return finalize_mesh("Arbre_Mort_Penche", bm, [mats["bark_dark"], mats["wood_heart"]], coll)


def create_sapin_corrompu_grand(coll, mats):
    bm = bmesh.new()
    centers, radii, rings = build_trunk(bm, height=9.2, base_radius=0.48, top_radius=0.07, lean=Vector((0.25, -0.18, 0)), twist=0.35, root_flares=5, rings_n=14, segs=10, mat_idx=0)
    add_surface_roots(bm, 5, 0.48, mat_idx=0)
    # Drooping skeletal conifer whorls
    for tier in range(8):
        t = 0.28 + tier * 0.088
        idx = min(len(centers) - 1, int(t * (len(centers) - 1)))
        origin = centers[idx]
        n_boughs = 4 if tier < 5 else 3
        bough_len = (2.6 - tier * 0.24) * random.uniform(0.9, 1.15)
        for k in range(n_boughs):
            ang = (math.tau * k) / n_boughs + tier * 0.65 + random.uniform(-0.2, 0.2)
            d = Vector((math.cos(ang), math.sin(ang), -0.30 + tier * 0.03)).normalized()
            add_gnarled_branch(bm, origin, d, bough_len, max(0.055, 0.13 - tier * 0.01), depth=1, max_depth=2, mat_idx=0, leaf_mat_idx=1, leaf_chance=0.22)
    tip = bm.verts.new(centers[-1] + Vector((0, 0, 0.75)))
    segs = len(rings[-1])
    for i in range(segs):
        f = bm.faces.new([rings[-1][i], rings[-1][(i + 1) % segs], tip])
        f.material_index = 0
        f.smooth = True
    return finalize_mesh("Sapin_Corrompu_Grand", bm, [mats["bark_dark"], mats["leaves_atlas"]], coll)


def create_sapin_squelettique_tordu(coll, mats):
    bm = bmesh.new()
    centers, radii, rings = build_trunk(bm, height=7.4, base_radius=0.40, top_radius=0.08, lean=Vector((-0.85, 0.55, 0)), twist=-0.95, root_flares=4, rings_n=12, segs=10, mat_idx=0)
    add_surface_roots(bm, 4, 0.40, mat_idx=0)
    for tier in range(6):
        t = 0.30 + tier * 0.11
        idx = min(len(centers) - 1, int(t * (len(centers) - 1)))
        n_boughs = 3
        for k in range(n_boughs):
            ang = (math.tau * k) / n_boughs + tier * 0.85
            d = Vector((math.cos(ang), math.sin(ang), -0.18 + random.uniform(-0.18, 0.18))).normalized()
            add_gnarled_branch(bm, centers[idx], d, 2.2 - tier * 0.22, max(0.05, 0.11 - tier * 0.01), depth=1, max_depth=2, mat_idx=0)
    tip = bm.verts.new(centers[-1] + Vector((-0.18, 0.12, 0.65)))
    segs = len(rings[-1])
    for i in range(segs):
        f = bm.faces.new([rings[-1][i], rings[-1][(i + 1) % segs], tip])
        f.material_index = 0
        f.smooth = True
    return finalize_mesh("Sapin_Squelettique_Tordu", bm, [mats["bark_ash"]], coll)


# --- 3 BRAND-NEW DEAD/CORRUPTED TREE VARIETIES ---
def create_arbre_chene_torture(coll, mats):
    """Wide ancient tortured oak with thick spreading gnarled limbs, exposed roots & sparse clinging dead leaves."""
    bm = bmesh.new()
    centers, radii, rings = build_trunk(bm, height=4.0, base_radius=0.82, top_radius=0.46, lean=Vector((0.20, 0.15, 0)), twist=1.10, root_flares=7, rings_n=10, segs=14, mat_idx=0)
    add_surface_roots(bm, 7, 0.82, mat_idx=0)
    # Massive wide canopy of twisted skeletal arms
    for ang_deg, z_bias, ln, r in [
        (15, 0.55, 5.2, 0.32),
        (95, 0.72, 4.9, 0.30),
        (165, 0.48, 5.4, 0.31),
        (240, 0.65, 4.7, 0.28),
        (310, 0.82, 4.4, 0.26),
        (55, 1.15, 3.8, 0.22),
    ]:
        ang = math.radians(ang_deg)
        d = Vector((math.cos(ang), math.sin(ang), z_bias)).normalized()
        add_gnarled_branch(bm, centers[-2], d, ln, r, depth=0, max_depth=3, mat_idx=0, leaf_mat_idx=2, leaf_chance=0.35)
    tip = bm.verts.new(centers[-1] + Vector((0, 0, 0.35)))
    cap = [bm.faces.new([rings[-1][i], rings[-1][(i + 1) % len(rings[-1])], tip]) for i in range(len(rings[-1]))]
    for f in cap:
        f.material_index = 1
    apply_box_uvs(bm, cap, scale=1.4, smooth=False)
    return finalize_mesh("Arbre_Chene_Torture", bm, [mats["bark_dark"], mats["wood_heart"], mats["leaves_atlas"]], coll)


def create_arbre_calcine_fendu(coll, mats):
    """Lightning-struck charred dead tree with a vertical split glowing faintly with embers inside."""
    bm = bmesh.new()
    centers, radii, rings = build_trunk(bm, height=5.4, base_radius=0.62, top_radius=0.22, lean=Vector((-0.25, -0.35, 0)), twist=0.50, root_flares=5, rings_n=11, segs=12, mat_idx=0)
    add_surface_roots(bm, 5, 0.62, mat_idx=0)

    # Carve a glowing ember scorch cleft along one side of the mid-trunk
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        c = f.calc_center_median()
        if 0.6 < c.z < 3.6 and c.x > 0.12 and abs(c.y) < 0.26:
            f.material_index = 2  # ember scorched fissure inside split!
            for v in f.verts:
                v.co.x -= 0.14
            for loop in f.loops:
                loop[uv_layer].uv = (loop.vert.co.y * 0.9 + 0.5, loop.vert.co.z * 0.45)

    # Shattered crown + 3 stark blackened arms
    for frac, d, ln, r in [
        (0.74, Vector((-0.85, 0.45, 0.85)), 3.6, 0.20),
        (0.84, Vector((0.65, -0.75, 0.95)), 3.4, 0.19),
        (0.94, Vector((-0.20, -0.55, 1.20)), 3.0, 0.16),
    ]:
        idx = int(frac * (len(centers) - 1))
        add_gnarled_branch(bm, centers[idx], d, ln, r, depth=0, max_depth=2, mat_idx=0)

    top = centers[-1]
    shards = [
        bm.verts.new(top + Vector((-0.18, 0.14, 0.95))),
        bm.verts.new(top + Vector((0.22, -0.10, 0.55))),
        bm.verts.new(top + Vector((-0.05, -0.20, 0.78))),
    ]
    cap = []
    segs = len(rings[-1])
    for i in range(segs):
        f = bm.faces.new([rings[-1][i], rings[-1][(i + 1) % segs], shards[i % len(shards)]])
        f.material_index = 1
        cap.append(f)
    apply_box_uvs(bm, cap, scale=1.2, smooth=False)
    return finalize_mesh("Arbre_Calcine_Fendu", bm, [mats["bark_dark"], mats["wood_heart"], mats["rock_ember"]], coll)


def create_arbuste_mort_tordu(coll, mats):
    """Low gnarled dead thicket shrub with brittle skeletal branches & sparse dead oak/beech leaves."""
    bm = bmesh.new()
    for i in range(5):
        ang = (math.tau * i) / 5.0 + random.uniform(-0.3, 0.3)
        start = Vector((math.cos(ang) * 0.14, math.sin(ang) * 0.14, -0.05))
        d = Vector((math.cos(ang) * 0.75, math.sin(ang) * 0.75, random.uniform(0.75, 1.25))).normalized()
        add_gnarled_branch(bm, start, d, random.uniform(1.3, 2.0), random.uniform(0.08, 0.12), depth=1, max_depth=3, mat_idx=0, leaf_mat_idx=1, leaf_chance=0.55)
    return finalize_mesh("Arbuste_Mort_Tordu", bm, [mats["bark_ash"], mats["leaves_atlas"]], coll)


# ==============================================================================
# 2. STUMPS, FALLEN LOGS & BRAMBLES (UPGRADED PBR)
# ==============================================================================
def create_souche_evidee_dechiquetee(coll, mats):
    bm = bmesh.new()
    centers, radii, rings = build_trunk(bm, height=1.55, base_radius=0.78, top_radius=0.56, lean=Vector((0.08, -0.05, 0)), twist=0.35, root_flares=6, rings_n=6, segs=12, mat_idx=0)
    add_surface_roots(bm, 6, 0.78, mat_idx=0)
    # Hollow interior rim + jagged splintered spikes
    inner_ring = []
    segs = len(rings[-1])
    top_c = centers[-1]
    for i in range(segs):
        v_out = rings[-1][i]
        v_out.co.z += (0.28 if i % 3 == 0 else (-0.10 if i % 3 == 1 else 0.12))
        inner_pt = Vector((top_c.x + (v_out.co.x - top_c.x) * 0.58, top_c.y + (v_out.co.y - top_c.y) * 0.58, v_out.co.z - 0.12))
        inner_ring.append(bm.verts.new(inner_pt))
    bot_c = bm.verts.new(Vector((0, 0, 0.35)))
    heart_faces = []
    for i in range(segs):
        i_n = (i + 1) % segs
        f1 = bm.faces.new([rings[-1][i], rings[-1][i_n], inner_ring[i_n], inner_ring[i]])
        f2 = bm.faces.new([inner_ring[i], inner_ring[i_n], bot_c])
        f1.material_index = 1
        f2.material_index = 1
        heart_faces.extend([f1, f2])
    apply_box_uvs(bm, heart_faces, scale=1.2, smooth=False)
    return finalize_mesh("Souche_Evidee_Dechiquetee", bm, [mats["bark_dark"], mats["wood_heart"]], coll)


def create_souche_basse_noueuse(coll, mats):
    bm = bmesh.new()
    centers, radii, rings = build_trunk(bm, height=0.95, base_radius=0.72, top_radius=0.54, twist=-0.30, root_flares=6, rings_n=5, segs=12, mat_idx=0)
    add_surface_roots(bm, 6, 0.72, mat_idx=0)
    top_c = bm.verts.new(centers[-1] + Vector((0, 0, 0.06)))
    cap = []
    segs = len(rings[-1])
    for i in range(segs):
        rings[-1][i].co.z += 0.08 * math.sin(i * 1.7)
        f = bm.faces.new([rings[-1][i], rings[-1][(i + 1) % segs], top_c])
        f.material_index = 1
        cap.append(f)
    apply_box_uvs(bm, cap, scale=1.2, smooth=False)
    return finalize_mesh("Souche_Basse_Noueuse", bm, [mats["bark_ash"], mats["wood_heart"]], coll)


def create_tronc_couche_eclate(coll, mats):
    bm = bmesh.new()
    length = 4.6
    rings_n = 11
    segs = 12
    rings = []
    v_acc = 0.0
    prev_c = None
    for idx in range(rings_n):
        t = idx / float(rings_n - 1)
        x = -length * 0.5 + t * length
        rad = 0.46 * (1.0 - 0.24 * t)
        yc = math.sin(t * 3.2) * 0.24
        zc = rad * 0.85
        c = Vector((x, yc, zc))
        ring = []
        for i in range(segs):
            a = (math.tau * i) / segs
            rm = rad * (1.0 + 0.10 * math.sin(a * 3.0 + idx * 0.7))
            ring.append(bm.verts.new(Vector((x, yc + rm * math.cos(a), max(-0.08, zc + rm * math.sin(a))))))
        if prev_c is not None:
            ds = (c - prev_c).length
            apply_tube_uvs(bm, rings[-1], ring, v_acc, v_acc + ds * 0.48, u_reps=2.0, mat_idx=0)
            v_acc += ds * 0.48
        rings.append(ring)
        prev_c = c

    # Splintered ends
    splinters = [
        bm.verts.new(Vector((length * 0.5 + 0.78, 0.08, 0.42))),
        bm.verts.new(Vector((length * 0.5 + 0.52, -0.16, 0.24))),
        bm.verts.new(Vector((length * 0.5 + 0.88, 0.10, 0.18))),
        bm.verts.new(Vector((length * 0.5 + 0.40, -0.04, 0.50))),
    ]
    cap_faces = []
    for i in range(segs):
        i_n = (i + 1) % segs
        f = bm.faces.new([rings[-1][i], rings[-1][i_n], splinters[i % len(splinters)]])
        f.material_index = 1
        cap_faces.append(f)
    base_c = bm.verts.new(Vector((-length * 0.5 - 0.18, 0.0, 0.36)))
    for i in range(segs):
        i_n = (i + 1) % segs
        f = bm.faces.new([rings[0][i_n], rings[0][i], base_c])
        f.material_index = 1
        cap_faces.append(f)
    apply_box_uvs(bm, cap_faces, scale=1.1, smooth=False)

    add_gnarled_branch(bm, Vector((-0.8, 0.16, 0.68)), Vector((0.15, 0.85, 0.65)), 0.95, 0.13, depth=1, max_depth=2, mat_idx=0)
    add_gnarled_branch(bm, Vector((1.0, -0.12, 0.60)), Vector((-0.25, -0.75, 0.72)), 0.85, 0.11, depth=1, max_depth=2, mat_idx=0)
    return finalize_mesh("Tronc_Couche_Eclate", bm, [mats["bark_dark"], mats["wood_heart"]], coll)


def create_ronces_epineuses(coll, mats):
    bm = bmesh.new()
    specs = [
        (Vector((0.0, 0.0, -0.04)), Vector((0.55, 0.25, 0.95)), Vector((1.25, 0.35, -0.04)), 0.055),
        (Vector((0.0, 0.0, -0.04)), Vector((-0.65, 0.35, 0.85)), Vector((-1.30, 0.55, -0.04)), 0.052),
        (Vector((0.0, 0.0, -0.04)), Vector((0.25, -0.68, 0.90)), Vector((0.55, -1.22, -0.04)), 0.052),
        (Vector((0.0, 0.0, -0.04)), Vector((-0.38, -0.58, 1.05)), Vector((-0.88, -0.95, 0.35)), 0.048),
        (Vector((0.30, 0.15, -0.04)), Vector((0.88, 0.85, 0.78)), Vector((1.38, 1.08, -0.02)), 0.046),
        (Vector((-0.25, 0.22, -0.04)), Vector((-0.78, -0.35, 0.82)), Vector((-1.15, -0.72, 0.18)), 0.046),
    ]
    segs = 6
    for p0, apex, p2, rad in specs:
        # Smooth quadratic Bezier arch
        n_pts = 7
        pts = []
        for k in range(n_pts):
            t = k / float(n_pts - 1)
            pt = ((1 - t) ** 2) * p0 + 2 * (1 - t) * t * apex + (t ** 2) * p2
            pts.append(pt)
        prev = None
        vc = 0.0
        for idx, pt in enumerate(pts):
            t = idx / float(n_pts - 1)
            r = rad * (1.0 - 0.50 * t)
            tang = (pts[min(idx + 1, n_pts - 1)] - pts[max(idx - 1, 0)]).normalized()
            up = Vector((0, 0, 1)) if abs(tang.z) < 0.9 else Vector((1, 0, 0))
            side = tang.cross(up).normalized()
            up = side.cross(tang).normalized()
            ring = [
                bm.verts.new(pt + (side * math.cos(math.tau * j / segs) + up * math.sin(math.tau * j / segs)) * r)
                for j in range(segs)
            ]
            if prev is not None:
                ds = (pt - pts[idx - 1]).length
                apply_tube_uvs(bm, prev, ring, vc, vc + ds * 1.4, u_reps=1.0, mat_idx=0)
                vc += ds * 1.4
            prev = ring
            # Sharp thorns along middle segments
            if 1 <= idx <= n_pts - 2:
                s_dir = (side * random.choice([-1.0, 1.0]) + up * random.uniform(-0.3, 0.8)).normalized()
                tip = bm.verts.new(pt + s_dir * 0.17)
                t_base = [
                    bm.verts.new(pt + (tang * math.cos(math.tau * k / 3) + up * math.sin(math.tau * k / 3)) * 0.025)
                    for k in range(3)
                ]
                t_faces = [bm.faces.new([t_base[k], t_base[(k + 1) % 3], tip]) for k in range(3)]
                for f in t_faces:
                    f.material_index = 0
                apply_box_uvs(bm, t_faces, scale=0.6, smooth=False)
    return finalize_mesh("Ronces_Epineuses", bm, [mats["bark_dark"]], coll)


# ==============================================================================
# 3. REALISTIC DEAD LEAVES CARPETS & DRIFTS (NO MORE LOW-POLY CONES!)
# ==============================================================================
def create_tas_feuilles_mortes_01(coll, mats):
    """Organic low dead-leaf drift carpeted with 95+ realistic curled alpha-cutout leaves & twigs."""
    bm = bmesh.new()
    # Gentle low organic litter cushion (height 0.14m, rim tucked into soil) covered in leaves
    radius = 1.25
    height = 0.14
    rings_r = [0.0, 0.40, 0.84, 1.22]
    rings_z = [height, height * 0.68, height * 0.18, -0.07]
    segs = 16
    center_v = bm.verts.new(Vector((0, 0, rings_z[0])))
    ring_verts = []
    for r_val, z_val in zip(rings_r[1:], rings_z[1:]):
        ring = []
        for i in range(segs):
            a = (math.tau * i) / segs
            wob = 1.0 + 0.16 * math.sin(a * 3.0 + 0.6) + 0.09 * math.cos(a * 5.0)
            ring.append(bm.verts.new(Vector((r_val * wob * math.cos(a), r_val * wob * math.sin(a), z_val))))
        ring_verts.append(ring)

    mound_faces = []
    for i in range(segs):
        i_n = (i + 1) % segs
        f = bm.faces.new([center_v, ring_verts[0][i], ring_verts[0][i_n]])
        f.material_index = 0
        mound_faces.append(f)
    for r in range(len(ring_verts) - 1):
        for i in range(segs):
            i_n = (i + 1) % segs
            f = bm.faces.new([ring_verts[r][i], ring_verts[r + 1][i], ring_verts[r + 1][i_n], ring_verts[r][i_n]])
            f.material_index = 0
            mound_faces.append(f)
    apply_box_uvs(bm, mound_faces, scale=1.9, smooth=True)

    # Dense natural scatter of 135 real curled dead leaves & twigs hiding the cushion edge seamlessly
    for k in range(135):
        if k < 90:
            dist = math.sqrt(random.random()) * (radius * 1.15)
        else:
            # Extra ring of overlapping curled leaves right across the outer skirt
            dist = random.uniform(radius * 0.72, radius * 1.42)
        ang = random.uniform(0, math.tau)
        frac = min(1.0, dist / radius)
        z = max(0.014, height * ((1.0 - frac) ** 1.45)) + random.uniform(0.008, 0.032)
        p = Vector((dist * math.cos(ang), dist * math.sin(ang), z))
        is_twig = (k % 11 == 0)
        add_leaf_card(
            bm,
            p,
            size=random.uniform(0.32, 0.52) if is_twig else random.uniform(0.24, 0.42),
            yaw=random.uniform(0, math.tau),
            pitch=random.uniform(-0.22, 0.22),
            roll=random.uniform(-0.22, 0.22),
            curl=0.05 if is_twig else random.uniform(0.10, 0.22),
            mat_idx=1,
            cell=random.choice(TWIG_CELLS if is_twig else LEAF_CELLS),
        )
    return finalize_mesh("Tas_Feuilles_Mortes_01", bm, [mats["leaves_litter"], mats["leaves_atlas"]], coll)


def create_nappe_feuilles_dispersees(coll, mats):
    """Pure ground-hugging scatter of 72 realistic dead leaves & twigs (zero mound geometry!)."""
    bm = bmesh.new()
    rx, ry = 1.95, 1.55
    for k in range(72):
        # Soft circular falloff density
        r = math.sqrt(random.random())
        ang = random.uniform(0, math.tau)
        p = Vector((r * rx * math.cos(ang), r * ry * math.sin(ang), random.uniform(0.015, 0.048)))
        is_twig = (k % 9 == 0)
        add_leaf_card(
            bm,
            p,
            size=random.uniform(0.34, 0.54) if is_twig else random.uniform(0.24, 0.40),
            yaw=random.uniform(0, math.tau),
            pitch=random.uniform(-0.14, 0.14),
            roll=random.uniform(-0.14, 0.14),
            curl=0.04 if is_twig else random.uniform(0.09, 0.18),
            mat_idx=0,
            cell=random.choice(TWIG_CELLS if is_twig else LEAF_CELLS),
        )
    return finalize_mesh("Nappe_Feuilles_Dispersees", bm, [mats["leaves_atlas"]], coll)


def create_feuilles_mortes_brindilles(coll, mats):
    """Realistic dead leaves mixed with gnarled fallen twigs and small broken deadwood branches."""
    bm = bmesh.new()
    # 6 small broken dead twigs lying naturally on the ground
    for i in range(6):
        ang = random.uniform(0, math.tau)
        d = Vector((math.cos(ang), math.sin(ang), random.uniform(0.05, 0.24))).normalized()
        start = Vector((random.uniform(-0.65, 0.65), random.uniform(-0.65, 0.65), 0.02))
        add_gnarled_branch(bm, start, d, random.uniform(0.65, 1.15), random.uniform(0.028, 0.045), depth=2, max_depth=2, mat_idx=1)

    # 58 crisp scattered leaves & twig cards around the deadwood
    for k in range(58):
        r = math.sqrt(random.random()) * 1.45
        ang = random.uniform(0, math.tau)
        p = Vector((r * math.cos(ang), r * math.sin(ang), random.uniform(0.015, 0.055)))
        is_twig = (k % 7 == 0)
        add_leaf_card(
            bm,
            p,
            size=random.uniform(0.32, 0.48) if is_twig else random.uniform(0.22, 0.38),
            yaw=random.uniform(0, math.tau),
            pitch=random.uniform(-0.18, 0.18),
            roll=random.uniform(-0.18, 0.18),
            curl=0.04 if is_twig else random.uniform(0.10, 0.20),
            mat_idx=0,
            cell=random.choice(TWIG_CELLS if is_twig else LEAF_CELLS),
        )
    return finalize_mesh("Feuilles_Mortes_Brindilles", bm, [mats["leaves_atlas"], mats["bark_dark"]], coll)


# ==============================================================================
# 4. SCULPTED VOLCANIC BASALT & EMBER ROCKS (USING roches_bibliotheque.glb!)
# ==============================================================================
def load_rock_library_meshes() -> list[bpy.types.Mesh]:
    """Import bare sculpted rock meshes from roches_bibliotheque.glb."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(ROCK_LIB_GLB))
    imported = [o for o in bpy.data.objects if o not in before]
    bare_meshes = []
    for obj in imported:
        if obj.type == "MESH" and obj.data and len(obj.data.polygons) > 30:
            nm = obj.name.lower()
            if "pierre" in nm or "nue" in nm or "rock" in nm or "roche" in nm:
                # Copy mesh data cleanly before deleting temporary imported objects
                bare_meshes.append((obj.name, obj.data.copy()))
    for obj in imported:
        bpy.data.objects.remove(obj, do_unlink=True)
    # Prefer non-moss bare rocks if tagged, else all imported rock meshes
    bare = [m for n, m in bare_meshes if "mouss" not in n.lower()]
    if not bare:
        bare = [m for _, m in bare_meshes]
    print(f"Loaded {len(bare)} sculpted rock meshes from roches_bibliotheque.glb")
    return bare


def append_rock_mesh(
    bm: bmesh.types.BMesh,
    src_mesh: bpy.types.Mesh,
    offset: Vector,
    scale: Vector,
    rot_euler: Euler,
    mat_idx: int = 0,
) -> list:
    temp = bmesh.new()
    temp.from_mesh(src_mesh)
    # Normalize to bottom-center origin before transforming
    xs = [v.co.x for v in temp.verts]
    ys = [v.co.y for v in temp.verts]
    zs = [v.co.z for v in temp.verts]
    cx, cy, zmin = 0.5 * (min(xs) + max(xs)), 0.5 * (min(ys) + max(ys)), min(zs)
    bmesh.ops.translate(temp, verts=temp.verts, vec=Vector((-cx, -cy, -zmin)))
    mat = Matrix.Translation(offset) @ rot_euler.to_matrix().to_4x4() @ Matrix.Diagonal((scale.x, scale.y, scale.z, 1.0))
    bmesh.ops.transform(temp, matrix=mat, verts=temp.verts)

    vert_map = {}
    for v in temp.verts:
        vert_map[v.index] = bm.verts.new(v.co)
    new_faces = []
    for f in temp.faces:
        try:
            nf = bm.faces.new([vert_map[v.index] for v in f.verts])
            nf.material_index = mat_idx
            nf.smooth = True
            new_faces.append(nf)
        except ValueError:
            pass
    temp.free()
    return new_faces


def create_roche_malefique_monolithe(coll, mats, rock_lib: list):
    """Dramatic jagged volcanic basalt crag built from sculpted angular boulders (zero smooth egg cone!)."""
    bm = bmesh.new()
    # Pick angular pointed/fractured rock meshes from roches_bibliotheque.glb
    if len(rock_lib) >= 5:
        f_main = append_rock_mesh(bm, rock_lib[min(4, len(rock_lib) - 1)], Vector((0.0, 0.0, -0.18)), Vector((1.05, 0.92, 2.05)), Euler((0.10, -0.14, 0.4)), mat_idx=0)
        f_sh1 = append_rock_mesh(bm, rock_lib[0], Vector((0.78, -0.35, -0.16)), Vector((0.78, 0.72, 1.15)), Euler((-0.14, 0.16, 2.2)), mat_idx=1)
        f_sh2 = append_rock_mesh(bm, rock_lib[min(5, len(rock_lib) - 1)], Vector((-0.72, 0.42, -0.14)), Vector((0.68, 0.74, 0.82)), Euler((0.08, 0.12, 4.1)), mat_idx=1)
        apply_box_uvs(bm, f_main, scale=2.5, smooth=True)
        apply_box_uvs(bm, f_sh1 + f_sh2, scale=2.2, smooth=True)
    else:
        bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
        apply_box_uvs(bm, list(bm.faces), scale=2.2, smooth=True)
    return finalize_mesh("Roche_Malefique_Monolithe", bm, [mats["rock_ember"], mats["rock_dark"]], coll)


def create_roche_malefique_plateau(coll, mats, rock_lib: list):
    """Wide sculpted volcanic boulder formation using roches_bibliotheque.glb with incandescent ember fissures."""
    bm = bmesh.new()
    if len(rock_lib) >= 2:
        f1 = append_rock_mesh(bm, rock_lib[0], Vector((0.0, 0.0, -0.08)), Vector((1.25, 1.15, 0.95)), Euler((0.04, -0.05, 0.3)), mat_idx=0)
        f2 = append_rock_mesh(bm, rock_lib[min(3, len(rock_lib) - 1)], Vector((0.95, 0.55, -0.10)), Vector((0.72, 0.68, 0.62)), Euler((-0.05, 0.08, 1.8)), mat_idx=1)
        f3 = append_rock_mesh(bm, rock_lib[min(6, len(rock_lib) - 1)], Vector((-0.88, -0.45, -0.10)), Vector((0.64, 0.70, 0.54)), Euler((0.06, 0.04, 3.6)), mat_idx=1)
        apply_box_uvs(bm, f1, scale=2.4, smooth=True)
        apply_box_uvs(bm, f2 + f3, scale=2.1, smooth=True)
    else:
        return create_roche_malefique_monolithe(coll, mats)
    return finalize_mesh("Roche_Malefique_Plateau", bm, [mats["rock_ember"], mats["rock_dark"]], coll)


def create_roche_eclats_amas(coll, mats, rock_lib: list):
    """Sculpted pure dark volcanic basalt boulder cluster (no glowing fissures — natural variety!)."""
    bm = bmesh.new()
    if len(rock_lib) >= 3:
        f1 = append_rock_mesh(bm, rock_lib[min(1, len(rock_lib) - 1)], Vector((0.0, 0.0, -0.08)), Vector((0.95, 0.90, 0.82)), Euler((0.02, 0.04, 0.8)), mat_idx=0)
        f2 = append_rock_mesh(bm, rock_lib[min(4, len(rock_lib) - 1)], Vector((-0.78, 0.48, -0.08)), Vector((0.62, 0.58, 0.52)), Euler((-0.04, 0.06, 2.4)), mat_idx=0)
        f3 = append_rock_mesh(bm, rock_lib[min(7, len(rock_lib) - 1)], Vector((0.72, -0.42, -0.08)), Vector((0.52, 0.56, 0.46)), Euler((0.05, -0.04, 4.1)), mat_idx=0)
        apply_box_uvs(bm, f1 + f2 + f3, scale=2.0, smooth=True)
    return finalize_mesh("Roche_Eclats_Amas", bm, [mats["rock_dark"]], coll)


# ==============================================================================
# EXPORT PIPELINE
# ==============================================================================
def export_glbs(objects_dict: dict[str, bpy.types.Object], only_names: set[str] | None = None) -> None:
    import shutil
    import tempfile
    import time

    GLB_LOCAL_DIR.mkdir(parents=True, exist_ok=True)
    GLB_GODOT_DIR.mkdir(parents=True, exist_ok=True)
    tmp_dir = Path(tempfile.mkdtemp(prefix="foret_glb_"))

    bpy.ops.object.select_all(action="DESELECT")
    for name, obj in objects_dict.items():
        if only_names and name not in only_names:
            continue
        saved_loc = obj.location.copy()
        obj.location = Vector((0.0, 0.0, 0.0))
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj

        slug = name.lower() + ".glb"
        tmp_path = tmp_dir / slug
        bpy.ops.export_scene.gltf(
            filepath=str(tmp_path),
            use_selection=True,
            export_format="GLB",
            export_apply=True,
            export_texcoords=True,
            export_normals=True,
            export_tangents=True,
            export_materials="EXPORT",
            export_image_format="AUTO",
        )
        for out_dir in (GLB_LOCAL_DIR, GLB_GODOT_DIR):
            dst = out_dir / slug
            for _attempt in range(8):
                try:
                    shutil.copy2(tmp_path, dst)
                    break
                except OSError:
                    time.sleep(0.25)
        obj.select_set(False)
        obj.location = saved_loc
        print(f"  Exported {slug} ({len(obj.data.polygons)} tris)")
    shutil.rmtree(tmp_dir, ignore_errors=True)


def layout_gallery(objects_dict: dict[str, bpy.types.Object]) -> None:
    rows = [
        ["Arbre_Macabre_Grand", "Arbre_Chene_Torture", "Arbre_Calcine_Fendu", "Arbre_Macabre_Moyen", "Arbre_Mort_Penche", "Sapin_Corrompu_Grand", "Sapin_Squelettique_Tordu"],
        ["Souche_Evidee_Dechiquetee", "Souche_Basse_Noueuse", "Tronc_Couche_Eclate", "Roche_Malefique_Monolithe", "Roche_Malefique_Plateau", "Roche_Eclats_Amas"],
        ["Arbuste_Mort_Tordu", "Ronces_Epineuses", "Tas_Feuilles_Mortes_01", "Nappe_Feuilles_Dispersees", "Feuilles_Mortes_Brindilles"],
    ]
    ys = [9.0, 0.5, -7.0]
    for y, names in zip(ys, rows):
        span = 6.5
        start_x = -0.5 * (len(names) - 1) * span
        for i, nm in enumerate(names):
            if nm in objects_dict:
                objects_dict[nm].location = Vector((start_x + i * span, y, 0.0))


def main() -> None:
    print("=== UPGRADE FORÊT MALÉFIQUE — DIABLO IV PBR PACK (18 ASSETS) ===")
    bpy.ops.wm.read_factory_settings(use_empty=True)

    coll = bpy.data.collections.new(COLLECTION_NAME)
    bpy.context.scene.collection.children.link(coll)

    mats = create_all_materials()
    rock_lib = load_rock_library_meshes()

    objects = {
        # 5 upgraded dead trees
        "Arbre_Macabre_Grand": create_arbre_macabre_grand(coll, mats),
        "Arbre_Macabre_Moyen": create_arbre_macabre_moyen(coll, mats),
        "Arbre_Mort_Penche": create_arbre_mort_penche(coll, mats),
        "Sapin_Corrompu_Grand": create_sapin_corrompu_grand(coll, mats),
        "Sapin_Squelettique_Tordu": create_sapin_squelettique_tordu(coll, mats),
        # 3 brand-new dead/corrupted trees & shrubs
        "Arbre_Chene_Torture": create_arbre_chene_torture(coll, mats),
        "Arbre_Calcine_Fendu": create_arbre_calcine_fendu(coll, mats),
        "Arbuste_Mort_Tordu": create_arbuste_mort_tordu(coll, mats),
        # Stumps, logs & brambles
        "Souche_Evidee_Dechiquetee": create_souche_evidee_dechiquetee(coll, mats),
        "Souche_Basse_Noueuse": create_souche_basse_noueuse(coll, mats),
        "Tronc_Couche_Eclate": create_tronc_couche_eclate(coll, mats),
        "Ronces_Epineuses": create_ronces_epineuses(coll, mats),
        # Rebuilt realistic dead leaves
        "Tas_Feuilles_Mortes_01": create_tas_feuilles_mortes_01(coll, mats),
        "Nappe_Feuilles_Dispersees": create_nappe_feuilles_dispersees(coll, mats),
        "Feuilles_Mortes_Brindilles": create_feuilles_mortes_brindilles(coll, mats),
        # Rebuilt volcanic basalt & ember rocks
        "Roche_Malefique_Monolithe": create_roche_malefique_monolithe(coll, mats, rock_lib),
        "Roche_Malefique_Plateau": create_roche_malefique_plateau(coll, mats, rock_lib),
        "Roche_Eclats_Amas": create_roche_eclats_amas(coll, mats, rock_lib),
    }

    layout_gallery(objects)
    only_env = os.environ.get("ONLY_EXPORT", "").strip()
    only_names = {s.strip() for s in only_env.split(",") if s.strip()} if only_env else None
    export_glbs(objects, only_names=only_names)

    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_OUT))
    print(f"Saved {BLEND_OUT}")
    print("UPGRADE_FORET_MALEFIQUE_COMPLETE")


if __name__ == "__main__":
    main()
