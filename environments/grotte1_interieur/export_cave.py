import bpy, os, json, struct
source=bpy.data.scenes['Grotte 01 - La descente des echos']
out=os.path.dirname(bpy.data.filepath)
old=bpy.data.scenes.get('EXPORT - Grotte 01')
if old:
    for ob in list(old.objects):bpy.data.objects.remove(ob,do_unlink=True)
    bpy.data.scenes.remove(old)
exp=bpy.data.scenes.new('EXPORT - Grotte 01')
groups={}
for c in source.collection.children:
    if c.name.startswith('08'):continue
    for ob in c.objects:
        if ob.type!='MESH' or ob.hide_render:continue
        label='_'.join(ob.name.split('_')[:2])
        groups.setdefault(c.name[:2]+'_'+label,[]).append(ob)
for name,objects in groups.items():
    verts=[];faces=[];indices=[];mats=[];colors=[];has_colors=False;uvs=[]
    for ob in objects:
        offset=len(verts)
        verts.extend([tuple(ob.matrix_world@v.co) for v in ob.data.vertices])
        for p in ob.data.polygons:
            faces.append(tuple(v+offset for v in p.vertices))
            m=ob.data.materials[p.material_index]
            if m not in mats:mats.append(m)
            indices.append(mats.index(m))
            ca=ob.data.color_attributes.get('MineralColor')
            if ca:has_colors=True
            colors.extend([tuple(ca.data[li].color) if ca else (1,1,1,1) for li in p.loop_indices])
            srcuv=ob.data.uv_layers.active
            uvs.extend([tuple(srcuv.data[li].uv) if srcuv else (0,0) for li in p.loop_indices])
    me=bpy.data.meshes.new('Export_'+name);me.from_pydata(verts,[],faces);me.update()
    ob=bpy.data.objects.new(name,me);exp.collection.objects.link(ob)
    for m in mats:me.materials.append(m)
    for p,mi in zip(me.polygons,indices):p.material_index=mi
    if has_colors:
        ca=me.color_attributes.new(name='MineralColor',type='FLOAT_COLOR',domain='CORNER')
        for item,color in zip(ca.data,colors):item.color=color
    uv=me.uv_layers.new(name='UV_planar')
    for item,co in zip(uv.data,uvs):item.uv=co
for ob in source.objects:
    if ob.type=='EMPTY':exp.collection.objects.link(ob.copy())
bpy.context.window.scene=exp
bpy.ops.export_scene.gltf(filepath=os.path.join(out,'grotte1_interieur_export.glb'),export_format='GLB',use_active_scene=True,export_extras=True,export_yup=True,export_cameras=False,export_lights=False)
bpy.context.window.scene=source
bpy.ops.object.select_all(action='DESELECT')
bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
with open(os.path.join(out,'grotte1_interieur_export.glb'),'rb') as f:
    f.read(12);size,kind=struct.unpack('<II',f.read(8));g=json.loads(f.read(size))
result={'export_meshes':len(g['meshes']),'material_surfaces':sum(len(m['primitives']) for m in g['meshes']),'external_resources':[v.get('uri') for k in ['buffers','images'] for v in g.get(k,[]) if v.get('uri')],'original_plane_exported':any(n.get('name')=='Plane' for n in g['nodes'])}
