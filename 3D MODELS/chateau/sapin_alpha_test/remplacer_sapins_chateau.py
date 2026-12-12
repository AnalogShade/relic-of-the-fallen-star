import bpy, os, re, random, json
from mathutils import Vector
out=os.path.dirname(__file__)
scene=bpy.context.scene
assert scene.name=='01 • Château amélioré — validation'
source=bpy.data.collections['TEST • Sapin à branches alpha']
root=bpy.data.objects['Sapin alpha • TEST 01']
test_matrix=root.matrix_world.copy()
meshes=[o for o in source.objects if o.type=='MESH']
assert len(meshes)==3
groups={}
for o in list(scene.objects):
    m=re.fullmatch(r'Édition / Arbre_(\d+)_(Tronc|Feuillage_\d+)',o.name)
    if m:groups.setdefault(int(m[1]),[]).append(o)
assert len(groups)==9 and all(len(g)==4 for g in groups.values())
placements=[]
for number,objects in sorted(groups.items()):
    trunk=next(o for o in objects if o.name.endswith('_Tronc'))
    points=[o.matrix_world@Vector(c) for o in objects for c in o.bound_box]
    low=min(p.z for p in points);high=max(p.z for p in points)
    width=max(max(p.x for p in points)-min(p.x for p in points),max(p.y for p in points)-min(p.y for p in points))
    placements.append((number,Vector((trunk.matrix_world.translation.x,trunk.matrix_world.translation.y,low)),high-low,width))

# Archive the old geometry reversibly, keeping the historical reference scene untouched.
archive=bpy.data.collections.new('00 • Anciens sapins géométriques — archive')
scene.collection.children.link(archive)
for objects in groups.values():
    for o in objects:
        o['collections_avant_sapins']=json.dumps([c.name for c in o.users_collection],ensure_ascii=False)
        archive.objects.link(o)
        for c in list(o.users_collection):
            if c!=archive:c.objects.unlink(o)
archive.hide_render=True;archive.hide_viewport=True

# Keep the editable source in its own scene. Collection instances remain visible.
source.name='Sapin'
source.asset_mark()
source.asset_data.description='Sapin réaliste : tronc, branches alpha et petites pousses de cime. Origine au pied.'
root.name='Sapin • Racine du modèle'
root.location=(0,0,0)
source_scene=bpy.data.scenes.new('Sapin • Modèle source')
source_scene.collection.children.link(source)
for s in bpy.data.scenes:
    if s!=source_scene:
        if source.name in s.collection.children:s.collection.children.unlink(source)
        for c in list(s.collection.children_recursive):
            if source.name in c.children:c.children.unlink(source)
source.instance_offset=(0,0,0)
bpy.context.view_layer.update()
points=[o.matrix_world@Vector(c) for o in meshes for c in o.bound_box]
source_h=max(p.z for p in points)-min(p.z for p in points)
source_w=max(max(p.x for p in points)-min(p.x for p in points),max(p.y for p in points)-min(p.y for p in points))
instances=bpy.data.collections.new('05 • Sapins du château')
scene.collection.children.link(instances)
rng=random.Random(20261030)
report=[]
for number,position,old_h,old_w in placements:
    ob=bpy.data.objects.new('Sapin • %02d'%number,None)
    instances.objects.link(ob)
    ob.instance_type='COLLECTION';ob.instance_collection=source
    ob.location=position
    xy=old_w/source_w*rng.uniform(.93,1.07)
    zz=old_h/source_h*rng.uniform(.92,1.09)
    ob.scale=(xy,xy,zz)
    ob.rotation_euler.z=rng.uniform(0,6.28318530718)
    ob.empty_display_type='PLAIN_AXES';ob.empty_display_size=.3
    ob['ancien_sapin']=number;ob['hauteur_m']=round(source_h*zz,2)
    report.append({'object':ob.name,'position':list(position),'height':round(source_h*zz,2),'width':round(source_w*xy,2)})
# Preserve the already approved test tree, now also selectable as one complete tree.
test=bpy.data.objects.new('Sapin • 10 — exemplaire validé',None)
instances.objects.link(test);test.instance_type='COLLECTION';test.instance_collection=source
test.matrix_world=test_matrix;test.empty_display_size=.3

bpy.ops.object.select_all(action='DESELECT')
bpy.data.objects['Sapin • 03'].select_set(True)
bpy.context.view_layer.objects.active=bpy.data.objects['Sapin • 03']
bpy.context.view_layer.update()
for a in bpy.context.screen.areas:
    if a.type=='VIEW_3D':
        a.spaces.active.region_3d.view_location=(-12,25,3)
        a.spaces.active.region_3d.view_distance=20

# Verify that each instance actually emits all three mesh components.
dg=bpy.context.evaluated_depsgraph_get()
emitted=[i for i in dg.object_instances if i.is_instance and i.parent and i.parent.original in list(instances.objects) and i.object.type=='MESH']
assert len(emitted)==30, len(emitted)
assert all(o.instance_collection==source for o in instances.objects)
assert len(archive.objects)==36
source_scene.world=scene.world
bpy.data.libraries.write(os.path.join(out,'Sapin_collection_finale.blend'),{source_scene},fake_user=True)
save=os.path.join(os.path.dirname(out),'Chateau_008_sapins_textures.blend')
bpy.ops.wm.save_as_mainfile(filepath=save)
result={'file':save,'replaced':len(groups),'complete_tree_instances':len(instances.objects),'source_collection':source.name,'mesh_instances_verified':len(emitted),'trees':report}
with open(os.path.join(out,'validation_remplacement.json'),'w',encoding='utf8') as f:json.dump(result,f,indent=2,ensure_ascii=False)
