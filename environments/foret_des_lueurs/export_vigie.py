"""Export the saved watchtower and exterior approach on isolated evaluated copies."""
import bpy, json
from pathlib import Path

ROOT = Path(bpy.data.filepath).parent
DEST = ROOT.parents[1] / 'godot/assets/environment/world/vigie.glb'
scene = bpy.data.scenes['Scene']
bpy.context.window.scene = scene
depsgraph = bpy.context.evaluated_depsgraph_get()
temp = bpy.data.collections.new('Vigie export only')
scene.collection.children.link(temp)
groups = {
    'VigieWalls-col': list(bpy.data.collections['21 • Tour — maçonnerie et arche'].objects),
    'VigieFloors-col': list(bpy.data.collections['22 • Tour — fondations et belvédère'].objects),
    'VigieSteps-col': list(bpy.data.collections['24 • Ascension — marches en schiste'].objects),
    'VigieLandings-col': [o for o in bpy.data.collections['25 • Ascension — bornes et paliers'].objects if o.name.startswith('Ascension_Palier')],
    'VigieRubble-col': [o for o in bpy.data.collections['23 • Tour — éboulis et mousse'].objects if o.name.startswith('Vigie_Eboulis')],
    'VigieMoss': [o for c in ['23 • Tour — éboulis et mousse', '25 • Ascension — bornes et paliers'] for o in bpy.data.collections[c].objects if 'Mousse' in o.name or 'Lichen' in o.name],
}
ascent = bpy.data.collections.get('26 • Ascension — collision douce')
if ascent:
    groups['VigieSteps'] = groups.pop('VigieSteps-col')
    groups['VigieLandings'] = groups.pop('VigieLandings-col')
    groups['VigieAscent-col'] = list(ascent.objects)
exported = []
for name, objects in groups.items():
    vertices, faces, indices, mats = [], [], [], []
    for obj in objects:
        evaluated = obj.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        offset = len(vertices)
        vertices.extend([obj.matrix_world @ v.co for v in mesh.vertices])
        mapping = []
        for mat in mesh.materials:
            if mat not in mats: mats.append(mat)
            mapping.append(mats.index(mat))
        for face in mesh.polygons:
            faces.append([offset + i for i in face.vertices])
            indices.append(mapping[face.material_index])
        evaluated.to_mesh_clear()
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    for mat in mats: data.materials.append(mat)
    for face, idx in zip(data.polygons, indices): face.material_index = idx
    data.update()
    obj = bpy.data.objects.new(name, data)
    temp.objects.link(obj)
    exported.append(obj)
for obj in bpy.data.objects: obj.select_set(False)
for obj in exported: obj.select_set(True)
bpy.context.view_layer.objects.active = exported[0]
DEST.parent.mkdir(parents=True, exist_ok=True)
isolated = bpy.data.scenes.new('Vigie isolated export')
for obj in exported: isolated.collection.objects.link(obj)
bpy.context.window.scene = isolated
bpy.ops.export_scene.gltf(filepath=str(DEST), export_format='GLB', use_selection=False, use_active_scene=True,
                          export_animations=False, export_cameras=False,
                          export_lights=False, export_yup=True)
result = {'file': str(DEST), 'bytes': DEST.stat().st_size,
          'groups': {o.name: len(o.data.polygons) for o in exported},
          'source_saved': False, 'godot_tower_position': [64, 44.221379, -75]}
(ROOT/'vigie_export.json').write_text(json.dumps(result, indent=2), encoding='utf-8')

