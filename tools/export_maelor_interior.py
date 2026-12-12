"""Export the isolated editable cabin to the existing Godot room coordinates.

Run with Blender --background --factory-startup --python tools/export_maelor_interior.py.
The source Blend is never saved by this script. Viewport hiding is ignored.
"""
import bpy
import hashlib
import json
import shutil
import struct
from datetime import datetime
from pathlib import Path
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / '3D MODELS/maison Maelor/Maison de Mailor intérieur/Maison de Mailor intérieur_003.blend'
DEST = ROOT / 'godot/assets/environment/world'
AUDIT = ROOT / 'diagnostics' / ('maelor_interior_textures_' + datetime.now().strftime('%Y%m%d_%H%M%S'))


def gltf_json(path):
    data = path.read_bytes()
    length, kind = struct.unpack_from('<II', data, 12)
    assert kind == 0x4E4F534A
    return json.loads(data[20:20 + length])


def merge_export(name, objects, target):
    vertices, faces, indices, uvs, materials, material_index = [], [], [], [], [], {}
    # Undo the centering performed when isolating the room. Architecture in
    # cabin_room.tscn already applies the matching translation and 1.25 widening.
    offset = Vector((-56.0, 1.0, 12.237393487889662))
    for obj in objects:
        mesh = obj.data
        base = len(vertices)
        vertices.extend(tuple(obj.matrix_world @ v.co + offset) for v in mesh.vertices)
        slots = []
        for material in mesh.materials:
            if material.name not in material_index:
                material_index[material.name] = len(materials)
                materials.append(material)
            slots.append(material_index[material.name])
        uv_layer = mesh.uv_layers.active
        for face in mesh.polygons:
            faces.append(tuple(base + v for v in face.vertices))
            indices.append(slots[face.material_index])
            uvs.append([tuple(uv_layer.data[i].uv) if uv_layer else (0.0, 0.0)
                        for i in face.loop_indices])
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    for material in materials:
        mesh.materials.append(material)
    layer = mesh.uv_layers.new(name='UVMap')
    for face, slot, coords in zip(mesh.polygons, indices, uvs):
        face.material_index = slot
        for loop, uv in zip(face.loop_indices, coords):
            layer.data[loop].uv = uv
    mesh.update()
    export_scene = bpy.data.scenes.new('Temporary cabin export')
    obj = bpy.data.objects.new(name, mesh)
    export_scene.collection.objects.link(obj)
    bpy.context.window.scene = export_scene
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.context.view_layer.update()
    bpy.ops.export_scene.gltf(
        filepath=str(target), export_format='GLB', use_selection=True, use_active_scene=True,
        export_animations=False, export_cameras=False, export_lights=False,
        export_yup=True, export_texcoords=True, export_materials='EXPORT',
    )
    return {'objects': len(objects), 'vertices': len(vertices), 'faces': len(faces),
            'materials': [m.name for m in materials], 'bytes': target.stat().st_size}


AUDIT.mkdir(parents=True, exist_ok=False)
before = {}
for filename in ('cabin_interior.glb', 'cabin_shell.glb'):
    path = DEST / filename
    shutil.copy2(path, AUDIT / filename)
    before[filename] = {'sha256': hashlib.sha256(path.read_bytes()).hexdigest(),
                        'gltf': gltf_json(path)}
bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
source_scene = bpy.context.scene
# Excluded objects are not evaluated on file load. Their matrix_world can be
# stale/identity even though local transforms are correct. Evaluate the entire
# isolated room before baking coordinates, regardless of editing visibility.
for collection in bpy.data.collections:
    collection.hide_viewport = False
def enable_layer_collection(layer):
    layer.exclude = False
    layer.hide_viewport = False
    for child in layer.children:
        enable_layer_collection(child)
enable_layer_collection(bpy.context.view_layer.layer_collection)
for obj in source_scene.objects:
    obj.hide_viewport = False
    obj.hide_set(False)
bpy.context.view_layer.update()
meshes = [o for o in source_scene.objects if o.type == 'MESH']
assert all(abs(component) < 10 for obj in meshes for vertex in obj.data.vertices
           for component in (obj.matrix_world @ vertex.co)), 'Room transforms were not evaluated correctly'
shell = [o for o in meshes if o.name.startswith('Cabin_')
         and not o.name.startswith(('Cabin_Porte_', 'Cabin_Poignee'))]
interior = [o for o in meshes if o.name.startswith(
    ('Interior_', 'Hearth_', 'Chair_', 'Table_', 'Chest_')) or o.name == 'Plancher — dalle unique']
assert len(shell) == 331, len(shell)
assert len(interior) == 100, len(interior)
assert not any(o.name.startswith('Interior_Lame_de_chene') for o in meshes)
assert len([o for o in shell if o.name.startswith(('Cabin_Mur_', 'Cabin_Pignon'))]) == 8
results = {}
for filename, name, objects in (
    ('cabin_interior.glb', 'Interior-col', interior),
    ('cabin_shell.glb', 'CabinShell-col', shell),
):
    results[filename] = merge_export(name, objects, DEST / filename)
    results[filename]['gltf'] = gltf_json(DEST / filename)
report = {'source': str(SOURCE), 'backup': str(AUDIT), 'before': before, 'after': results}
(AUDIT / 'export_report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding='utf-8')
print('CABIN_EXPORT_COMPLETE', str(AUDIT))
