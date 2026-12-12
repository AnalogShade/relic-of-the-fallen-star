"""Run in the source Blender session. Re-export catalog models without editing originals.

First run uses selected meshes; subsequent runs use the saved catalog names even if
the selection changes. Stable GLB paths update every shared MultiMesh consumer.
"""
import bpy
import json
import unicodedata
from pathlib import Path
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'godot/assets/environment/stream_grass_trial'
OUT.mkdir(parents=True, exist_ok=True)
catalog_path = OUT / 'catalog.json'
previous = json.loads(catalog_path.read_text('utf-8')) if catalog_path.exists() else None
objects = [bpy.data.objects[v['source_object']] for v in previous['variants']] if previous else sorted(
    [o for o in bpy.context.selected_objects if o.type == 'MESH'], key=lambda o: o.name)
assert objects and bpy.context.mode == 'OBJECT'
selection = list(bpy.context.selected_objects)
active = bpy.context.view_layer.objects.active
variants = []
depsgraph = bpy.context.evaluated_depsgraph_get()
try:
    for obj in selection:
        obj.select_set(False)
    for index, source in enumerate(objects):
        old = previous['variants'][index] if previous else None
        stem = old['id'] if old else ''.join(c if c.isalnum() else '_' for c in
            unicodedata.normalize('NFKD', source.name).encode('ascii', 'ignore').decode()).strip('_')
        evaluated = source.evaluated_get(depsgraph)
        mesh = bpy.data.meshes.new_from_object(evaluated, depsgraph=depsgraph)
        # Preserve visible shape and scale, remove only the presentation position.
        matrix = source.matrix_world.copy()
        matrix.translation = Vector((0, 0, 0))
        mesh.transform(matrix)
        low = Vector(tuple(min(v.co[i] for v in mesh.vertices) for i in range(3)))
        high = Vector(tuple(max(v.co[i] for v in mesh.vertices) for i in range(3)))
        mesh.transform(Matrix.Translation(Vector((-(low.x+high.x)/2, -(low.y+high.y)/2, -low.z))))
        obj = bpy.data.objects.new('GrassSource', mesh)
        bpy.context.scene.collection.objects.link(obj)
        copies = []
        photo = None
        try:
            for i, material in enumerate(list(mesh.materials)):
                if not material:
                    continue
                copy = material.copy()
                copies.append(copy)
                mesh.materials[i] = copy
                if copy.use_nodes:
                    tex = copy.node_tree.nodes.get('Atlas herbe · 4 variantes')
                    bsdf = next((n for n in copy.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
                    if tex and tex.image and bsdf:
                        sat = copy.node_tree.nodes.get('Saturation naturelle · 42 %')
                        bright = copy.node_tree.nodes.get('Luminosité naturelle · 92 %')
                        photo = {'saturation': float(sat.inputs[0].default_value) if sat else 1.0,
                                 'brightness': float(bright.inputs[2].default_value[0]) if bright else 1.0}
                        # glTF cannot represent Blender Mix nodes. The runtime shader
                        # reapplies these two authored controls to this exported atlas.
                        copy.node_tree.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
                        for link in list(bsdf.inputs['Normal'].links):
                            copy.node_tree.links.remove(link)
            obj.select_set(True)
            bpy.context.view_layer.objects.active = obj
            bpy.ops.export_scene.gltf(filepath=str(OUT / (stem+'.glb')), export_format='GLB',
                use_selection=True, use_active_scene=True, export_materials='EXPORT', export_yup=True,
                export_normals=True, export_animations=False)
            family = 'tall' if 'haute' in source.name else ('base' if 'courte' in source.name else 'tuft')
            entry = {'id': stem, 'source_object': source.name, 'family': family,
                     'file': 'res://assets/environment/stream_grass_trial/'+stem+'.glb',
                     'source_height': high.z-low.z,
                     'radius_per_height': ((high.x-low.x)**2+(high.y-low.y)**2)**.5/2/(high.z-low.z), 'photo': photo,
                     'height_min': {'base': .08, 'tuft': .17, 'tall': .45}[family],
                     'height_max': {'base': .14, 'tuft': .29, 'tall': .70}[family],
                     'weight': 1.0}
            if old:
                for field in ['height_min', 'height_max', 'weight', 'probability_map']:
                    if field in old:
                        entry[field] = old[field]
            variants.append(entry)
        finally:
            bpy.data.objects.remove(obj, do_unlink=True)
            bpy.data.meshes.remove(mesh)
            for mat in copies:
                bpy.data.materials.remove(mat)
    catalog_path.write_text(json.dumps({'source_blend': bpy.data.filepath,
        'variants': variants}, ensure_ascii=False, indent=2), 'utf-8')
finally:
    for obj in selection:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = active
result = {'exported': len(variants), 'catalog': str(catalog_path), 'selection_restored': True}
