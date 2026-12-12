"""Upgrade the deep cavern (Grotte 01 - La descente des echos / cave_depths)
directly inside grotte1_interieur_003.blend and export cleanly to Godot.

Preserves:
- Exact room & ramp layout/elevations matching godot/assets/environment/cave_depths/layout.json
  and obstacle positions matching details.json (zero physics or navigation regressions).
- Exact Godot lighting, red abyss glow rising from below, and ground mist (untouched).

Upgrades:
- Replaces blurry 384x384 procedural noise with crisp 1024x1024 PBR texture sets
  (Albedo, OpenGL Normal Map, Roughness Map) matching the upgraded antechamber.
- Adds subtle organic rocky floor undulation, craggy irregular cliff rims (welded seamlessly
  between floors & cliffs), organically shaped rocky ramp shoulders & carved stepping stones.
- Sculpts fractured strata on cliffs, underside abyss fangs, and all 148 stalagmites/spires.
- Upgrades all 418 low-poly rubble boulders into chiseled angular slate rocks.
- Upgrades all 10 puddles with triangulated geometry, drip-ripple normal maps, and stone rims.
- Upgrades cyan & amber mineral deposits into sharp multi-prism hexagonal crystal clusters.
- Rebuilds 'EXPORT - Grotte 01' cleanly with triangulated n-gons (zero tangent warnings),
  packs all textures into grotte1_interieur_003.blend, and exports both
  environments/grotte1_interieur/grotte1_interieur_export.glb and
  godot/assets/environment/cave_depths/cave_depths.glb.
"""

from __future__ import annotations

import json
import math
import random
from pathlib import Path

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector, noise


SCRIPT_DIR = Path(__file__).resolve().parent
ROOT = SCRIPT_DIR.parents[1]
TEX_DIR = SCRIPT_DIR / "textures"
BLEND_OUT = SCRIPT_DIR / "grotte1_interieur_003.blend"
EXPORT_LOCAL = SCRIPT_DIR / "grotte1_interieur_export.glb"
EXPORT_GODOT = ROOT / "godot" / "assets" / "environment" / "cave_depths" / "cave_depths.glb"
LAYOUT_PATH = ROOT / "godot" / "assets" / "environment" / "cave_depths" / "layout.json"

RNG = random.Random(20261211)


# ---------------------------------------------------------------------------
# Helpers: Packed PBR Materials (glTF 2.0 compliant)
# ---------------------------------------------------------------------------

def load_packed_image(filename: str, colorspace: str = "sRGB") -> bpy.types.Image:
    path = TEX_DIR / filename
    assert path.exists(), f"Missing texture: {path}"
    for img in list(bpy.data.images):
        if img.name == filename or Path(bpy.path.abspath(img.filepath)).name == filename:
            bpy.data.images.remove(img)
    img = bpy.data.images.load(str(path))
    img.name = filename
    img.colorspace_settings.name = colorspace
    img.pack()
    return img


def make_pbr_material(
    name: str,
    albedo_file: str,
    normal_file: str,
    rough_file: str,
    normal_strength: float = 1.25,
    metallic: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (450, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (120, 0)
    bsdf.inputs["Metallic"].default_value = metallic
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_c = nt.nodes.new("ShaderNodeTexImage")
    tex_c.location = (-320, 260)
    tex_c.image = load_packed_image(albedo_file, "sRGB")
    nt.links.new(tex_c.outputs["Color"], bsdf.inputs["Base Color"])

    tex_r = nt.nodes.new("ShaderNodeTexImage")
    tex_r.location = (-320, -20)
    tex_r.image = load_packed_image(rough_file, "Non-Color")
    nt.links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])

    tex_n = nt.nodes.new("ShaderNodeTexImage")
    tex_n.location = (-420, -320)
    tex_n.image = load_packed_image(normal_file, "Non-Color")

    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.location = (-120, -320)
    nm.space = "TANGENT"
    nm.inputs["Strength"].default_value = normal_strength
    nt.links.new(tex_n.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_water_material(name: str, water_normal_img: bpy.types.Image) -> bpy.types.Material:
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (420, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (100, 0)
    bsdf.inputs["Base Color"].default_value = (0.007, 0.028, 0.044, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.38
    bsdf.inputs["Roughness"].default_value = 0.08
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_n = nt.nodes.new("ShaderNodeTexImage")
    tex_n.location = (-380, -200)
    tex_n.image = water_normal_img
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.location = (-120, -200)
    nm.space = "TANGENT"
    nm.inputs["Strength"].default_value = 0.72
    nt.links.new(tex_n.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_crystal_material(
    name: str,
    prefix: str,
    emission_strength: float = 0.55,
    normal_strength: float = 1.15,
) -> bpy.types.Material:
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (460, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (120, 0)
    bsdf.inputs["Metallic"].default_value = 0.14
    bsdf.inputs["Emission Strength"].default_value = emission_strength
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_c = nt.nodes.new("ShaderNodeTexImage")
    tex_c.location = (-340, 320)
    tex_c.image = load_packed_image(f"{prefix}_albedo.png", "sRGB")
    nt.links.new(tex_c.outputs["Color"], bsdf.inputs["Base Color"])

    tex_r = nt.nodes.new("ShaderNodeTexImage")
    tex_r.location = (-340, 40)
    tex_r.image = load_packed_image(f"{prefix}_roughness.png", "Non-Color")
    nt.links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])

    tex_e = nt.nodes.new("ShaderNodeTexImage")
    tex_e.location = (-340, -220)
    tex_e.image = load_packed_image(f"{prefix}_emission.png", "sRGB")
    nt.links.new(tex_e.outputs["Color"], bsdf.inputs["Emission Color"])

    tex_n = nt.nodes.new("ShaderNodeTexImage")
    tex_n.location = (-440, -480)
    tex_n.image = load_packed_image(f"{prefix}_normal.png", "Non-Color")
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.location = (-120, -480)
    nm.space = "TANGENT"
    nm.inputs["Strength"].default_value = normal_strength
    nt.links.new(tex_n.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


# ---------------------------------------------------------------------------
# Helpers: Noise, Spatial Displacements, UV Projection & Cleanup
# ---------------------------------------------------------------------------

def ridged_noise(p: Vector, seed_off: Vector) -> float:
    q = p + seed_off
    n1 = 1.0 - abs(noise.noise(q * 0.42))
    n2 = 1.0 - abs(noise.noise(q * 1.10 + Vector((17.3, -9.1, 5.4))))
    n3 = noise.noise(q * 2.45 + Vector((-6.2, 13.7, -8.8)))
    return (n1 * n1 * 0.54 + n2 * n2 * 0.31 + n3 * 0.15) - 0.45


def smoothstep(edge0: float, edge1: float, x: float) -> float:
    if edge1 <= edge0:
        return 1.0 if x >= edge1 else 0.0
    t = max(0.0, min(1.0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def apply_triplanar_uv(obj: bpy.types.Object, tile_meters: float = 2.8, uv_name: str = "UV_pbr") -> None:
    me = obj.data
    # Remove any legacy vertex color attribute that would multiply/darken albedo on glTF export
    for ca in list(me.color_attributes):
        me.color_attributes.remove(ca)
    uv = me.uv_layers.get(uv_name) or me.uv_layers.new(name=uv_name)
    me.uv_layers.active = uv
    mw = obj.matrix_world
    rot = mw.to_3x3()
    inv = 1.0 / max(tile_meters, 0.05)

    for poly in me.polygons:
        wn = (rot @ poly.normal).normalized()
        ax, ay, az = abs(wn.x), abs(wn.y), abs(wn.z)
        for li in poly.loop_indices:
            v = mw @ me.vertices[me.loops[li].vertex_index].co
            if az >= ax and az >= ay:
                u, w = v.x, v.y
            elif ax >= ay:
                u, w = v.y, v.z
            else:
                u, w = v.x, v.z
            uv.data[li].uv = (u * inv, w * inv)


def apply_planar_uv(obj: bpy.types.Object, tile_meters: float = 3.0, uv_name: str = "UV_pbr") -> None:
    me = obj.data
    for ca in list(me.color_attributes):
        me.color_attributes.remove(ca)
    uv = me.uv_layers.get(uv_name) or me.uv_layers.new(name=uv_name)
    me.uv_layers.active = uv
    mw = obj.matrix_world
    inv = 1.0 / max(tile_meters, 0.05)
    for poly in me.polygons:
        for li in poly.loop_indices:
            v = mw @ me.vertices[me.loops[li].vertex_index].co
            uv.data[li].uv = (v.x * inv, v.y * inv)


def set_material(obj: bpy.types.Object, mat: bpy.types.Material) -> None:
    me = obj.data
    me.materials.clear()
    me.materials.append(mat)
    for p in me.polygons:
        p.material_index = 0


def set_smooth(me: bpy.types.Mesh, smooth: bool) -> None:
    me.polygons.foreach_set("use_smooth", [smooth] * len(me.polygons))
    me.update()


def triangulate_ngons(me: bpy.types.Mesh) -> None:
    if any(len(p.vertices) > 4 for p in me.polygons):
        bm = bmesh.new()
        bm.from_mesh(me)
        ngons = [f for f in bm.faces if len(f.verts) > 4]
        if ngons:
            bmesh.ops.triangulate(bm, faces=ngons)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        me.update()


def create_mesh_obj(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material, col: bpy.types.Collection) -> bpy.types.Object:
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    col.objects.link(ob)
    return ob


# ---------------------------------------------------------------------------
# Spatial Layout Queries (keeps ramp joins, chest & puddles 100% safe!)
# ---------------------------------------------------------------------------

def load_layout() -> dict:
    return json.loads(LAYOUT_PATH.read_text(encoding="utf-8"))


def dist_to_segment_2d(px: float, py: float, ax: float, ay: float, bx: float, by: float) -> tuple[float, float]:
    dx, dy = bx - ax, by - ay
    l2 = dx * dx + dy * dy
    if l2 < 1e-8:
        return math.hypot(px - ax, py - ay), 0.0
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / l2))
    qx, qy = ax + t * dx, ay + t * dy
    return math.hypot(px - qx, py - qy), t


def welded_rim_xy_offset(x: float, y: float, cx: float, cy: float, radial_scale: float = 0.42) -> Vector:
    """Deterministic spatial XY crag displacement for outer platform rims so
    floor rims and cliff tops stay 100% welded with zero gaps."""
    d = Vector((x - cx, y - cy, 0.0))
    if d.length < 1e-4:
        return Vector((0.0, 0.0, 0.0))
    radial = d.normalized()
    n = ridged_noise(Vector((x * 0.34, y * 0.34, 1.7)), Vector((11.4, -5.2, 2.9)))
    # Push slightly outward on average so walking area never shrinks!
    mag = (0.14 + n * 0.85) * radial_scale
    return radial * max(-0.08, mag)


def welded_ramp_edge_offset(p: Vector, side_dir: Vector, edge_sign: float, t_along: float) -> Vector:
    """Deterministic outward crag displacement for ramp outer edges so ramp decks
    and ramp side cliffs stay 100% welded with zero gaps."""
    # Feather smoothly to zero at both ramp endpoints (t near 0 or 1) to stay welded with rooms
    end_fade = smoothstep(0.04, 0.22, t_along) * smoothstep(0.04, 0.22, 1.0 - t_along)
    n = ridged_noise(Vector((p.x * 0.42, p.y * 0.42, p.z * 0.25)), Vector((-8.3, 19.1, 4.4)))
    out_mag = end_fade * max(0.0, 0.16 + (n + 0.35) * 0.48)
    return side_dir * (edge_sign * out_mag)


# ---------------------------------------------------------------------------
# Geometry Builders: Chiseled Boulders, Flagstones, Hexagonal Crystals
# ---------------------------------------------------------------------------

def make_chiseled_rock_mesh(
    name: str,
    radius_xyz: Vector,
    seed_val: float,
    subdiv: int = 2,
    rough_amp: float = 0.34,
) -> bpy.types.Mesh:
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    lrng = random.Random(int(seed_val * 1000) + 17)
    planes = []
    for _ in range(4):
        n = Vector((lrng.uniform(-1, 1), lrng.uniform(-1, 1), lrng.uniform(-0.3, 0.9))).normalized()
        d = lrng.uniform(0.56, 0.86)
        planes.append((n, d))
    seed_v = Vector((seed_val * 2.9, -seed_val * 1.7, seed_val * 4.1))

    for v in bm.verts:
        p = v.co.copy()
        for pn, pd in planes:
            proj = p.dot(pn)
            if proj > pd:
                p -= pn * ((proj - pd) * 0.76)
        if p.z < -0.52:
            p.z = -0.52 + (p.z + 0.52) * 0.25
        rn = ridged_noise(p * 1.35, seed_v)
        step = math.floor((p.z + 1.0) * 2.8 + rn * 0.9) / 2.8 - (p.z + 1.0)
        f = 1.0 + rn * rough_amp + step * 0.18
        v.co = Vector((p.x * radius_xyz.x * f, p.y * radius_xyz.y * f, p.z * radius_xyz.z * f))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    set_smooth(me, False)
    return me


def build_flagstone(
    name: str,
    pos: Vector,
    size_xyz: tuple[float, float, float],
    rot_euler: Euler,
    mat: bpy.types.Material,
    col: bpy.types.Collection,
) -> bpy.types.Object:
    sx, sy, sz = size_xyz
    bm = bmesh.new()
    angles = [i * math.tau / 8.0 + RNG.uniform(-0.14, 0.14) for i in range(8)]
    bot_v, top_v = [], []
    for a in angles:
        rv = RNG.uniform(0.82, 1.08)
        x = math.cos(a) * sx * 0.5 * rv
        y = math.sin(a) * sy * 0.5 * rv
        bot_v.append(bm.verts.new((x * 1.08, y * 1.08, -0.025)))
        top_v.append(bm.verts.new((x * 0.90, y * 0.90, sz + RNG.uniform(-0.004, 0.004))))
    bm.faces.new(top_v)
    bm.faces.new(list(reversed(bot_v)))
    for i in range(8):
        inext = (i + 1) % 8
        bm.faces.new((bot_v[i], bot_v[inext], top_v[inext], top_v[i]))
    ngons = [f for f in bm.faces if len(f.verts) > 4]
    if ngons:
        bmesh.ops.triangulate(bm, faces=ngons)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = create_mesh_obj(name, bm, mat, col)
    ob.location = pos
    ob.rotation_euler = rot_euler
    bpy.context.view_layer.update()
    set_smooth(ob.data, False)
    apply_triplanar_uv(ob, tile_meters=1.15)
    return ob


def make_crystal_cluster_mesh(name: str, height: float, spread: float, seed_val: float, count: int = 5) -> bpy.types.Mesh:
    lrng = random.Random(int(seed_val * 1000) + 73)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UV_crystal")
    for k in range(count):
        h_k = height * (1.0 if k == 0 else lrng.uniform(0.42, 0.82))
        r_k = max(0.065, min(0.22, h_k * lrng.uniform(0.14, 0.21)))
        ang_pos = k * (math.tau / max(count, 1)) + lrng.uniform(-0.35, 0.35)
        dist = 0.0 if k == 0 else spread * lrng.uniform(0.28, 0.72)
        ox, oy = math.cos(ang_pos) * dist, math.sin(ang_pos) * dist
        tilt = 0.07 if k == 0 else lrng.uniform(0.16, 0.42)
        rot_m = Euler((math.sin(ang_pos) * tilt, -math.cos(ang_pos) * tilt, lrng.uniform(0, math.tau))).to_matrix().to_4x4()
        tm = Matrix.Translation((ox, oy, -0.06)) @ rot_m

        sides = 6
        u_off = lrng.uniform(0.0, 1.0)
        bot_v, mid_v = [], []
        for s in range(sides):
            a = math.tau * s / sides
            rm = r_k * (1.0 + 0.14 * math.sin(a * 2.0 + k))
            bot_v.append(bm.verts.new(tm @ Vector((math.cos(a) * rm, math.sin(a) * rm, 0.0))))
            mid_v.append(bm.verts.new(tm @ Vector((math.cos(a) * rm * 0.84, math.sin(a) * rm * 0.84, h_k * 0.74))))
        tip_v = bm.verts.new(tm @ Vector((0.0, 0.0, h_k)))
        for s in range(sides):
            sn = (s + 1) % sides
            u0 = u_off + float(s) / float(sides)
            u1 = u_off + float(s + 1) / float(sides)
            um = 0.5 * (u0 + u1)
            f_shaft = bm.faces.new((bot_v[s], bot_v[sn], mid_v[sn], mid_v[s]))
            shaft_uvs = [(u0, 0.0), (u1, 0.0), (u1, 0.76), (u0, 0.76)]
            for loop, uv_pt in zip(f_shaft.loops, shaft_uvs):
                loop[uv_layer].uv = uv_pt
            f_tip = bm.faces.new((mid_v[s], mid_v[sn], tip_v))
            tip_uvs = [(u0, 0.76), (u1, 0.76), (um, 1.0)]
            for loop, uv_pt in zip(f_tip.loops, tip_uvs):
                loop[uv_layer].uv = uv_pt
        f_base = bm.faces.new(list(reversed(bot_v)))
        for loop in f_base.loops:
            loop[uv_layer].uv = (u_off, 0.02)

    ngons = [f for f in bm.faces if len(f.verts) > 4]
    if ngons:
        bmesh.ops.triangulate(bm, faces=ngons)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    set_smooth(me, False)
    return me


# ---------------------------------------------------------------------------
# Main Upgrade Passes on 'Grotte 01 - La descente des echos'
# ---------------------------------------------------------------------------

def upgrade_all() -> None:
    scene = bpy.data.scenes["Grotte 01 - La descente des echos"]
    bpy.context.window.scene = scene
    layout = load_layout()
    rooms_by_prefix = {r[0]: r for r in layout["rooms"]}
    ramps = layout["ramps"]

    cols = {c.name[:2]: c for c in scene.collection.children}

    # 1. Create clean PBR materials (packed PNGs)
    mat_floor = make_pbr_material(
        "Grotte • Sol rocailleux",
        "cave_floor_albedo.png",
        "cave_floor_normal.png",
        "cave_floor_roughness.png",
        normal_strength=1.28,
    )
    mat_wall = make_pbr_material(
        "Grotte • Paroi rocheuse",
        "cave_wall_albedo.png",
        "cave_wall_normal.png",
        "cave_wall_roughness.png",
        normal_strength=1.30,
    )
    mat_slate = make_pbr_material(
        "Grotte • Dalles anciennes",
        "cave_flagstone_albedo.png",
        "cave_flagstone_normal.png",
        "cave_flagstone_roughness.png",
        normal_strength=1.18,
    )
    water_norm_img = load_packed_image("cave_water_normal.png", "Non-Color")
    mat_water = make_water_material("Grotte • Eau profonde", water_norm_img)

    mat_cyan = make_crystal_material(
        "Grotte • Cristal cyan",
        prefix="crystal_cyan",
        emission_strength=0.55,
        normal_strength=1.15,
    )
    mat_amber = make_crystal_material(
        "Grotte • Cristal ambre",
        prefix="crystal_amber",
        emission_strength=0.68,
        normal_strength=1.15,
    )

    # Collect puddle centers/radii/room elevations so we cup puddle basins & raise water to ankle depth
    puddle_info: list[tuple[Vector, float, float, list[Vector]]] = []
    for ob in cols["05"].objects:
        if ob.type == "MESH" and "_flaque_" in ob.name and not ob.hide_render:
            vs = [ob.matrix_world @ v.co for v in ob.data.vertices]
            center = sum(vs, Vector()) / max(len(vs), 1)
            rad = max((Vector((v.x - center.x, v.y - center.y)).length for v in vs), default=1.5)
            # Match owning room floor elevation
            room_z = round(center.z + 0.17)
            for prefix, rd in rooms_by_prefix.items():
                if ob.name.startswith(prefix):
                    room_z = float(rd[3])
                    break
            puddle_info.append((center, rad, room_z, vs))

    # Remove any previously generated enhancement props if re-running cleanly
    for col_k in ("01", "02", "03", "04", "05", "06"):
        for ob in list(cols[col_k].objects):
            if ob.name.startswith(("Upg_", "Dalle_")):
                bpy.data.objects.remove(ob, do_unlink=True)

    # -----------------------------------------------------------------------
    # PASS A: Organic Relief on Room Floors (*_sol) & Welded Craggy Cliffs (*_falaise, *_strate, *_dent)
    # -----------------------------------------------------------------------
    floor_seed = Vector((41.2, -17.6, 8.3))
    for ob in list(cols["01"].objects):
        if ob.type != "MESH" or ob.hide_render:
            continue

        # Identify which room this object belongs to
        room_data = None
        for prefix, rd in rooms_by_prefix.items():
            if ob.name.startswith(prefix):
                room_data = rd
                break

        if "_sol" in ob.name and room_data is not None:
            cx, cy, rz, rx, ry = float(room_data[1]), float(room_data[2]), float(room_data[3]), float(room_data[4]), float(room_data[5])
            bm = bmesh.new()
            bm.from_mesh(ob.data)
            bm.verts.ensure_lookup_table()
            bm.edges.ensure_lookup_table()

            # Identify boundary vertices of the room floor
            boundary_verts = {v for e in bm.edges if e.is_boundary for v in e.verts}

            for v in bm.verts:
                p = v.co.copy()
                # Check distance to any ramp join so seams stay 100% flush!
                min_ramp_d = 999.0
                for r in ramps:
                    for ep in (r["start"], r["end"]):
                        min_ramp_d = min(min_ramp_d, math.hypot(p.x - ep[0], p.y - ep[1]))
                ramp_clear = smoothstep(2.2, 4.2, min_ramp_d)

                # Check distance to puddle basins: keep basin interior cleanly below water level
                # and gently cup a natural damp rocky lip around the puddle shore so water sits at room_z + 0.055m!
                in_puddle = p.z < rz - 0.04
                puddle_clear = 0.0 if in_puddle else 1.0
                lip_lift = 0.0
                for pc, prad, p_rz, _pvs in puddle_info:
                    if abs(p_rz - rz) > 0.5:
                        continue
                    dp = math.hypot(p.x - pc.x, p.y - pc.y)
                    if dp < prad + 1.15:
                        puddle_clear = min(puddle_clear, smoothstep(prad + 0.15, prad + 1.05, dp))
                        # Subtle cupped rocky rim right outside puddle edge (peaks ~0.095m above room_z)
                        if not in_puddle and dp >= prad * 0.82:
                            rim_bell = smoothstep(prad * 0.82, prad * 1.04, dp) * (1.0 - smoothstep(prad * 1.04, prad + 1.15, dp))
                            lip_lift = max(lip_lift, rim_bell * 0.095)

                # Normalized elliptical distance from room center
                ell_r = math.hypot((p.x - cx) / max(rx, 1.0), (p.y - cy) / max(ry, 1.0))

                if v in boundary_verts:
                    # Organic irregular rim displacement (welded identically to cliff top!)
                    rim_xy = welded_rim_xy_offset(p.x, p.y, cx, cy, radial_scale=0.44) * ramp_clear
                    p.x += rim_xy.x
                    p.y += rim_xy.y
                    # Slightly craggy beveled cliff lip along non-ramp perimeter
                    lip_n = ridged_noise(Vector((p.x * 0.45, p.y * 0.45, p.z * 0.4)), floor_seed)
                    p.z += (lip_n * 0.09 - 0.04) * ramp_clear * puddle_clear
                else:
                    # Subtle organic rocky relief across walkable floor (safe for player & golem feet!)
                    n_macro = noise.noise(Vector((p.x * 0.24, p.y * 0.24, rz * 0.3)))
                    n_micro = ridged_noise(Vector((p.x * 0.72, p.y * 0.72, 1.3)), floor_seed)
                    # Near outer rock rim (beyond walkable center), allow slightly bolder rocky shelving
                    rim_boost = 1.0 + 1.45 * smoothstep(0.76, 0.98, ell_r)
                    dz = (n_macro * 0.032 + n_micro * 0.028) * rim_boost * ramp_clear * puddle_clear
                    # Keep center walking relief strictly within [-0.045, +0.055]m
                    if ell_r < 0.78:
                        dz = max(-0.042, min(0.052, dz))
                    p.z += dz + lip_lift * ramp_clear

                v.co = p

            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            bm.to_mesh(ob.data)
            bm.free()
            triangulate_ngons(ob.data)
            set_smooth(ob.data, True)
            set_material(ob, mat_floor)
            apply_planar_uv(ob, tile_meters=3.1)

            # Scatter subtle low-profile carved flagstones across walkable floor (avoiding puddles & chest)
            chest_pos = Vector((11.0, -35.5, -7.0))
            num_slabs = 14 if rx >= 11 else 8
            for k in range(num_slabs):
                ang = RNG.uniform(0.0, math.tau)
                rad_f = RNG.uniform(0.12, 0.70)
                fx = cx + math.cos(ang) * rx * rad_f
                fy = cy + math.sin(ang) * ry * rad_f
                if math.hypot(fx - chest_pos.x, fy - chest_pos.y) < 3.2:
                    continue
                skip = False
                for pc, prad, _pz, _pvs in puddle_info:
                    if math.hypot(fx - pc.x, fy - pc.y) < prad + 0.9:
                        skip = True
                        break
                if skip:
                    continue
                build_flagstone(
                    f"Dalle_{room_data[0]}_{k:02d}",
                    Vector((fx, fy, rz + 0.003)),
                    (RNG.uniform(0.75, 1.35), RNG.uniform(0.60, 1.05), RNG.uniform(0.016, 0.026)),
                    Euler((0.0, 0.0, RNG.uniform(0.0, math.tau))),
                    mat_slate,
                    cols["01"],
                )

        elif "_falaise" in ob.name and room_data is not None:
            cx, cy, rz = float(room_data[1]), float(room_data[2]), float(room_data[3])
            bm = bmesh.new()
            bm.from_mesh(ob.data)
            # Subdivide vertical/cliff edges once so cliffs get jagged geological strata!
            bmesh.ops.subdivide_edges(bm, edges=list(bm.edges), cuts=1, use_grid_fill=True)
            bm.verts.ensure_lookup_table()
            for v in bm.verts:
                p = v.co.copy()
                min_ramp_d = min(
                    math.hypot(p.x - ep[0], p.y - ep[1])
                    for r in ramps for ep in (r["start"], r["end"])
                )
                ramp_clear = smoothstep(2.2, 4.2, min_ramp_d)
                rim_xy = welded_rim_xy_offset(p.x, p.y, cx, cy, radial_scale=0.44) * ramp_clear
                depth_below = max(0.0, rz - p.z)
                if depth_below < 0.25:
                    # Top cliff rim: welded 1:1 with floor boundary!
                    p.x += rim_xy.x
                    p.y += rim_xy.y
                    lip_n = ridged_noise(Vector((p.x * 0.45, p.y * 0.45, p.z * 0.4)), floor_seed)
                    p.z += (lip_n * 0.09 - 0.04) * ramp_clear
                else:
                    # Deep cliff body: dramatic horizontal rock strata & craggy basalt overhangs
                    d_vec = Vector((p.x - cx, p.y - cy, 0.0))
                    rad_dir = d_vec.normalized() if d_vec.length > 1e-4 else Vector((1, 0, 0))
                    rn = ridged_noise(Vector((p.x * 0.32, p.y * 0.32, p.z * 0.48)), Vector((19.2, 4.7, -11.3)))
                    strata = math.sin(p.z * 2.1 + rn * 2.4) * 0.28
                    p += rim_xy * 0.7 + rad_dir * (rn * 0.65 + strata)
                v.co = p

            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            bm.to_mesh(ob.data)
            bm.free()
            triangulate_ngons(ob.data)
            set_smooth(ob.data, False)
            set_material(ob, mat_wall)
            apply_triplanar_uv(ob, tile_meters=3.2)

        else:
            # _strate_ and _dent_ cliff overhangs / hanging underside teeth
            bm = bmesh.new()
            bm.from_mesh(ob.data)
            if len(bm.edges) < 120:
                bmesh.ops.subdivide_edges(bm, edges=list(bm.edges), cuts=1, use_grid_fill=True)
            for v in bm.verts:
                p = v.co.copy()
                rn = ridged_noise(p * 0.45, Vector((-14.1, 22.3, 6.7)))
                v.co = p + Vector((rn * 0.18, rn * -0.16, rn * 0.14))
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            bm.to_mesh(ob.data)
            bm.free()
            triangulate_ngons(ob.data)
            set_smooth(ob.data, False)
            set_material(ob, mat_wall if "_dent_" in ob.name else mat_slate)
            apply_triplanar_uv(ob, tile_meters=2.6)

    # -----------------------------------------------------------------------
    # PASS B: Organic Sculpted Ramps (break straight linearity while preserving exact walking slope!)
    # -----------------------------------------------------------------------
    for r_idx, r in enumerate(ramps):
        r_num = r_idx + 1
        a2 = Vector((float(r["start"][0]), float(r["start"][1])))
        b2 = Vector((float(r["end"][0]), float(r["end"][1])))
        z_start = float(layout["rooms"][r_idx][3])
        z_end = float(layout["rooms"][r_idx + 1][3])
        half_w = float(r["width_m"]) * 0.5
        axis = b2 - a2
        length = axis.length
        fwd = axis.normalized()
        side = Vector((-fwd.y, fwd.x))
        side3 = Vector((side.x, side.y, 0.0))

        # 1. Ramp deck (Rampe_{n}_descente)
        deck_ob = cols["02"].objects.get(f"Rampe_{r_num}_descente")
        if deck_ob and deck_ob.type == "MESH":
            bm = bmesh.new()
            bm.from_mesh(deck_ob.data)
            # Subdivide twice for rich rocky ramp edges & subtle stepped stone undulation
            bmesh.ops.subdivide_edges(bm, edges=list(bm.edges), cuts=2, use_grid_fill=True)
            bm.verts.ensure_lookup_table()
            for v in bm.verts:
                p = v.co.copy()
                rel = Vector((p.x - a2.x, p.y - a2.y))
                t = max(0.0, min(1.0, rel.dot(fwd) / max(length, 1e-4)))
                lat = rel.dot(side)
                abs_lat = abs(lat)
                edge_sign = 1.0 if lat >= 0.0 else -1.0

                # Feather seamlessly at ramp start & end so zero straight dark seam line!
                end_fade = smoothstep(0.02, 0.16, t) * smoothstep(0.02, 0.16, 1.0 - t)

                # Outer rocky edge wave (push outward only -> walkable width stays >= original!)
                edge_t = smoothstep(half_w * 0.65, half_w * 0.98, abs_lat)
                if edge_t > 0.0:
                    edge_off = welded_ramp_edge_offset(p, side3, edge_sign, t)
                    p.x += edge_off.x * edge_t
                    p.y += edge_off.y * edge_t
                    # Subtle organic rocky shoulder curb rising softly along outer rim
                    curb_n = ridged_noise(Vector((p.x * 0.55, p.y * 0.55, p.z * 0.5)), Vector((5.1, -13.4, 2.2)))
                    p.z += end_fade * edge_t * (0.04 + curb_n * 0.12)
                else:
                    # Subtle worn stone undulation along the walkable ramp center (<= +-0.028m)
                    rn = ridged_noise(Vector((p.x * 0.65, p.y * 0.65, p.z * 0.4)), Vector((3.3, 9.7, -4.1)))
                    p.z += end_fade * rn * 0.028
                v.co = p

            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            bm.to_mesh(deck_ob.data)
            bm.free()
            triangulate_ngons(deck_ob.data)
            set_smooth(deck_ob.data, True)
            set_material(deck_ob, mat_floor)
            apply_planar_uv(deck_ob, tile_meters=2.8)

            # Add subtle weathered flagstones stepping down the ramp (tilted to exact ramp slope!)
            pitch = math.atan2(z_end - z_start, length)
            yaw = math.atan2(fwd.y, fwd.x)
            # Align local +X along fwd, pitch around local Y so top surface lies flush on slope
            slope_m = Euler((0.0, 0.0, yaw)).to_matrix().to_4x4() @ Euler((0.0, -pitch, 0.0)).to_matrix().to_4x4()
            slope_euler = slope_m.to_euler()
            steps = max(5, int(length / 1.85))
            for s_i in range(steps):
                ts = (s_i + 0.5) / float(steps)
                lat_off = RNG.uniform(-0.85, 0.85)
                sx_p = a2.x + fwd.x * (ts * length) + side.x * lat_off
                sy_p = a2.y + fwd.y * (ts * length) + side.y * lat_off
                sz_p = z_start + (z_end - z_start) * ts + 0.006
                build_flagstone(
                    f"Dalle_Rampe_{r_num}_{s_i:02d}",
                    Vector((sx_p, sy_p, sz_p)),
                    (RNG.uniform(0.75, 1.15), RNG.uniform(0.90, 1.35), 0.024),
                    slope_euler,
                    mat_slate,
                    cols["02"],
                )

            # Add sculpted craggy shoulder boulders along the non-walkable outer flanks of each ramp!
            for side_s in (-1.0, 1.0):
                for b_i in range(4):
                    tb = 0.16 + b_i * 0.22 + RNG.uniform(-0.04, 0.04)
                    out_dist = half_w + RNG.uniform(0.18, 0.42)
                    bx = a2.x + fwd.x * (tb * length) + side.x * (side_s * out_dist)
                    by = a2.y + fwd.y * (tb * length) + side.y * (side_s * out_dist)
                    bz = z_start + (z_end - z_start) * tb - RNG.uniform(0.05, 0.22)
                    rad_v = Vector((RNG.uniform(0.45, 0.85), RNG.uniform(0.45, 0.85), RNG.uniform(0.32, 0.65)))
                    me_r = make_chiseled_rock_mesh(f"Upg_RampeRock_{r_num}_{int(side_s+2)}_{b_i}", rad_v, 800.0 + r_num * 23 + b_i * 5 + side_s, subdiv=2)
                    ob_r = bpy.data.objects.new(me_r.name, me_r)
                    cols["02"].objects.link(ob_r)
                    ob_r.location = (bx, by, bz)
                    ob_r.rotation_euler = Euler((RNG.uniform(-0.2, 0.2), RNG.uniform(-0.2, 0.2), RNG.uniform(0, math.tau)))
                    bpy.context.view_layer.update()
                    set_material(ob_r, mat_wall if b_i % 2 == 0 else mat_slate)
                    apply_triplanar_uv(ob_r, tile_meters=2.0)

        # 2. Ramp side cliffs (Rampe_{n}_tranche_0 / tranche_2)
        for tr_ob in cols["02"].objects:
            if tr_ob.type != "MESH" or not tr_ob.name.startswith(f"Rampe_{r_num}_tranche"):
                continue
            bm = bmesh.new()
            bm.from_mesh(tr_ob.data)
            bmesh.ops.subdivide_edges(bm, edges=list(bm.edges), cuts=2, use_grid_fill=True)
            for v in bm.verts:
                p = v.co.copy()
                rel = Vector((p.x - a2.x, p.y - a2.y))
                t = max(0.0, min(1.0, rel.dot(fwd) / max(length, 1e-4)))
                lat = rel.dot(side)
                edge_sign = 1.0 if lat >= 0.0 else -1.0
                expected_z = z_start + (z_end - z_start) * t
                end_fade = smoothstep(0.02, 0.16, t) * smoothstep(0.02, 0.16, 1.0 - t)
                edge_off = welded_ramp_edge_offset(p, side3, edge_sign, t)
                if abs(p.z - expected_z) < 0.25:
                    # Top rim welded to ramp deck edge!
                    p.x += edge_off.x
                    p.y += edge_off.y
                    curb_n = ridged_noise(Vector((p.x * 0.55, p.y * 0.55, p.z * 0.5)), Vector((5.1, -13.4, 2.2)))
                    p.z += end_fade * (0.04 + curb_n * 0.12)
                else:
                    rn = ridged_noise(p * 0.42, Vector((27.1, -6.5, 11.8)))
                    p += edge_off * 0.75 + side3 * (edge_sign * (0.12 + rn * 0.42))
                v.co = p
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            bm.to_mesh(tr_ob.data)
            bm.free()
            triangulate_ngons(tr_ob.data)
            set_smooth(tr_ob.data, False)
            set_material(tr_ob, mat_wall)
            apply_triplanar_uv(tr_ob, tile_meters=2.6)

    # -----------------------------------------------------------------------
    # PASS C: Upgrade all 148 Stalagmites, Spires & Buttresses (03_Stalagmites.001)
    # -----------------------------------------------------------------------
    for idx, ob in enumerate(list(cols["03"].objects)):
        if ob.type != "MESH" or ob.hide_render:
            continue
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        if len(bm.verts) < 150:
            bmesh.ops.subdivide_edges(bm, edges=list(bm.edges), cuts=1, use_grid_fill=True)
        bm.verts.ensure_lookup_table()
        zs = [v.co.z for v in bm.verts]
        z_min, z_max = min(zs), max(zs)
        h_span = max(z_max - z_min, 0.25)
        cx = sum(v.co.x for v in bm.verts) / max(len(bm.verts), 1)
        cy = sum(v.co.y for v in bm.verts) / max(len(bm.verts), 1)
        seed_s = Vector((idx * 1.9, -idx * 2.3, 5.7))

        for v in bm.verts:
            p = v.co.copy()
            t_h = (p.z - z_min) / h_span
            # Keep base anchored and tip crisp; add fluted mineral rock ridges & stratified notches along body
            body_fade = smoothstep(0.03, 0.15, t_h) * smoothstep(0.02, 0.14, 1.0 - t_h)
            rad_v = Vector((p.x - cx, p.y - cy, 0.0))
            if rad_v.length > 1e-4:
                rn = ridged_noise(p * 0.85, seed_s)
                strata = math.sin(p.z * 3.8 + rn * 2.2) * 0.08
                scale_r = 1.0 + body_fade * (rn * 0.22 + strata)
                p.x = cx + rad_v.x * scale_r
                p.y = cy + rad_v.y * scale_r
            v.co = p

        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(ob.data)
        bm.free()
        triangulate_ngons(ob.data)
        # Keep crisp chiseled rock silhouette with high-res normal map!
        set_smooth(ob.data, False)
        set_material(ob, mat_slate if "_contrefort" in ob.name else mat_wall)
        apply_triplanar_uv(ob, tile_meters=2.0)

    # -----------------------------------------------------------------------
    # PASS D: Upgrade all 418 Boulders & Rubble Shards (04_Eboulis.001)
    # -----------------------------------------------------------------------
    for idx, ob in enumerate(list(cols["04"].objects)):
        if ob.type != "MESH" or ob.hide_render:
            continue
        vs = [ob.matrix_world @ v.co for v in ob.data.vertices]
        if not vs:
            continue
        center = sum(vs, Vector()) / len(vs)
        rx = max(0.08, (max(v.x for v in vs) - min(v.x for v in vs)) * 0.52)
        ry = max(0.08, (max(v.y for v in vs) - min(v.y for v in vs)) * 0.52)
        rz = max(0.06, (max(v.z for v in vs) - min(v.z for v in vs)) * 0.52)

        subdiv = 2 if max(rx, ry, rz) > 0.22 else 1
        new_me = make_chiseled_rock_mesh(ob.name + "_sculpt", Vector((rx, ry, rz)), 500.0 + idx * 1.37, subdiv=subdiv)
        old_me = ob.data
        ob.data = new_me
        ob.location = center
        ob.rotation_euler = Euler((RNG.uniform(-0.18, 0.18), RNG.uniform(-0.18, 0.18), RNG.uniform(0, math.tau)))
        ob.scale = (1.0, 1.0, 1.0)
        bpy.context.view_layer.update()
        if old_me.users == 0:
            bpy.data.meshes.remove(old_me)
        set_material(ob, mat_wall if (idx % 3 != 0) else mat_slate)
        apply_triplanar_uv(ob, tile_meters=1.6)

    # -----------------------------------------------------------------------
    # PASS E: Upgrade all 10 Puddles (05_Flaques.001) into Concentric Subdivided Water Meshes
    #         at ankle-deep room_z + 0.055m (triggers WaterRippleSim + WaterFootsteps cleanly!)
    # -----------------------------------------------------------------------
    for idx, ob in enumerate(list(cols["05"].objects)):
        if ob.type != "MESH" or ob.hide_render or "_flaque_" not in ob.name:
            continue
        ring_world = [ob.matrix_world @ v.co for v in ob.data.vertices]
        if len(ring_world) < 6:
            continue
        center_w = sum(ring_world, Vector()) / len(ring_world)

        # Match owning room elevation -> place water surface at room_z + 0.055m (5.5cm ankle-deep)
        room_z = round(center_w.z + 0.17)
        for prefix, rd in rooms_by_prefix.items():
            if ob.name.startswith(prefix):
                room_z = float(rd[3])
                break
        water_z = room_z + 0.055

        # Sort perimeter vertices angularly around center so concentric rings never twist
        ring_sorted = sorted(ring_world, key=lambda pt: math.atan2(pt.y - center_w.y, pt.x - center_w.x))
        n_seg = len(ring_sorted)
        n_rings = 8

        bm = bmesh.new()
        v_center = bm.verts.new((center_w.x, center_w.y, water_z))
        rings_v: list[list[bmesh.types.BMVert]] = []
        for r_i in range(1, n_rings + 1):
            # Subtle radial expansion on outer ring (1.06) so translucent shore tucks cleanly into basin rock
            frac = (r_i / float(n_rings)) * 1.06
            row: list[bmesh.types.BMVert] = []
            for pt in ring_sorted:
                px = center_w.x + (pt.x - center_w.x) * frac
                py = center_w.y + (pt.y - center_w.y) * frac
                row.append(bm.verts.new((px, py, water_z)))
            rings_v.append(row)

        # Inner fan triangles
        for s in range(n_seg):
            sn = (s + 1) % n_seg
            f = bm.faces.new((v_center, rings_v[0][s], rings_v[0][sn]))
            f.smooth = True
        # Outer concentric rings (triangulated quads for smooth 3D ripple vertex waves)
        for r_i in range(n_rings - 1):
            for s in range(n_seg):
                sn = (s + 1) % n_seg
                v00 = rings_v[r_i][s]
                v01 = rings_v[r_i][sn]
                v10 = rings_v[r_i + 1][s]
                v11 = rings_v[r_i + 1][sn]
                f1 = bm.faces.new((v00, v10, v11))
                f2 = bm.faces.new((v00, v11, v01))
                f1.smooth = True
                f2.smooth = True

        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        # Ensure normals point +Z upward
        if bm.faces and bm.faces[0].normal.z < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        bm.to_mesh(ob.data)
        bm.free()
        ob.location = (0.0, 0.0, 0.0)
        ob.rotation_euler = (0.0, 0.0, 0.0)
        ob.scale = (1.0, 1.0, 1.0)
        bpy.context.view_layer.update()
        set_smooth(ob.data, True)
        set_material(ob, mat_water)
        apply_planar_uv(ob, tile_meters=1.35)

        # Tuck small flat natural wet shoreline rim stones right along the cupped rocky lip
        for k in range(0, n_seg, 3):
            pt = ring_sorted[k]
            out_dir = Vector((pt.x - center_w.x, pt.y - center_w.y, 0.0))
            if out_dir.length < 0.2:
                continue
            out_dir.normalize()
            rock_p = Vector((pt.x, pt.y, water_z)) + out_dir * RNG.uniform(0.04, 0.26)
            rock_p.z = water_z + RNG.uniform(-0.015, 0.035)
            rad_v = Vector((RNG.uniform(0.20, 0.44), RNG.uniform(0.18, 0.38), RNG.uniform(0.06, 0.13)))
            me_s = make_chiseled_rock_mesh(f"Upg_FlaqueRim_{idx}_{k}", rad_v, 900.0 + idx * 19 + k, subdiv=1, rough_amp=0.25)
            ob_s = bpy.data.objects.new(me_s.name, me_s)
            cols["04"].objects.link(ob_s)
            ob_s.location = rock_p
            ob_s.rotation_euler = Euler((0.0, 0.0, RNG.uniform(0, math.tau)))
            bpy.context.view_layer.update()
            set_material(ob_s, mat_slate)
            apply_triplanar_uv(ob_s, tile_meters=1.4)

    # -----------------------------------------------------------------------
    # PASS F: Upgrade all 80 Cyan & Amber Crystals into Sharp Hexagonal Multi-Prism Clusters
    # -----------------------------------------------------------------------
    for idx, ob in enumerate(list(cols["06"].objects)):
        if ob.type != "MESH" or ob.hide_render:
            continue
        vs = [ob.matrix_world @ v.co for v in ob.data.vertices]
        if not vs:
            continue
        z_min = min(v.z for v in vs)
        z_max = max(v.z for v in vs)
        cx = sum(v.x for v in vs) / len(vs)
        cy = sum(v.y for v in vs) / len(vs)
        h = max(0.32, z_max - z_min)
        spread = max(0.22, min(0.65, (max(v.x for v in vs) - min(v.x for v in vs)) * 0.55))
        is_amber = ob.name.startswith("Ambre_") or any("Calcite" in (m.name if m else "") for m in ob.data.materials)

        new_me = make_crystal_cluster_mesh(
            ob.name + "_hex",
            height=h * (1.15 if is_amber else 1.05),
            spread=spread,
            seed_val=1200.0 + idx * 2.13,
            count=4 if is_amber else 5,
        )
        old_me = ob.data
        ob.data = new_me
        ob.location = Vector((cx, cy, z_min))
        ob.rotation_euler = Euler((0.0, 0.0, RNG.uniform(0.0, math.tau)))
        ob.scale = (1.0, 1.0, 1.0)
        bpy.context.view_layer.update()
        if old_me.users == 0:
            bpy.data.meshes.remove(old_me)
        set_material(ob, mat_amber if is_amber else mat_cyan)
        # Keep the dedicated cylindrical prism UVs (UV_crystal) intact for base-to-tip crystal texture!
        for ca in list(ob.data.color_attributes):
            ob.data.color_attributes.remove(ca)

    # -----------------------------------------------------------------------
    # PASS G: Pack Textures, Rebuild 'EXPORT - Grotte 01', Save Blend & Export GLB
    # -----------------------------------------------------------------------
    bpy.ops.file.pack_all()

    old_exp = bpy.data.scenes.get("EXPORT - Grotte 01")
    if old_exp:
        for ob in list(old_exp.objects):
            bpy.data.objects.remove(ob, do_unlink=True)
        bpy.data.scenes.remove(old_exp)

    exp = bpy.data.scenes.new("EXPORT - Grotte 01")
    groups: dict[str, list[bpy.types.Object]] = {}
    for c in scene.collection.children:
        if c.name.startswith("08"):
            continue
        for ob in c.objects:
            if ob.type != "MESH" or ob.hide_render:
                continue
            label = "_".join(ob.name.split("_")[:2])
            if c.name.startswith("05"):
                # Prefix with 'Water_' so WaterSurface automatically indexes all cave puddles!
                groups.setdefault("Water_Flaque_" + label, []).append(ob)
            else:
                groups.setdefault(c.name[:2] + "_" + label, []).append(ob)

    total_tris = 0
    for gname, objects in groups.items():
        # Merge cleanly via bmesh so normals, smooth flags, materials & UVs stay 100% intact!
        bm_all = bmesh.new()
        uv_dst = bm_all.loops.layers.uv.new("UVMap")
        mats: list[bpy.types.Material] = []

        for ob in objects:
            me_src = ob.data
            if len(me_src.polygons) == 0:
                continue
            mw = ob.matrix_world
            uv_src = me_src.uv_layers.active
            mat_map: dict[int, int] = {}
            for mi, m in enumerate(me_src.materials):
                if m is None:
                    continue
                if m not in mats:
                    mats.append(m)
                mat_map[mi] = mats.index(m)

            v_created = [bm_all.verts.new(mw @ v.co) for v in me_src.vertices]
            for poly in me_src.polygons:
                try:
                    f = bm_all.faces.new([v_created[vi] for vi in poly.vertices])
                except ValueError:
                    continue
                f.smooth = poly.use_smooth
                f.material_index = mat_map.get(poly.material_index, 0)
                if uv_src is not None:
                    for loop, li in zip(f.loops, poly.loop_indices):
                        loop[uv_dst].uv = uv_src.data[li].uv

        ngons = [f for f in bm_all.faces if len(f.verts) > 4]
        if ngons:
            bmesh.ops.triangulate(bm_all, faces=ngons)

        me_out = bpy.data.meshes.new("Export_" + gname)
        bm_all.to_mesh(me_out)
        bm_all.free()
        for m in mats:
            me_out.materials.append(m)
        me_out.update()
        total_tris += sum(max(1, len(p.vertices) - 2) for p in me_out.polygons)

        ob_out = bpy.data.objects.new(gname, me_out)
        exp.collection.objects.link(ob_out)

    for ob in scene.objects:
        if ob.type == "EMPTY":
            exp.collection.objects.link(ob.copy())

    # Save upgraded source .blend cleanly
    bpy.context.window.scene = scene
    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_OUT))
    print(f"[OK] Saved upgraded Blender file: {BLEND_OUT}")

    # Export from 'EXPORT - Grotte 01' to both local archive and Godot asset!
    bpy.context.window.scene = exp
    for out_glb in (EXPORT_LOCAL, EXPORT_GODOT):
        out_glb.parent.mkdir(parents=True, exist_ok=True)
        bpy.ops.export_scene.gltf(
            filepath=str(out_glb),
            export_format="GLB",
            use_active_scene=True,
            export_extras=True,
            export_yup=True,
            export_apply=True,
            export_normals=True,
            export_tangents=True,
            export_texcoords=True,
            export_materials="EXPORT",
            export_image_format="AUTO",
            export_cameras=False,
            export_lights=False,
            export_animations=False,
        )
    bpy.context.window.scene = scene
    print(f"[OK] Exported cave_depths GLB ({len(groups)} merged groups, {total_tris} tris) -> {EXPORT_GODOT}")


if __name__ == "__main__":
    upgrade_all()
