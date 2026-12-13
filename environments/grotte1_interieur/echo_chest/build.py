"""Build the Echo chest in a fresh Blender 5.1 background session after textures.py.
blender -b --factory-startup --python build.py
"""

import json
import random
import struct
import tempfile
from math import cos, pi, sin, sqrt, tau
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
OUT = HERE.parents[2] / "godot/assets/environment/world"
HINGE = Vector((0, 0.5, 0.82))
rng = random.Random(494)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.name = "Coffre du Premier Écho"


def material(name):
    mat = bpy.data.materials.new(name)
    mat.use_backface_culling = True
    return mat, mat.node_tree.nodes.get("Principled BSDF")


def textured(name, prefix, glow=0):
    mat, shader = material(name)
    tree = mat.node_tree

    def texture(kind, y):
        node = tree.nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.load(str(OUT / f"{prefix}_{kind}.png"), check_existing=True)
        if kind != "albedo":
            node.image.colorspace_settings.name = "Non-Color"
        node.location = (-850, y)
        return node.outputs["Color"]

    albedo = texture("albedo", 500)
    tree.links.new(albedo, shader.inputs["Base Color"])
    if glow:
        tree.links.new(albedo, shader.inputs["Emission Color"])
        shader.inputs["Emission Strength"].default_value = glow
    sep = tree.nodes.new("ShaderNodeSeparateColor")
    sep.location = (-440, 100)
    tree.links.new(texture("orm", 100), sep.inputs[0])
    tree.links.new(sep.outputs["Green"], shader.inputs["Roughness"])
    tree.links.new(sep.outputs["Blue"], shader.inputs["Metallic"])
    normal = tree.nodes.new("ShaderNodeNormalMap")
    normal.location = (-430, -270)
    tree.links.new(texture("normal", -320), normal.inputs["Color"])
    tree.links.new(normal.outputs[0], shader.inputs["Normal"])
    return mat


metalwood = textured("Écho | Noyer, bronze et acier", "echo_chest")
crystal = textured("Écho | Cœur d'azur", "first_echo", 1.65)
amethyst = textured("Écho | Améthyste fracturée", "first_echo", 0.15)

# Pixel rectangles from textures.py, top left origin. Leave room for mip filtering.
tiles = {
    "wood": (0, 0, 2048, 1024),
    "brass": (0, 1024, 1024, 1024),
    "steel": (1024, 1024, 1024, 512),
    "cloth": (1024, 1536, 1024, 512),
}
wood, brass, steel, cloth = tiles
jewel, shell = "gem", "shell"
tiles.update(gem=(0, 0, 1024, 512), shell=(0, 512, 1024, 512))


class Part:
    def __init__(self, name, origin):
        self.name, self.origin = name, origin
        self.verts, self.faces, self.uv, self.slots = [], [], [], []

    def solid(self, verts, faces, surface, bevel=0):
        bm = bmesh.new()
        vs = [bm.verts.new(p) for p in verts]
        for f in faces:
            bm.faces.new([vs[i] for i in f])
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        if bevel:
            bmesh.ops.bevel(
                bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", clamp_overlap=True
            )
        bm.normal_update()
        bm.verts.index_update()
        offset = len(self.verts)
        self.verts.extend(v.co - self.origin for v in bm.verts)
        # Box project each forging independently. Keep grain along the longest axis.
        low = [min(p[i] for p in verts) for i in range(3)]
        spans = [max(p[i] for p in verts) - low[i] for i in range(3)]
        axes = sorted(range(3), key=lambda i: -spans[i])
        x, y, w, h = tiles[surface]
        atlas = 1024 if surface in (jewel, shell) else 2048
        scale = min(3100 if atlas == 1024 else 1140, (w - 40) / spans[axes[0]], (h - 40) / spans[axes[1]])
        u = x + 20 + rng.random() * (w - 40 - spans[axes[0]] * scale)
        v = y + 20 + rng.random() * (h - 40 - spans[axes[1]] * scale)
        for face in bm.faces:
            self.faces.append(tuple(offset + p.index for p in face.verts))
            self.slots.append(1 if surface == jewel else 2 if surface == shell else 0)
            skip = max(range(3), key=lambda i: abs(face.normal[i]))
            a, b = [i for i in axes if i != skip]
            for p in face.verts:
                self.uv.append(
                    ((u + (p.co[a] - low[a]) * scale) / atlas, 1 - (v + (p.co[b] - low[b]) * scale) / atlas)
                )
        bm.free()

    def finish(self):
        data = bpy.data.meshes.new(self.name)
        data.from_pydata(self.verts, [], self.faces)
        data.materials.append(metalwood)
        data.materials.append(crystal)
        data.materials.append(amethyst)
        for f, index in zip(data.polygons, self.slots):
            f.material_index = index
        uv = data.uv_layers.new(name="Écho")
        for loop, value in zip(uv.data, self.uv):
            loop.uv = value
        data.update()
        obj = bpy.data.objects.new(self.name, data)
        scene.collection.objects.link(obj)
        # Keep editable bevels and quads in the source; calculate tangents on triangles.
        obj.modifiers.new("Triangulation", "TRIANGULATE")
        return obj


base = Part("Caisse", Vector())
lid = Part("Couvercle", HINGE)
part = base


def extrude(poly, axis, depth, surface, bevel=0):
    n = len(poly)
    other = [Vector(p) + Vector(axis) * depth for p in poly]
    faces = [list(range(n)), list(range(n, 2 * n))]
    faces += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    part.solid(poly + other, faces, surface, bevel)


def box(x, y, z, w, d, h, surface, bevel=0.006):
    poly = [(x + i * w / 2, y + j * d / 2, z - h / 2) for i, j in [(-1, -1), (1, -1), (1, 1), (-1, 1)]]
    extrude(poly, (0, 0, 1), h, surface, bevel)


def disc(center, axis, r, depth, surface, n=12, bevel=0.003):
    a = Vector(axis)
    u = a.orthogonal().normalized() * r
    v = a.cross(u)
    poly = [Vector(center) + cos(i * tau / n) * u + sin(i * tau / n) * v for i in range(n)]
    extrude(poly, a, depth, surface, bevel)


def strip(path, surface, loop=False, bevel=0):
    # Sweep closed cross sections along straps, handles and raised inlays.
    size = len(path[0])
    n = len(path) * size
    faces = [] if loop else [list(range(size)), list(range(n - size, n))]
    for i in range(0, n if loop else n - size, size):
        for j in range(size):
            a, b = i + j, i + (j + 1) % size
            faces.append((a, b, (b + size) % n, (a + size) % n))
    part.solid([p for row in path for p in row], faces, surface, bevel)


def tube(path, radius, surface):
    sections = []
    for i, p in enumerate(path):
        tangent = Vector(path[min(i + 1, len(path) - 1)]) - Vector(path[max(i - 1, 0)])
        u = Vector((radius, 0, 0))
        v = tangent.normalized().cross(u)
        sections.append([Vector(p) + cos(a * pi / 4) * u + sin(a * pi / 4) * v for a in range(8)])
    strip(sections, surface)


def ring(mapping, radius, width, z, h, surface, n=40):
    rows = []
    for i in range(n):
        a = tau * i / n
        rows.append(
            [
                mapping(cos(a) * r, sin(a) * r, d)
                for r, d in [(radius - width, z), (radius, z), (radius, z + h), (radius - width, z + h)]
            ]
        )
    strip(rows, surface, True)


def star(mapping, r, depth, surface):
    # Fold the rays down a central ridge, like chased metal.
    pts = []
    for i in range(16):
        a = i * pi / 8
        length = r * (0.29 if i % 2 else 0.63 if i % 4 else 1)
        pts.append(mapping(cos(a) * length, sin(a) * length, 0.001))
    pts += [mapping(0, 0, depth), mapping(0, 0, -0.006)]
    faces = []
    for i in range(0, 16, 2):
        mid = len(pts)
        a = i * pi / 8
        length = r * (0.63 if i % 4 else 1) * 0.55
        pts.append(mapping(cos(a) * length, sin(a) * length, depth * 0.54))
        for j in ((i - 1) % 16, (i + 1) % 16):
            faces.extend([(i, j, mid), (mid, j, 16), (i, j, 17)])
    part.solid(pts, faces, surface)


# The four walls surround a real cavity, with a recessed quilted lining.
box(0, 0, 0.156, 1.72, 1, 0.124, wood, 0.018)
box(0, 0, 0.227, 1.56, 0.84, 0.044, cloth, 0.018)
for side in (-1, 1):
    for i in range(3):
        z = 0.264 + 0.211 * i
        box(0, side * 0.465, z, 1.73, 0.106, 0.21, wood, 0.009)
        box(side * 0.815, 0, z, 0.103, 0.84, 0.21, wood, 0.009)
    box(0, side * 0.413, 0.48, 1.53, 0.016, 0.51, cloth)
    box(side * 0.763, 0, 0.48, 0.018, 0.81, 0.51, cloth)
    for z in (0.158, 0.764):
        box(0, side * 0.47, z, 1.81, 0.142, 0.106, steel, 0.012)
        box(side * 0.833, 0, z, 0.142, 0.823, 0.106, steel, 0.012)
        for edge in (-1, 1):
            box(0, side * 0.539, z + edge * 0.035, 1.80, 0.021, 0.014, brass, 0.003)
            box(side * 0.904, 0, z + edge * 0.035, 0.018, 1.06, 0.014, brass, 0.003)
        for x in (-0.8, -0.41, -0.27, 0.27, 0.41, 0.8):
            disc((x, side * 0.54, z), (0, side, 0), 0.015, 0.011, brass, 8)
    for s in (-1, 1):
        # Stepped feet and folded corner guards.
        box(s * 0.762, side * 0.405, 0.057, 0.242, 0.239, 0.14, steel, 0.026)
        box(s * 0.762, side * 0.405, 0.024, 0.252, 0.248, 0.047, brass, 0.011)
        box(s * 0.762, side * 0.405, 0.095, 0.249, 0.245, 0.028, brass)
        box(s * 0.849, side * 0.498, 0.46, 0.09, 0.072, 0.516, brass, 0.009)
        box(s * 0.86, side * 0.445, 0.46, 0.06, 0.112, 0.515, brass, 0.009)
        x = s * 0.602
        box(x, side * 0.528, 0.464, 0.142, 0.048, 0.626, steel, 0.009)
        for dx in (-0.062, 0.062):
            box(x + dx, side * 0.551, 0.464, 0.016, 0.018, 0.62, brass, 0.004)
        for z in (0.236, 0.47, 0.684):
            disc((x, side * 0.552, z), (0, side, 0), 0.026, 0.015, brass, 8, 0.005)
        # Flared bronze strap anchors.
        for z, dz in ((0.19, 1), (0.74, -1)):
            poly = [
                (x + a, side * 0.544, z + dz * b)
                for a, b in [(-0.125, 0), (0.125, 0), (0.074, 0.05), (0, 0.117), (-0.074, 0.05)]
            ]
            extrude(poly, (0, side, 0), 0.014, brass, 0.003)

    # Drop handles on the short sides.
    for k in (-1, 1):
        disc((0.86 * side, k * 0.174, 0.555), (side, 0, 0), 0.084, 0.035, steel, 8)
        disc((0.89 * side, k * 0.174, 0.555), (side, 0, 0), 0.056, 0.035, brass, 8, 0.006)
        disc((0.92 * side, k * 0.174, 0.555), (side, 0, 0), 0.034, 0.048, steel)
    tube(
        [
            (0.95 * side, y, z)
            for y, z in [
                (-0.174, 0.55),
                (-0.20, 0.50),
                (-0.20, 0.432),
                (-0.137, 0.374),
                (0.137, 0.374),
                (0.20, 0.432),
                (0.20, 0.50),
                (0.174, 0.55),
            ]
        ],
        0.023,
        brass,
    )
    disc((side * 0.95, -0.095, 0.374), (0, 1, 0), 0.032, 0.19, steel)
    for y in (-0.115, 0.095):
        disc((side * 0.95, y, 0.374), (0, 1, 0), 0.034, 0.02, brass)
    disc((side * 0.602 - 0.114, 0.5, 0.82), (1, 0, 0), 0.044, 0.228, brass, 12)
    for dx in (-0.127, 0.076):
        disc((side * 0.602 + dx, 0.5, 0.82), (1, 0, 0), 0.05, 0.051, steel, 12)

# Escutcheon beneath the moving clasp.
for size, y, surf in ((1, -0.521, steel), (0.84, -0.55, brass), (0.68, -0.562, steel)):
    poly = [
        (x * size, y, 0.58 + z * size)
        for x, z in [
            (-0.174, 0.16),
            (0.174, 0.16),
            (0.174, -0.034),
            (0.11, -0.145),
            (0, -0.248),
            (-0.11, -0.145),
            (-0.174, -0.034),
        ]
    ]
    extrude(poly, (0, -1, 0), 0.024, surf, 0.006)
for s in (-1, 1):
    disc((s * 0.132, -0.57, 0.555), (0, -1, 0), 0.016, 0.017, brass, 8)


part = lid


# Vaulted staves. Blender -Y faces the player. The pivot is the rear edge.
def arch(angle, x, offset):
    return (x, (0.515 + offset) * sin(angle), 0.875 + (0.324 + offset) * cos(angle))


def band(x, width, start, end, inside, outside, surface, steps, bevel):
    rows = []
    for i in range(steps + 1):
        angle = start + i * (end - start) / steps
        rows.append(
            [
                arch(angle, x + dx * width / 2, r)
                for dx, r in [(-1, inside), (1, inside), (1, outside), (-1, outside)]
            ]
        )
    strip(rows, surface, bevel=bevel)


box(0, 0, 0.857, 1.785, 1.046, 0.084, steel, 0.009)
box(0, 0, 0.842, 1.801, 1.057, 0.018, brass, 0.004)
box(0, 0, 0.827, 1.59, 0.863, 0.038, cloth, 0.012)
for i in range(11):
    band(
        0, 1.744, -pi / 2 + i * pi / 11 + 0.002, -pi / 2 + (i + 1) * pi / 11 - 0.002, -0.06, 0, wood, 3, 0.005
    )
for s in (-1, 1):
    profile = [
        (s * 0.819, 0.495 * sin(i * pi / 24), 0.877 + 0.303 * cos(i * pi / 24)) for i in range(-12, 13)
    ]
    extrude(profile, (s, 0, 0), 0.062, wood, 0.006)
    for cx, width in ((s * 0.602, 0.144), (s * 0.863, 0.081)):
        band(cx, width, -pi / 2, pi / 2, -0.022, 0.026, steel, 32, 0.005)
        for edge in (-1, 1):
            band(cx + edge * (width / 2 - 0.01), 0.018, -pi / 2, pi / 2, 0.018, 0.038, brass, 32, 0.003)
        for i in range(-3, 4):
            a = i * pi / 7
            axis = Vector((0, sin(a) / 0.515, cos(a) / 0.324)).normalized()
            disc(arch(a, cx, 0.023), axis, 0.023 if width > 0.10 else 0.014, 0.017, brass, 8)
    # Side fan, above the handle.
    for i in range(-3, 4):
        a = i * pi / 8
        pts = [
            (s * 0.879, 0.355 * sin(t) * r, 0.914 + 0.183 * cos(t) * r)
            for t, r in [(a, 0.16), (a - 0.17, 0.49), (a, 1), (a + 0.17, 0.49)]
        ]
        extrude(pts, (s, 0, 0), 0.012, brass, 0.002)
    disc((s * 0.88, 0, 0.935), (s, 0, 0), 0.05, 0.025, steel, 8)
    disc((s * 0.902, 0, 0.935), (s, 0, 0), 0.027, 0.01, jewel, 8)


# Inlaid compass on the vaulted top, and its echo on the lining.
def crown(x, y, h):
    return (x, y, 0.875 + 0.324 * sqrt(1 - (y / 0.515) ** 2) + h)


def inner(x, y, h):
    return (x, y, 0.808 - h)


for mapping in (crown, inner):
    ring(mapping, 0.267, 0.013, -0.004, 0.013, brass, 64)
    ring(mapping, 0.218, 0.005, -0.004, 0.01, brass, 56)
    star(mapping, 0.323, 0.043, brass)
    for s in (-1, 1):
        for dy in (-0.32, 0.32):
            pts = [
                mapping(s * x, dy * y, -0.003)
                for x, y in [
                    (0.16, 0.86),
                    (0.43, 0.86),
                    (0.504, 0.64),
                    (0.504, 0.32),
                    (0.466, 0.59),
                    (0.406, 0.78),
                ]
            ]
            extrude(pts, (0, 0, 1 if mapping == crown else -1), 0.012, brass, 0.002)
        for x in (0.392, 0.463):
            star(
                lambda a, b, h, project=mapping, offset=s * x: project(a + offset, b, h), 0.039, 0.012, brass
            )
disc((0, 0, 1.219), (0, 0, 1), 0.086, 0.026, steel, 12)
disc((0, 0, 1.238), (0, 0, 1), 0.069, 0.015, brass, 12)
disc((0, 0, 1.248), (0, 0, 1), 0.05, 0.024, jewel, 8, 0.009)

# The entire pendant travels with the lid; the fixed backplate stays below it.
band(0, 0.157, -pi / 2, -1.02, -0.012, 0.022, steel, 10, 0.005)
for s in (-1, 1):
    band(s * 0.068, 0.018, -pi / 2, -1.02, 0.014, 0.03, brass, 10, 0.003)
box(0, -0.562, 0.821, 0.14, 0.088, 0.15, steel, 0.012)
disc((-0.105, -0.568, 0.88), (1, 0, 0), 0.039, 0.21, brass, 12)
disc((-0.047, -0.568, 0.88), (1, 0, 0), 0.044, 0.094, steel, 12)
box(0, -0.603, 0.769, 0.119, 0.038, 0.163, brass, 0.01)
for y, r, surf in ((-0.59, 0.162, brass), (-0.615, 0.138, steel)):
    disc((0, y, 0.657), (0, -1, 0), r, 0.03, surf, 12, 0.006)


def face(x, y, h):
    return (x, -0.646 - h, 0.657 + y)


ring(face, 0.119, 0.008, -0.004, 0.011, brass)
star(face, 0.181, 0.035, brass)
disc((0, -0.667, 0.657), (0, -1, 0), 0.069, 0.023, steel, 8)
disc((0, -0.684, 0.657), (0, -1, 0), 0.055, 0.024, jewel, 8, 0.008)


def export(obj, filename):
    # Use shared PNGs for all three GLBs so Godot imports the maps only once.
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / (filename + ".gltf")
        bpy.ops.export_scene.gltf(
            filepath=str(path),
            export_format="GLTF_SEPARATE",
            use_selection=True,
            export_animations=False,
            export_apply=True,
            export_tangents=True,
            export_yup=True,
        )
        gltf = json.loads(path.read_text(encoding="utf8"))
        data = (path.parent / gltf["buffers"][0].pop("uri")).read_bytes()
        for m in gltf["materials"]:
            pbr = m["pbrMetallicRoughness"]
            if "metallicRoughnessTexture" not in pbr:
                continue
            m["occlusionTexture"] = pbr["metallicRoughnessTexture"]
            for ref, name in [
                (pbr["metallicRoughnessTexture"], "orm"),
                (pbr["baseColorTexture"], "albedo"),
                (m["normalTexture"], "normal"),
            ]:
                image_index = gltf["textures"][ref["index"]]["source"]
                prefix = "echo_chest" if m["name"] == metalwood.name else "first_echo"
                gltf["images"][image_index]["uri"] = f"{prefix}_{name}.png"
        header = json.dumps(gltf, separators=(",", ":")).encode()
        header += b" " * (-len(header) % 4)
        data += bytes(-len(data) % 4)
        with (OUT / (filename + ".glb")).open("wb") as stream:
            stream.write(
                struct.pack("<4sIII4s", b"glTF", 2, 28 + len(header) + len(data), len(header), b"JSON")
            )
            stream.write(header)
            stream.write(struct.pack("<I4s", len(data), b"BIN\0"))
            stream.write(data)


# A cracked, tapered amethyst shell exposes a jagged luminous seam on all sides.
part = Part("Éclat du Premier Écho", Vector())
levels = [
    # height, radius, lateral drift, rotation of the fissures
    (-0.323, 0.011, -0.045, -0.30),
    (-0.213, 0.106, -0.016, -0.16),
    (-0.098, 0.144, -0.013, 0.17),
    (0.015, 0.164, 0.015, -0.09),
    (0.128, 0.147, 0.012, 0.19),
    (0.244, 0.094, 0.029, -0.02),
    (0.343, 0.009, 0.063, 0.27),
]


def radial(a, radius, x, z):
    return Vector((x + radius * sin(a), -radius * cos(a), z))


strip([[radial(tau * i / 9 + twist * 0.32, r, dx, z) for i in range(9)] for z, r, dx, twist in levels], jewel)
for k in range(4):
    rows = []
    gilding = []
    for i, (z, r, dx, twist) in enumerate(levels):
        angle = k * pi / 2 + twist
        gap = (0.11, 0.14, 0.33, 0.24, 0.15, 0.27, 0.17)[i]
        left = angle + gap
        right = angle + pi / 2 - gap
        radius = r * (1.19 + rng.random() * 0.15)
        height = z + rng.uniform(-0.024, 0.024)
        row = [
            radial(left, r * 0.91, dx, height),
            radial(left, radius, dx, height),
            radial((left + right) / 2, radius * 1.18, dx, height + rng.uniform(-0.022, 0.022)),
            radial(right, radius, dx, height),
            radial(right, r * 0.91, dx, height),
        ]
        rows.append(row)
        if 0 < i < 6:
            gilding.append(
                [
                    radial(a, radius + d, dx, height)
                    for a, d in [
                        (left - 0.036, -0.007),
                        (left + 0.034, -0.007),
                        (left + 0.034, 0.004),
                        (left - 0.036, 0.004),
                    ]
                ]
            )
    strip(rows, shell)
    strip(gilding, brass)

# Slivers of the outer crystal suspended around the exposed core.
for i in range(8):
    a = i * tau / 8 + 0.2
    z = (0.21, -0.14, 0.05, 0.24, -0.17, 0.17, -0.03, -0.22)[i]
    r = 0.24 - 0.24 * abs(z) + rng.uniform(0.025, 0.064)
    size = rng.uniform(0.018, 0.035)
    center = radial(a, r, 0, z)
    vertices = [center + radial(a + n * pi / 2, size, 0, 0) for n in range(4)]
    vertices += [
        center + radial(a, size * 0.68, 0, size * 2.65),
        center + radial(a, -size * 0.62, 0, -size * 2),
    ]
    part.solid(
        vertices,
        [(n, (n + 1) % 4, j) for n in range(4) for j in (4, 5)],
        shell if i % 3 == 1 else jewel,
        0.0015,
    )

body, cover, relic = base.finish(), lid.finish(), part.finish()
export(body, "echo_chest")
export(cover, "echo_chest_lid")
export(relic, "first_echo")
cover.location = HINGE
relic.location.z = 1.65
cover.rotation_euler.x = -1.85
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(HERE / "Premier_Echo.blend"), compress=True)
