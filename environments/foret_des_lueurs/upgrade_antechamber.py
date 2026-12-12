"""Upgrade the Cave Antechamber (Grotte du Premier Echo) inside Grotte_Premier_Echo.blend:
- Replaces flat untextured low-poly geometry with organically sculpted cavern vault,
  rocky archways (front & rear), detailed strata boulders, fluted stalactites/stalagmites,
  multi-prism glowing crystal clusters, beveled ritual flagstones, and a 3D weathered
  wooden warning signpost with hanging lantern and stone cairn.
- Applies full PBR materials (Albedo, OpenGL Normal, Roughness) with packed PNG textures
  and clean triplanar / planar UVs.
- Preserves Echo_Fond-col (required by cave_room.gd / cave_depths_validation.gd) and
  existing chest/lid/relic collections in Grotte_Premier_Echo.blend.
- Exports Grotte / 01 Roche et chemin cleanly to godot/assets/environment/world/cave_interior.glb
  and renders a Blender preview verification image.
"""

from __future__ import annotations

import math
import random
from pathlib import Path

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector, noise


SCRIPT_DIR = Path(__file__).resolve().parent
ROOT = SCRIPT_DIR.parents[1]
TEX_DIR = SCRIPT_DIR / "textures"
BLEND_OUT = SCRIPT_DIR / "Grotte_Premier_Echo.blend"
GLB_OUT = ROOT / "godot" / "assets" / "environment" / "world" / "cave_interior.glb"
PREVIEW_OUT = SCRIPT_DIR / "antechamber_blender_preview.png"

RNG = random.Random(202612)


# ---------------------------------------------------------------------------
# Helpers: Images & glTF-clean PBR Materials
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
    normal_strength: float = 1.15,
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

    # Albedo (directly connected to Base Color for clean glTF 2.0 export)
    tex_col = nt.nodes.new("ShaderNodeTexImage")
    tex_col.location = (-320, 260)
    tex_col.image = load_packed_image(albedo_file, "sRGB")
    nt.links.new(tex_col.outputs["Color"], bsdf.inputs["Base Color"])

    # Roughness (Non-Color directly to Roughness)
    tex_r = nt.nodes.new("ShaderNodeTexImage")
    tex_r.location = (-320, -20)
    tex_r.image = load_packed_image(rough_file, "Non-Color")
    nt.links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])

    # Normal Map (Non-Color -> Normal Map -> Normal)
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


def make_crystal_material(name: str, prefix: str = "crystal_cyan") -> bpy.types.Material:
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (460, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (120, 0)
    bsdf.inputs["Metallic"].default_value = 0.14
    bsdf.inputs["Emission Strength"].default_value = 0.65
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
    nm.inputs["Strength"].default_value = 1.15
    nt.links.new(tex_n.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_simple_material(
    name: str,
    color: tuple[float, float, float],
    metallic: float = 0.0,
    roughness: float = 0.6,
    emission_color: tuple[float, float, float] | None = None,
    emission_strength: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (340, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (40, 0)
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission_color is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission_color, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


# ---------------------------------------------------------------------------
# Helpers: UV Projection, Noise & Mesh Construction
# ---------------------------------------------------------------------------

def apply_triplanar_uv(obj: bpy.types.Object, tile_meters: float = 2.4, uv_name: str = "UVMap") -> None:
    me = obj.data
    uv_layer = me.uv_layers.get(uv_name) or me.uv_layers.new(name=uv_name)
    me.uv_layers.active = uv_layer
    mw = obj.matrix_world
    rot = mw.to_3x3()
    inv_scale = 1.0 / max(tile_meters, 0.05)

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
            uv_layer.data[li].uv = (u * inv_scale, w * inv_scale)


def smooth_mesh(mesh: bpy.types.Mesh, smooth: bool = True) -> None:
    mesh.polygons.foreach_set("use_smooth", [smooth] * len(mesh.polygons))
    mesh.update()


def ridged_noise(p: Vector, seed_offset: Vector) -> float:
    q = p + seed_offset
    n1 = 1.0 - abs(noise.noise(q * 0.45))
    n2 = 1.0 - abs(noise.noise(q * 1.15 + Vector((13.7, -5.2, 8.1))))
    n3 = noise.noise(q * 2.6 + Vector((-4.1, 19.3, -7.4)))
    return (n1 * n1 * 0.55 + n2 * n2 * 0.30 + n3 * 0.15) - 0.45


def create_mesh_object(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material, col: bpy.types.Collection) -> bpy.types.Object:
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    obj = bpy.data.objects.new(name, me)
    col.objects.link(obj)
    return obj


# ---------------------------------------------------------------------------
# Cavern Vault Profile
# ---------------------------------------------------------------------------

PROFILES = [
    (-3.4, 3.2, 4.7),
    (-2.0, 3.6, 5.2),
    (0.0, 4.3, 5.9),
    (3.0, 5.2, 6.7),
    (6.5, 5.6, 6.9),
    (10.0, 5.1, 6.2),
    (12.2, 4.3, 5.4),
    (13.9, 3.6, 4.9),
]


def sample_profile(y: float) -> tuple[float, float]:
    if y <= PROFILES[0][0]:
        return PROFILES[0][1], PROFILES[0][2]
    if y >= PROFILES[-1][0]:
        return PROFILES[-1][1], PROFILES[-1][2]
    for (ya, wa, ha), (yb, wb, hb) in zip(PROFILES, PROFILES[1:]):
        if ya <= y <= yb:
            t = (y - ya) / (yb - ya)
            # Smoothstep interpolation for natural arching
            s = t * t * (3.0 - 2.0 * t)
            return wa + (wb - wa) * s, ha + (hb - ha) * s
    return 4.5, 6.0


def build_vault(col: bpy.types.Collection, mat_wall: bpy.types.Material) -> bpy.types.Object:
    """High-detail organically displaced natural cavern vault with inward-facing normals."""
    ny = 36
    na = 34
    y_min, y_max = -3.4, 13.9

    bm = bmesh.new()
    grid: list[list[bmesh.types.BMVert]] = []
    seed = Vector((7.3, -11.4, 3.9))

    for j in range(ny + 1):
        ty = j / ny
        y = y_min + (y_max - y_min) * ty
        w, h = sample_profile(y)
        ring: list[bmesh.types.BMVert] = []

        # Keep end rims clean near y_min and y_max so archways join solidly
        end_fade = min(1.0, (y - y_min) / 1.1, (y_max - y) / 1.1)
        end_fade = max(0.25, end_fade)

        for i in range(na + 1):
            # Angle from slightly below floor (-0.12 rad) to (pi + 0.12 rad) so skirt sinks into floor
            a = -0.10 + (math.pi + 0.20) * (i / na)
            bx = math.cos(a) * w
            bz = math.sin(a) * h
            base = Vector((bx, y, bz))

            # Horizontal geological stratification + multi-octave ridged crags
            strata = math.sin(bz * 2.3 + noise.noise(base * 0.35) * 2.0) * 0.16
            crag = ridged_noise(base * 0.55, seed) * 0.62
            # Subtle vaulted ribs every ~3.2m along Y for dramatic cave perspective!
            rib = math.cos(y * 1.85 + math.sin(a * 2.0) * 0.5) * 0.18
            disp = (crag + strata + rib) * end_fade

            # Displace along radial direction (positive = inward/outward)
            radial = Vector((bx / max(w, 0.1), 0.0, max(bz, 0.0) / max(h, 0.1)))
            if radial.length > 1e-4:
                radial.normalize()
            pos = base + radial * disp
            # Prevent bottom skirt from protruding into walkable center
            if pos.z < 0.8 and abs(pos.x) < 2.9:
                pos.x = math.copysign(2.9, pos.x if pos.x != 0 else 1.0)
            ring.append(bm.verts.new(pos))
        grid.append(ring)

    bm.verts.ensure_lookup_table()
    for j in range(ny):
        for i in range(na):
            v00 = grid[j][i]
            v10 = grid[j + 1][i]
            v11 = grid[j + 1][i + 1]
            v01 = grid[j][i + 1]
            # Winding order: inward-facing normals pointing toward cave center axis (0, y, 1.5)
            f = bm.faces.new((v00, v10, v11, v01))
            f.smooth = True

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # Verify inward orientation: face at top center should have normal.z < 0
    avg_dot = 0.0
    for f in bm.faces:
        c = f.calc_center_median()
        to_inside = Vector((0.0, c.y, 1.5)) - c
        avg_dot += f.normal.dot(to_inside)
    if avg_dot < 0.0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)

    obj = create_mesh_object("Echo_Voute-col", bm, mat_wall, col)
    smooth_mesh(obj.data, True)
    apply_triplanar_uv(obj, tile_meters=2.6)
    return obj


def build_floor(col: bpy.types.Collection, mat_floor: bpy.types.Material) -> bpy.types.Object:
    """Subdivided rocky cavern floor: flat at Z=0 along walkable corridor (|x|<=2.25)
    for rock-solid player footing, gently rising into rocky cavern edges beyond |x|>2.25."""
    nx, ny = 28, 42
    x_min, x_max = -6.0, 6.0
    y_min, y_max = -3.6, 14.3
    z_bot = -0.55

    bm = bmesh.new()
    top_grid: list[list[bmesh.types.BMVert]] = []
    seed = Vector((31.2, -7.8, 12.1))

    for j in range(ny + 1):
        y = y_min + (y_max - y_min) * (j / ny)
        row: list[bmesh.types.BMVert] = []
        for i in range(nx + 1):
            x = x_min + (x_max - x_min) * (i / nx)
            ax = abs(x)
            if ax <= 2.30:
                z = 0.0
            else:
                # Smoothly rise along the rocky cave edges beneath the strata boulders
                t = min(1.0, (ax - 2.30) / 2.2)
                s = t * t * (3.0 - 2.0 * t)
                n = ridged_noise(Vector((x * 0.75, y * 0.75, 0.0)), seed)
                z = max(0.0, s * (0.28 + 0.34 * (n + 0.45)))
            row.append(bm.verts.new((x, y, z)))
        top_grid.append(row)

    for j in range(ny):
        for i in range(nx):
            f = bm.faces.new((top_grid[j][i], top_grid[j][i + 1], top_grid[j + 1][i + 1], top_grid[j + 1][i]))
            f.smooth = True

    # Add solid bottom & outer rim skirt so collider is cleanly thick
    b00 = bm.verts.new((x_min, y_min, z_bot))
    b10 = bm.verts.new((x_max, y_min, z_bot))
    b11 = bm.verts.new((x_max, y_max, z_bot))
    b01 = bm.verts.new((x_min, y_max, z_bot))
    bm.faces.new((b00, b01, b11, b10))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = create_mesh_object("Echo_Sol-col", bm, mat_floor, col)
    smooth_mesh(obj.data, True)

    # Clean planar top UV mapping
    me = obj.data
    uv = me.uv_layers.new(name="UVMap")
    me.uv_layers.active = uv
    tile = 2.35
    for poly in me.polygons:
        for li in poly.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            uv.data[li].uv = (v.x / tile, v.y / tile)
    return obj


def build_sculpted_rock(
    name: str,
    location: Vector,
    scale: Vector,
    rotation: Euler,
    mat: bpy.types.Material,
    col: bpy.types.Collection,
    subdiv: int = 3,
    roughness_amp: float = 0.36,
    strata_flatten: float = 0.24,
    seed_val: float = 0.0,
) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    seed_v = Vector((seed_val * 3.7, seed_val * -2.1, seed_val * 5.3))

    # Generate 5 deterministic angular cleavage planes to chisel away pillowy roundness
    local_rng = random.Random(int(seed_val * 1000) + 41)
    planes = []
    for _ in range(5):
        n = Vector((local_rng.uniform(-1, 1), local_rng.uniform(-1, 1), local_rng.uniform(-0.35, 0.9))).normalized()
        d = local_rng.uniform(0.58, 0.88)
        planes.append((n, d))

    for v in bm.verts:
        p = v.co.copy()
        # Chisel flat-ish fractured rock facets along cleavage planes
        for pn, pd in planes:
            proj = p.dot(pn)
            if proj > pd:
                p -= pn * ((proj - pd) * 0.78)
        # Flatten underside so boulders sit solidly in the ground
        if p.z < -0.52:
            p.z = -0.52 + (p.z + 0.52) * 0.25
        # Sharp stepped geological ledges + ridged crags
        r_n = ridged_noise(p * 1.45, seed_v)
        ledge = math.floor((p.z + 1.0) * 3.2 + r_n * 1.1) / 3.2 - (p.z + 1.0)
        factor = 1.0 + r_n * roughness_amp + ledge * strata_flatten
        v.co = Vector((p.x * scale.x * factor, p.y * scale.y * factor, p.z * scale.z * factor))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = create_mesh_object(name, bm, mat, col)
    obj.location = location
    obj.rotation_euler = rotation
    bpy.context.view_layer.update()
    # Flat-shaded macro facets + normal map micro-relief gives crisp chiseled slate look
    smooth_mesh(obj.data, False)
    apply_triplanar_uv(obj, tile_meters=1.9)
    return obj


def build_rear_fond_placeholder(col: bpy.types.Collection, mat_wall: bpy.types.Material) -> bpy.types.Object:
    """Keep Echo_Fond-col (hidden by cave_room.gd, checked by cave_depths_validation.gd)."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((8.0, 0.4, 6.2, 1.0)))
    obj = create_mesh_object("Echo_Fond-col", bm, mat_wall, col)
    obj.location = (0.0, 13.7, 2.9)
    bpy.context.view_layer.update()
    apply_triplanar_uv(obj, tile_meters=2.6)
    return obj


def build_sculpted_archway(
    prefix: str,
    y_center: float,
    opening_half_w: float,
    opening_h: float,
    col: bpy.types.Collection,
    mat_wall: bpy.types.Material,
    mat_slate: bpy.types.Material,
    include_col_suffix: bool = True,
) -> list[bpy.types.Object]:
    """Sculpted craggy natural cavern rock archway framing the rear depths entrance or forest exit."""
    objs: list[bpy.types.Object] = []
    suf = "-col" if include_col_suffix else ""

    # Left & right jagged rock jamb pillars (stacked overlapping crags)
    for side in (-1.0, 1.0):
        for k, (z_off, sx, sy, sz) in enumerate([
            (0.95, 1.15, 0.95, 1.25),
            (2.25, 1.08, 0.88, 1.15),
            (3.45, 1.25, 0.95, 1.10),
            (4.55, 1.45, 0.90, 1.15),
        ]):
            # Slight inward lean at the top to form a natural rock arch
            arch_in = 0.35 if k >= 2 else 0.0
            x_pos = side * (opening_half_w + 0.95 - arch_in)
            rot = Euler((RNG.uniform(-0.14, 0.14), RNG.uniform(-0.18, 0.18), RNG.uniform(-0.4, 0.4)))
            mat = mat_wall if k % 2 == 0 else mat_slate
            o = build_sculpted_rock(
                f"{prefix}_Pilier{suf}",
                Vector((x_pos, y_center + RNG.uniform(-0.22, 0.18), z_off)),
                Vector((sx, sy, sz)),
                rot,
                mat,
                col,
                subdiv=3,
                roughness_amp=0.30,
                strata_flatten=0.18,
                seed_val=100.0 + y_center * 3.0 + side * 11.0 + k * 5.7,
            )
            objs.append(o)

    # Massive overhanging rock lintel stones spanning the arch top
    for k, (x_off, z_off, sx, sy, sz) in enumerate([
        (-1.15, opening_h + 0.65, 1.25, 0.95, 0.88),
        (0.0, opening_h + 0.85, 1.55, 1.05, 0.92),
        (1.15, opening_h + 0.65, 1.25, 0.95, 0.88),
        (0.0, opening_h + 1.75, 2.85, 0.95, 1.10),
    ]):
        rot = Euler((RNG.uniform(-0.10, 0.10), RNG.uniform(-0.12, 0.12), RNG.uniform(-0.25, 0.25)))
        o = build_sculpted_rock(
            f"{prefix}_Linteau{suf}",
            Vector((x_off, y_center + RNG.uniform(-0.18, 0.18), z_off)),
            Vector((sx, sy, sz)),
            rot,
            mat_wall if k != 1 else mat_slate,
            col,
            subdiv=3,
            roughness_amp=0.28,
            strata_flatten=0.20,
            seed_val=240.0 + y_center * 2.0 + k * 7.3,
        )
        objs.append(o)

    return objs


def build_stalactite(
    name: str,
    top_pos: Vector,
    length: float,
    base_radius: float,
    pointing_down: bool,
    mat: bpy.types.Material,
    col: bpy.types.Collection,
    seed_val: float,
) -> bpy.types.Object:
    """Multi-ring fluted natural cave stalactite or stalagmite."""
    rings = 8
    segs = 10
    bm = bmesh.new()
    sign = -1.0 if pointing_down else 1.0
    ring_verts: list[list[bmesh.types.BMVert]] = []

    for r in range(rings):
        t = r / float(rings)  # 0 at base, approaching 1 near tip
        # Natural concave taper + fluted mineral ridges
        rad = base_radius * math.pow(1.0 - t, 1.22) * (1.0 + 0.14 * math.sin(t * math.pi * 3.0 + seed_val))
        z = sign * (t * length)
        # Slight natural drip curve
        cx = math.sin(t * 2.4 + seed_val) * 0.03 * length
        cy = math.cos(t * 2.1 - seed_val) * 0.03 * length
        row: list[bmesh.types.BMVert] = []
        for s in range(segs):
            a = math.tau * s / segs
            flute = 1.0 + 0.18 * math.sin(a * 4.0 + seed_val) + 0.10 * math.cos(a * 3.0 - t * 4.0)
            row.append(bm.verts.new((cx + math.cos(a) * rad * flute, cy + math.sin(a) * rad * flute, z)))
        ring_verts.append(row)

    tip = bm.verts.new((
        math.sin(2.4 + seed_val) * 0.035 * length,
        math.cos(2.1 - seed_val) * 0.035 * length,
        sign * length,
    ))

    for r in range(rings - 1):
        for s in range(segs):
            sn = (s + 1) % segs
            if pointing_down:
                f = bm.faces.new((ring_verts[r][s], ring_verts[r + 1][s], ring_verts[r + 1][sn], ring_verts[r][sn]))
            else:
                f = bm.faces.new((ring_verts[r][s], ring_verts[r][sn], ring_verts[r + 1][sn], ring_verts[r + 1][s]))
            f.smooth = True

    for s in range(segs):
        sn = (s + 1) % segs
        if pointing_down:
            f = bm.faces.new((ring_verts[-1][s], tip, ring_verts[-1][sn]))
        else:
            f = bm.faces.new((ring_verts[-1][s], ring_verts[-1][sn], tip))
        f.smooth = True

    # Cap base and triangulate n-gons so glTF tangent generation succeeds cleanly
    bm.faces.new(ring_verts[0] if pointing_down else list(reversed(ring_verts[0])))
    ngons = [f for f in bm.faces if len(f.verts) > 4]
    if ngons:
        bmesh.ops.triangulate(bm, faces=ngons)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = create_mesh_object(name, bm, mat, col)
    obj.location = top_pos
    bpy.context.view_layer.update()
    smooth_mesh(obj.data, True)
    apply_triplanar_uv(obj, tile_meters=1.2)
    return obj


def build_crystal_cluster(
    name: str,
    base_pos: Vector,
    tilt_dir_x: float,
    mat_crystal: bpy.types.Material,
    mat_socket: bpy.types.Material,
    col: bpy.types.Collection,
    scale_mult: float = 1.0,
    seed_val: float = 0.0,
) -> list[bpy.types.Object]:
    """Hexagonal multi-prism glowing cave crystal cluster seated in a dark mineral rock base."""
    objs: list[bpy.types.Object] = []
    # Dark mineral socket stone
    socket = build_sculpted_rock(
        f"{name}_Socle",
        base_pos + Vector((0.0, 0.0, 0.04)),
        Vector((0.32 * scale_mult, 0.34 * scale_mult, 0.16 * scale_mult)),
        Euler((0.0, 0.0, RNG.uniform(0.0, math.tau))),
        mat_socket,
        col,
        subdiv=2,
        roughness_amp=0.25,
        seed_val=seed_val + 9.0,
    )
    objs.append(socket)

    # 6 hexagonal crystal prisms fanning outward organically with clean cylindrical UVs
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    prism_specs = [
        (0.0, 0.0, 0.68, 0.095, 0.06, 0.08 * tilt_dir_x),
        (0.11 * tilt_dir_x, 0.08, 0.50, 0.075, -0.18, 0.28 * tilt_dir_x),
        (-0.08 * tilt_dir_x, -0.10, 0.44, 0.070, 0.24, -0.22 * tilt_dir_x),
        (0.06 * tilt_dir_x, -0.12, 0.36, 0.062, 0.32, 0.18 * tilt_dir_x),
        (-0.10 * tilt_dir_x, 0.09, 0.32, 0.055, -0.28, -0.26 * tilt_dir_x),
        (0.16 * tilt_dir_x, -0.02, 0.26, 0.048, 0.10, 0.44 * tilt_dir_x),
    ]
    for idx, (ox, oy, h, rad, rx, ry) in enumerate(prism_specs):
        h_s = h * scale_mult * RNG.uniform(0.88, 1.15)
        r_s = rad * scale_mult
        sides = 6
        u_off = RNG.uniform(0.0, 1.0)
        rot_m = Euler((rx + RNG.uniform(-0.08, 0.08), ry + RNG.uniform(-0.08, 0.08), RNG.uniform(0.0, math.tau))).to_matrix().to_4x4()
        trans_m = Matrix.Translation((ox * scale_mult, oy * scale_mult, -0.04)) @ rot_m

        bot_v = []
        mid_v = []
        for s in range(sides):
            a = math.tau * s / sides
            # Slightly asymmetric hexagonal cross-section like natural quartz
            r_mod = r_s * (1.0 + 0.14 * math.sin(a * 2.0 + idx))
            bot_v.append(bm.verts.new(trans_m @ Vector((math.cos(a) * r_mod, math.sin(a) * r_mod, 0.0))))
            mid_v.append(bm.verts.new(trans_m @ Vector((math.cos(a) * r_mod * 0.86, math.sin(a) * r_mod * 0.86, h_s * 0.76))))
        tip_v = bm.verts.new(trans_m @ Vector((0.0, 0.0, h_s)))

        for s in range(sides):
            sn = (s + 1) % sides
            u0 = u_off + float(s) / float(sides)
            u1 = u_off + float(s + 1) / float(sides)
            um = 0.5 * (u0 + u1)
            f_shaft = bm.faces.new((bot_v[s], bot_v[sn], mid_v[sn], mid_v[s]))
            for loop, uv_pt in zip(f_shaft.loops, [(u0, 0.0), (u1, 0.0), (u1, 0.76), (u0, 0.76)]):
                loop[uv_layer].uv = uv_pt
            f_tip = bm.faces.new((mid_v[s], mid_v[sn], tip_v))
            for loop, uv_pt in zip(f_tip.loops, [(u0, 0.76), (u1, 0.76), (um, 1.0)]):
                loop[uv_layer].uv = uv_pt
        f_base = bm.faces.new(list(reversed(bot_v)))
        for loop in f_base.loops:
            loop[uv_layer].uv = (u_off, 0.02)

    ngons = [f for f in bm.faces if len(f.verts) > 4]
    if ngons:
        bmesh.ops.triangulate(bm, faces=ngons)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    crystal_obj = create_mesh_object(name, bm, mat_crystal, col)
    crystal_obj.location = base_pos
    bpy.context.view_layer.update()
    # Keep crystals sharp-faceted with dedicated base-to-tip prism UVs!
    smooth_mesh(crystal_obj.data, False)
    objs.append(crystal_obj)
    return objs


def build_flagstone(
    name: str,
    location: Vector,
    size: tuple[float, float, float],
    rot_z: float,
    mat: bpy.types.Material,
    col: bpy.types.Collection,
) -> bpy.types.Object:
    """Slightly irregular beveled stone slab embedded smoothly into the cavern floor."""
    sx, sy, sz = size
    bm = bmesh.new()
    # Octagonal irregular slab footprint
    angles = [i * math.tau / 8.0 + RNG.uniform(-0.12, 0.12) for i in range(8)]
    bot_v = []
    top_v = []
    for a in angles:
        r_var = RNG.uniform(0.84, 1.06)
        x = math.cos(a) * (sx * 0.5) * r_var
        y = math.sin(a) * (sy * 0.5) * r_var
        bot_v.append(bm.verts.new((x * 1.06, y * 1.06, -0.02)))
        top_v.append(bm.verts.new((x * 0.92, y * 0.92, sz + RNG.uniform(-0.004, 0.004))))

    bm.faces.new(top_v)
    bm.faces.new(list(reversed(bot_v)))
    for i in range(8):
        inext = (i + 1) % 8
        bm.faces.new((bot_v[i], bot_v[inext], top_v[inext], top_v[i]))

    ngons = [f for f in bm.faces if len(f.verts) > 4]
    if ngons:
        bmesh.ops.triangulate(bm, faces=ngons)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = create_mesh_object(name, bm, mat, col)
    obj.location = location
    obj.rotation_euler = Euler((0.0, 0.0, rot_z))
    bpy.context.view_layer.update()
    smooth_mesh(obj.data, False)
    apply_triplanar_uv(obj, tile_meters=1.4)
    return obj


def build_warning_signpost(
    location: Vector,
    yaw_rad: float,
    col: bpy.types.Collection,
    mat_wood: bpy.types.Material,
    mat_sign_face: bpy.types.Material,
    mat_iron: bpy.types.Material,
    mat_lantern: bpy.types.Material,
    mat_stone: bpy.types.Material,
) -> list[bpy.types.Object]:
    """Crafted 3D weathered medieval wooden warning signpost:
    - Rough-hewn vertical timber post anchored in a small stone cairn
    - Beveled weathered oak signboard with dedicated cleanly UV-mapped front face
    - Sloped wooden rain-cap rooflet + diagonal brace + wrought-iron corner brackets
    - Iron hook arm + small hanging cage lantern glowing softly above the inscription.
    Local front faces -Y (toward the incoming player at Y=-1.2).
    """
    objs: list[bpy.types.Object] = []
    root_m = Matrix.Translation(location) @ Euler((0.0, 0.0, yaw_rad)).to_matrix().to_4x4()

    def add_box(
        name: str,
        local_pos: Vector,
        dims: tuple[float, float, float],
        mat: bpy.types.Material,
        local_rot: Euler = Euler((0.0, 0.0, 0.0)),
        bevel_w: float = 0.008,
    ) -> bpy.types.Object:
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((*dims, 1.0)))
        if bevel_w > 0.0:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel_w, segments=2, affect="EDGES")
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        obj = create_mesh_object(name, bm, mat, col)
        obj.matrix_world = root_m @ Matrix.Translation(local_pos) @ local_rot.to_matrix().to_4x4()
        bpy.context.view_layer.update()
        apply_triplanar_uv(obj, tile_meters=0.9)
        objs.append(obj)
        return obj

    # 1. Main vertical timber post (with collision suffix so player walks around it cleanly)
    add_box("Echo_Ecriteau_Poteau-col", Vector((0.0, 0.04, 1.08)), (0.14, 0.14, 2.18), mat_wood, bevel_w=0.012)
    # Subtle rear support strut
    add_box("Echo_Ecriteau_Jambe", Vector((0.0, 0.24, 0.42)), (0.09, 0.09, 0.92), mat_wood, Euler((0.46, 0.0, 0.0)), bevel_w=0.008)

    # 2. Wooden signboard body (back + thick plank sides) + dedicated cleanly UV-mapped front face
    board_w, board_h, board_t = 1.06, 1.06, 0.075
    board_z = 1.48
    board_tilt = Euler((-0.05, 0.02, 0.0))  # Tiny organic aged tilt!
    board_m = root_m @ Matrix.Translation((0.0, -0.045, board_z)) @ board_tilt.to_matrix().to_4x4()

    # Back & edges frame box
    bm_b = bmesh.new()
    bmesh.ops.create_cube(bm_b, size=1.0, matrix=Matrix.Diagonal((board_w, board_t, board_h, 1.0)))
    bmesh.ops.bevel(bm_b, geom=list(bm_b.edges), offset=0.01, segments=2, affect="EDGES")
    bmesh.ops.recalc_face_normals(bm_b, faces=bm_b.faces)
    board_body = create_mesh_object("Echo_Ecriteau_Panneau-col", bm_b, mat_wood, col)
    board_body.matrix_world = board_m
    bpy.context.view_layer.update()
    apply_triplanar_uv(board_body, tile_meters=1.0)
    objs.append(board_body)

    # Dedicated front plaque with exact [0..1] planar UVs mapped to cave_sign_albedo/normal/roughness!
    bm_f = bmesh.new()
    hw = (board_w - 0.02) * 0.5
    hh = (board_h - 0.02) * 0.5
    y_front = -board_t * 0.5 - 0.003
    # Front face normal should point along local -Y!
    # Looking from -Y toward +Y: left is -X, right is +X, bottom is -Z, top is +Z!
    # Check cross product of (v1-v0) x (v2-v0):
    # v0=(-hw, y, -hh), v1=(+hw, y, -hh), v2=(+hw, y, +hh), v3=(-hw, y, +hh)
    # (v1-v0) = (+2hw, 0, 0); (v2-v0) = (+2hw, 0, +2hh)
    # (+X) x (+Z) = -Y! That points EXACTLY along -Y (outward toward the player)!
    v0 = bm_f.verts.new((-hw, y_front, -hh))
    v1 = bm_f.verts.new((+hw, y_front, -hh))
    v2 = bm_f.verts.new((+hw, y_front, +hh))
    v3 = bm_f.verts.new((-hw, y_front, +hh))
    bm_f.faces.new((v0, v1, v2, v3))

    face_obj = create_mesh_object("Echo_Ecriteau_Inscription", bm_f, mat_sign_face, col)
    face_obj.matrix_world = board_m
    bpy.context.view_layer.update()

    # Exact UVs: left (-hw) -> u=0, right (+hw) -> u=1, bottom (-hh) -> v=0, top (+hh) -> v=1
    me_f = face_obj.data
    uv_f = me_f.uv_layers.new(name="UVMap")
    me_f.uv_layers.active = uv_f
    uv_coords = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    for li, uv_pt in enumerate(uv_coords):
        uv_f.data[li].uv = uv_pt
    objs.append(face_obj)

    # 3. Sloped weathered timber rain-cap rooflet atop the signboard
    add_box(
        "Echo_Ecriteau_Toit",
        Vector((0.0, -0.04, board_z + board_h * 0.5 + 0.065)),
        (board_w + 0.18, 0.28, 0.055),
        mat_wood,
        Euler((0.18, 0.02, 0.0)),
        bevel_w=0.008,
    )

    # 4. Wrought-iron mounting straps around post & board edges
    for z_strap in (board_z - 0.30, board_z + 0.30):
        add_box("Echo_Ecriteau_Ferrure", Vector((0.0, 0.04, z_strap)), (0.17, 0.17, 0.045), mat_iron, bevel_w=0.004)

    # 5. Wrought-iron lantern arm extending from upper-left side (toward path) + hanging warm lantern
    arm_x = -0.40
    arm_z = 2.10
    add_box("Echo_Ecriteau_Potence", Vector((arm_x * 0.62, -0.02, arm_z)), (0.68, 0.036, 0.036), mat_iron, bevel_w=0.003)
    add_box("Echo_Ecriteau_Renfort", Vector((arm_x * 0.35, -0.02, arm_z - 0.14)), (0.028, 0.028, 0.36), mat_iron, Euler((0.0, 0.78, 0.0)), bevel_w=0.002)

    # Hanging chain link + lantern cap + base + 4 vertical cage bars + glowing amber core
    lx, ly, lz = -0.68, -0.04, 1.80
    add_box("Echo_Lanterne_Chaine", Vector((lx, ly, lz + 0.21)), (0.02, 0.02, 0.16), mat_iron, bevel_w=0.002)
    add_box("Echo_Lanterne_Chapeau", Vector((lx, ly, lz + 0.11)), (0.17, 0.17, 0.045), mat_iron, bevel_w=0.006)
    add_box("Echo_Lanterne_Base", Vector((lx, ly, lz - 0.12)), (0.16, 0.16, 0.04), mat_iron, bevel_w=0.005)
    for cx in (-0.065, 0.065):
        for cy in (-0.065, 0.065):
            add_box("Echo_Lanterne_Barreau", Vector((lx + cx, ly + cy, lz)), (0.016, 0.016, 0.22), mat_iron, bevel_w=0.002)

    # Emissive lantern glass core
    bm_l = bmesh.new()
    bmesh.ops.create_cone(bm_l, cap_ends=True, cap_tris=False, segments=8, radius1=0.052, radius2=0.062, depth=0.19)
    lantern_core = create_mesh_object("Echo_Lanterne_Flamme", bm_l, mat_lantern, col)
    lantern_core.matrix_world = root_m @ Matrix.Translation((lx, ly, lz))
    bpy.context.view_layer.update()
    smooth_mesh(lantern_core.data, True)
    objs.append(lantern_core)

    # 6. Small piled stone cairn anchoring the base of the wooden post into the cavern floor
    cairn_specs = [
        (Vector((0.20, -0.10, 0.08)), Vector((0.24, 0.22, 0.14))),
        (Vector((-0.18, -0.14, 0.09)), Vector((0.22, 0.20, 0.15))),
        (Vector((0.14, 0.22, 0.10)), Vector((0.26, 0.22, 0.16))),
        (Vector((-0.22, 0.15, 0.08)), Vector((0.23, 0.24, 0.13))),
        (Vector((0.02, -0.22, 0.06)), Vector((0.20, 0.18, 0.11))),
        (Vector((0.08, 0.02, 0.20)), Vector((0.18, 0.16, 0.10))),
    ]
    for k, (lp, sc) in enumerate(cairn_specs):
        wp = root_m @ lp
        o = build_sculpted_rock(
            f"Echo_Ecriteau_Cairn_{k}",
            wp,
            sc,
            Euler((RNG.uniform(-0.2, 0.2), RNG.uniform(-0.2, 0.2), RNG.uniform(0.0, math.tau))),
            mat_stone,
            col,
            subdiv=2,
            roughness_amp=0.26,
            seed_val=700.0 + k * 4.3,
        )
        objs.append(o)

    return objs


# ---------------------------------------------------------------------------
# Main Scene Assembly, Preview Render & Clean GLB Export
# ---------------------------------------------------------------------------

def clear_collection(col: bpy.types.Collection) -> None:
    for obj in list(col.objects):
        data = obj.data
        bpy.data.objects.remove(obj, do_unlink=True)
        if data and data.users == 0 and isinstance(data, bpy.types.Mesh):
            bpy.data.meshes.remove(data)


def build_all() -> None:
    scene = bpy.data.scenes.get("Grotte • Premier Écho") or bpy.context.scene
    bpy.context.window.scene = scene

    room_col = bpy.data.collections.get("Grotte / 01 Roche et chemin")
    if room_col is None:
        room_col = bpy.data.collections.new("Grotte / 01 Roche et chemin")
        scene.collection.children.link(room_col)

    clear_collection(room_col)

    # Create all glTF-clean PBR materials with packed PNGs
    mat_wall = make_pbr_material(
        "Écho • Paroi rocheuse",
        "cave_wall_albedo.png",
        "cave_wall_normal.png",
        "cave_wall_roughness.png",
        normal_strength=1.20,
    )
    mat_floor = make_pbr_material(
        "Écho • Sol rocailleux",
        "cave_floor_albedo.png",
        "cave_floor_normal.png",
        "cave_floor_roughness.png",
        normal_strength=1.25,
    )
    mat_slate = make_pbr_material(
        "Écho • Dalles anciennes",
        "cave_flagstone_albedo.png",
        "cave_flagstone_normal.png",
        "cave_flagstone_roughness.png",
        normal_strength=1.10,
    )
    mat_wood = make_pbr_material(
        "Écho • Bois ancien",
        "cave_wood_albedo.png",
        "cave_wood_normal.png",
        "cave_wood_roughness.png",
        normal_strength=1.12,
    )
    mat_sign_face = make_pbr_material(
        "Écho • Panneau avertissement",
        "cave_sign_albedo.png",
        "cave_sign_normal.png",
        "cave_sign_roughness.png",
        normal_strength=1.15,
    )
    mat_crystal = make_crystal_material("Écho • Cristal lumineux", "crystal_cyan")
    mat_iron = make_simple_material("Écho • Fer forgé", (0.09, 0.085, 0.082), metallic=0.86, roughness=0.46)
    mat_lantern = make_simple_material(
        "Écho • Lanterne ambre",
        (1.0, 0.74, 0.36),
        metallic=0.0,
        roughness=0.22,
        emission_color=(1.0, 0.66, 0.24),
        emission_strength=4.5,
    )

    # 1. Sculpted cavern vault & floor
    vault = build_vault(room_col, mat_wall)
    build_floor(room_col, mat_floor)

    # 2. Keep Echo_Fond-col (for cave_room.gd + cave_depths_validation.gd compatibility)
    build_rear_fond_placeholder(room_col, mat_wall)

    # 3. Sculpted natural rock archways:
    #    - Rear depths maw at Y = 13.35 (leaving open archway |x| <= 1.55, z <= 3.35)
    #    - Forest exit archway behind player at Y = -3.05 (|x| <= 1.25, z <= 3.35)
    build_sculpted_archway("Echo_ArcheAbime", 13.35, 1.55, 3.35, room_col, mat_wall, mat_slate, include_col_suffix=True)
    build_sculpted_archway("Echo_Entree", -3.05, 1.25, 3.30, room_col, mat_wall, mat_slate, include_col_suffix=True)

    # 4. Stratified side rock boulders & scree rubble along both sides of the corridor
    for side in (-1.0, 1.0):
        for i in range(13):
            y = -1.6 + i * 1.15 + RNG.uniform(-0.18, 0.18)
            w, _ = sample_profile(y)
            # Keep space around the warning signpost on the right side (X=+1.7, Y=7.8) clear & readable
            x_base = max(2.85, w - 1.15)
            if side > 0 and 6.4 <= y <= 9.2:
                x_base = max(x_base, 3.55)
            sx = RNG.uniform(0.75, 1.38)
            sy = RNG.uniform(0.85, 1.50)
            sz = RNG.uniform(0.65, 1.85)
            z_loc = sz * 0.42 + RNG.uniform(-0.08, 0.28)
            rot = Euler((RNG.uniform(-0.18, 0.18), RNG.uniform(-0.22, 0.22), RNG.uniform(0.0, math.tau)))
            mat_b = mat_wall if (i % 3 != 0) else mat_slate
            build_sculpted_rock(
                "Echo_Strate",
                Vector((side * x_base, y, z_loc)),
                Vector((sx, sy, sz)),
                rot,
                mat_b,
                room_col,
                subdiv=3,
                roughness_amp=0.30,
                strata_flatten=0.18,
                seed_val=30.0 + i * 3.1 + side * 17.0,
            )

        # Grounded angular scree pebbles / rocks hugging the corridor shoulders
        for i in range(16):
            y = RNG.uniform(-1.6, 12.2)
            if side > 0 and 6.9 <= y <= 8.7:
                continue
            x = side * RNG.uniform(2.30, 3.05)
            sc = Vector((RNG.uniform(0.16, 0.42), RNG.uniform(0.18, 0.46), RNG.uniform(0.10, 0.24)))
            build_sculpted_rock(
                "Echo_Galet",
                Vector((x, y, sc.z * 0.35)),
                sc,
                Euler((RNG.uniform(-0.2, 0.2), RNG.uniform(-0.2, 0.2), RNG.uniform(0.0, math.tau))),
                mat_slate if i % 2 == 0 else mat_wall,
                room_col,
                subdiv=2,
                roughness_amp=0.25,
                seed_val=300.0 + i * 2.7 + side * 29.0,
            )

    # 5. Multi-prism glowing cyan crystal clusters framing the walkway
    crystal_spots = [
        (-2.55, 0.9, 0.95),
        (2.55, 1.5, 0.92),
        (-2.95, 5.1, 1.15),
        (2.95, 4.7, 1.08),
        (-2.85, 9.2, 1.10),
        (2.95, 10.1, 1.05),
        (-2.15, 12.1, 0.85),
        (2.15, 12.1, 0.85),
    ]
    for idx, (cx, cy, cscale) in enumerate(crystal_spots):
        tilt_dir = -1.0 if cx > 0 else 1.0  # lean slightly inward toward corridor
        build_crystal_cluster(
            f"Echo_Cristal_{idx:02d}",
            Vector((cx, cy, 0.0)),
            tilt_dir,
            mat_crystal,
            mat_slate,
            room_col,
            scale_mult=cscale,
            seed_val=420.0 + idx * 6.3,
        )

    # 6. Fluted stalactites raycast-rooted directly into the sculpted vault ceiling!
    bpy.context.view_layer.update()
    depsgraph = bpy.context.evaluated_depsgraph_get()
    vault_eval = vault.evaluated_get(depsgraph)

    stalactite_coords = [
        # Dramatic cluster over mid-chamber & approaching depths archway
        (-1.4, 2.2, 1.15, 0.25), (0.8, 1.8, 0.88, 0.20), (2.1, 3.1, 1.05, 0.22),
        (-2.4, 4.4, 1.35, 0.28), (-0.3, 4.8, 1.05, 0.22), (1.7, 5.4, 1.28, 0.26),
        (-1.8, 6.7, 1.45, 0.29), (0.4, 6.9, 1.10, 0.23), (2.5, 7.2, 1.18, 0.25),
        (-0.9, 8.6, 1.25, 0.26), (1.3, 8.9, 0.95, 0.21), (-2.3, 9.6, 1.35, 0.27),
        (0.0, 10.4, 1.12, 0.24), (1.9, 10.8, 1.10, 0.24), (-1.4, 11.4, 1.25, 0.26),
        # Menacing fangs framing the depths maw above Y=12.4..13.2
        (-0.90, 12.6, 1.08, 0.22), (0.12, 12.8, 0.92, 0.19), (0.95, 12.5, 1.12, 0.23),
        (-1.6, 12.3, 1.25, 0.26), (1.7, 12.4, 1.18, 0.25),
        # Extra smaller needles for organic cave ceiling density
        (-0.5, 2.9, 0.68, 0.15), (1.2, 3.8, 0.74, 0.16), (-1.1, 5.9, 0.78, 0.17),
        (0.9, 7.8, 0.72, 0.16), (-0.4, 9.8, 0.80, 0.17), (0.7, 11.7, 0.76, 0.16),
    ]
    for idx, (sx, sy, slen, srad) in enumerate(stalactite_coords):
        hit, loc, _norm, _fidx = vault_eval.ray_cast(Vector((sx, sy, 0.5)), Vector((0.0, 0.0, 1.0)), distance=10.0)
        if hit:
            # Embed root 0.18m into ceiling rock so it NEVER floats!
            top_p = loc + Vector((0.0, 0.0, 0.18))
            build_stalactite(
                "Echo_Stalactite",
                top_p,
                slen,
                srad,
                pointing_down=True,
                mat=mat_wall if idx % 3 != 0 else mat_slate,
                col=room_col,
                seed_val=500.0 + idx * 3.7,
            )

    # Subtle side stalagmites rising beside rock strata
    stalagmite_spots = [
        (-2.95, 2.6, 1.05, 0.26), (3.15, 3.2, 1.22, 0.28),
        (-3.25, 7.3, 1.35, 0.30), (3.30, 6.2, 1.10, 0.25),
        (-2.85, 11.2, 1.15, 0.27), (2.75, 11.5, 0.98, 0.24),
    ]
    for idx, (mx, my, mlen, mrad) in enumerate(stalagmite_spots):
        build_stalactite(
            "Echo_Stalagmite",
            Vector((mx, my, -0.04)),
            mlen,
            mrad,
            pointing_down=False,
            mat=mat_slate,
            col=room_col,
            seed_val=620.0 + idx * 4.1,
        )

    # 7. Ancient beveled stepping stones along walkway + ritual concentric stone ring
    path_stones = [
        (-0.22, -0.4, (0.68, 0.52, 0.028), 0.12),
        (0.28, 0.75, (0.62, 0.48, 0.026), -0.18),
        (-0.14, 1.95, (0.74, 0.54, 0.028), 0.08),
        (0.18, 3.25, (0.66, 0.50, 0.026), -0.10),
        (-0.26, 4.55, (0.72, 0.55, 0.028), 0.22),
        (0.16, 5.85, (0.64, 0.48, 0.026), -0.14),
        (-0.18, 7.15, (0.76, 0.54, 0.028), 0.09),
        (0.10, 8.35, (0.68, 0.50, 0.026), -0.06),
    ]
    for idx, (px, py, dims, rz) in enumerate(path_stones):
        build_flagstone(f"Echo_Dalle_chemin_{idx:02d}", Vector((px, py, 0.0)), dims, rz, mat_slate, room_col)

    for rad in (1.55, 2.02):
        for i in range(18):
            a = i * math.tau / 18.0
            if RNG.random() < 0.12:
                continue
            build_flagstone(
                "Echo_Dalle_rituelle",
                Vector((math.cos(a) * rad, 10.7 + math.sin(a) * rad, 0.0)),
                (0.46, 0.29, 0.036),
                a + math.pi * 0.5,
                mat_slate,
                room_col,
            )

    # 8. Hero 3D Weathered Warning Signpost right beside the path before the depths archway!
    #    Blender (1.68, 7.8, 0.0) -> Godot (1.68, 0.0, -7.8), angled -24 deg to greet the player.
    build_warning_signpost(
        location=Vector((1.68, 7.8, 0.0)),
        yaw_rad=-0.42,
        col=room_col,
        mat_wood=mat_wood,
        mat_sign_face=mat_sign_face,
        mat_iron=mat_iron,
        mat_lantern=mat_lantern,
        mat_stone=mat_slate,
    )

    # Remove old untextured slate materials if unused
    for old_m in list(bpy.data.materials):
        if old_m.name.startswith("Écho • schiste") and old_m.users == 0:
            bpy.data.materials.remove(old_m)

    # 9. Update Blender Preview Camera & Lighting (Grotte / 05 Aperçu Blender)
    prev_col = bpy.data.collections.get("Grotte / 05 Aperçu Blender")
    if prev_col is None:
        prev_col = bpy.data.collections.new("Grotte / 05 Aperçu Blender")
        scene.collection.children.link(prev_col)
    clear_collection(prev_col)

    cam_data = bpy.data.cameras.new("Camera_Antichambre")
    cam_data.lens = 24.0
    cam_obj = bpy.data.objects.new("Camera_Antichambre", cam_data)
    cam_obj.location = Vector((0.0, -1.8, 1.75))
    cam_obj.rotation_euler = (Vector((0.25, 10.5, 1.45)) - cam_obj.location).to_track_quat("-Z", "Y").to_euler()
    prev_col.objects.link(cam_obj)
    scene.camera = cam_obj

    preview_lights = [
        ("Lumiere_Entree", Vector((0.0, -2.0, 2.5)), (0.68, 0.80, 0.88), 45.0),
        ("Lumiere_Cristal_G1", Vector((-2.3, 1.2, 1.1)), (0.28, 0.88, 0.86), 38.0),
        ("Lumiere_Cristal_D1", Vector((2.3, 4.7, 1.2)), (0.28, 0.88, 0.86), 45.0),
        ("Lumiere_Cristal_G2", Vector((-2.4, 9.2, 1.2)), (0.28, 0.88, 0.86), 45.0),
        ("Lumiere_Lanterne_Ecriteau", Vector((1.12, 7.25, 1.78)), (1.0, 0.68, 0.30), 65.0),
        ("Lumiere_Abime_Fond", Vector((0.0, 13.0, 1.8)), (0.75, 0.16, 0.12), 55.0),
    ]
    for lname, lpos, lcol, lpow in preview_lights:
        ld = bpy.data.lights.new(lname, type="POINT")
        ld.color = lcol
        ld.energy = lpow
        ld.shadow_soft_size = 0.25
        lo = bpy.data.objects.new(lname, ld)
        lo.location = lpos
        prev_col.objects.link(lo)

    if scene.world is None:
        scene.world = bpy.data.worlds.new("Écho • pénombre")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.015, 0.028, 0.036, 1.0)
        bg.inputs["Strength"].default_value = 0.35

    # 10. Pack all images and save Grotte_Premier_Echo.blend as a clean full mainfile
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_OUT))
    print(f"[OK] Saved upgraded Blender file: {BLEND_OUT}")

    # 11. Export ONLY 'Grotte / 01 Roche et chemin' to godot/assets/environment/world/cave_interior.glb
    bpy.ops.object.select_all(action="DESELECT")
    room_objs = list(room_col.objects)
    for o in room_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = room_objs[0]

    GLB_OUT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(GLB_OUT),
        export_format="GLB",
        use_selection=True,
        use_active_scene=True,
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_tangents=True,
        export_texcoords=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_animations=False,
    )
    tri_count = sum(len(o.data.polygons) for o in room_objs if o.type == "MESH")
    print(f"[OK] Exported GLB: {GLB_OUT} ({len(room_objs)} objects, {tri_count} polygons)")

    # 12. Render quick Cycles verification preview from Blender (unless --no-render)
    import sys
    if "--no-render" not in sys.argv:
        scene.render.engine = "CYCLES"
        scene.cycles.device = "CPU"
        scene.cycles.samples = 32
        scene.cycles.use_denoising = True
        scene.render.resolution_x = 1280
        scene.render.resolution_y = 720
        scene.render.filepath = str(PREVIEW_OUT)
        bpy.ops.render.render(write_still=True)
        print(f"[OK] Rendered Blender preview: {PREVIEW_OUT}")


if __name__ == "__main__":
    build_all()
