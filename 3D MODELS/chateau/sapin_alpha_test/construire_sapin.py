import bpy, math, random, os, json
from mathutils import Vector, Quaternion

OUT = os.path.dirname(__file__)
rng = random.Random(731)
scene = bpy.context.scene
assert not bpy.data.collections.get('TEST • Sapin à branches alpha'), 'Test already exists'
col = bpy.data.collections.new('TEST • Sapin à branches alpha')
scene.collection.children.link(col)
root = bpy.data.objects.new('Sapin alpha • TEST 01', None)
col.objects.link(root)
root.location = (-15.0, 20.5, 0)
root['reference'] = 'Édition / Arbre_3 — hauteur 6 m'
root['technique'] = 'Branches en plans courbés croisés ; atlas RGBA 4 variantes ; aucun cône de feuillage'

img = bpy.data.images.load(os.path.join(OUT, 'sapin_branches_atlas_rgba.png'), check_existing=True)
img.alpha_mode = 'STRAIGHT'
img.pack()
mat = bpy.data.materials.new('Sapin • Aiguilles atlas alpha double face')
mat.use_nodes = True
mat.surface_render_method = 'DITHERED'
mat.use_backface_culling = False
n = mat.node_tree.nodes
p = n.get('Principled BSDF')
p.inputs['Roughness'].default_value = .86
p.inputs['Specular IOR Level'].default_value = .23
tex = n.new('ShaderNodeTexImage'); tex.image = img; tex.interpolation = 'Linear'; tex.extension = 'CLIP'
tex.location = (-420, 100)
mat.node_tree.links.new(tex.outputs['Color'], p.inputs['Base Color'])
mat.node_tree.links.new(tex.outputs['Alpha'], p.inputs['Alpha'])
verts, faces, uvs = [], [], []
cards = 0

def card(z, angle, length, width, slope, roll, variant):
    global cards
    radial = Vector((math.cos(angle), math.sin(angle), 0))
    side = Vector((-math.sin(angle), math.cos(angle), 0))
    axis = (radial + Vector((0,0,slope))).normalized()
    side = Quaternion(axis, roll) @ side
    normal = side.cross(axis).normalized()
    start = len(verts)
    # Four segments along the branch and two across: a subtle central fold.
    for j in range(5):
        t = j/4
        center = radial * (.045 + length*t) + Vector((0,0,z + length*(slope*t - .13*math.sin(math.pi*t))))
        for k in range(3):
            s = k/2
            v = center + side*((s-.5)*width) + normal*((1-abs(2*s-1))*.07*width*math.sin(math.pi*t))
            verts.append(tuple(v))
    tile_x = variant % 2; tile_y = 1-variant//2
    for j in range(4):
        for k in range(2):
            ids = (start+j*3+k,start+j*3+k+1,start+(j+1)*3+k+1,start+(j+1)*3+k)
            faces.append(ids)
            uvs.append([((tile_x + s)/2, (tile_y + t)/2) for s,t in [(k/2,j/4),((k+1)/2,j/4),((k+1)/2,(j+1)/4),(k/2,(j+1)/4)]])
    cards += 1

for tier in range(14):
    f = tier/13
    z = 1.10 + 4.35*f
    length = 2.18*(1-f)**.85 + .18
    count = round(10 - 5*f)
    phase = tier*2.399963
    for b in range(count):
        a = phase + b*math.tau/count + rng.uniform(-.12,.12)
        l = length*rng.uniform(.88,1.1)
        w = l*rng.uniform(.75,.94)
        zz = z+rng.uniform(-.11,.11)
        slope = -.12 + .6*f
        variant = rng.randrange(4) if f < .7 else rng.choice([1,2,3])
        card(zz,a,l,w,slope,rng.uniform(-.23,.23),variant)
        card(zz+.02,a,l*.96,w*.75,slope,rng.uniform(.9,1.22),variant)
# Vertical terminal shoots complete the pointed crown.
for j in range(3):
    card(5.28,j*math.tau/3,.28,.48,2.4,j*.15,2)
mesh = bpy.data.meshes.new('Sapin • Plans courbés UV atlas 4 branches')
mesh.from_pydata(verts, [], faces); mesh.update()
uv = mesh.uv_layers.new(name='Branches_Atlas_2x2')
for poly, coords in zip(mesh.polygons, uvs):
    for li, coord in zip(poly.loop_indices, coords): uv.data[li].uv = coord
fol = bpy.data.objects.new('Sapin alpha • Branches texturées',mesh)
col.objects.link(fol); fol.parent=root; mesh.materials.append(mat)
fol['nombre_plans'] = cards
fol['variantes_atlas'] = 4

# A single tapered, gently irregular woody trunk, visible between branch tiers.
tv, tf = [], []
for j in range(13):
    t=j/12; z=5.88*t; radius=.19*(1-t)**1.1+.014
    for k in range(12):
        a=k*math.tau/12
        r=radius*(1+.07*math.sin(k*3.7+j*.8))
        tv.append((math.cos(a)*r+.035*math.sin(t*5), math.sin(a)*r, z))
for j in range(12):
    for k in range(12):
        tf.append((j*12+k,j*12+(k+1)%12,(j+1)*12+(k+1)%12,(j+1)*12+k))
tf.extend([tuple(reversed(range(12))),tuple(range(144,156))])
tm=bpy.data.meshes.new('Sapin • Tronc effilé'); tm.from_pydata(tv,[],tf); tm.update()
tr=bpy.data.objects.new('Sapin alpha • Tronc',tm); col.objects.link(tr); tr.parent=root
bark=bpy.data.materials.new('Sapin • Écorce brune'); bark.use_nodes=True
bn=bark.node_tree.nodes; bp=bn.get('Principled BSDF'); bp.inputs['Roughness'].default_value=.95
noise=bn.new('ShaderNodeTexNoise'); noise.inputs['Scale'].default_value=9
coord=bn.new('ShaderNodeTexCoord'); mapping=bn.new('ShaderNodeVectorMath'); mapping.operation='MULTIPLY'; mapping.inputs[1].default_value=(6,6,.55)
bark.node_tree.links.new(coord.outputs['Generated'],mapping.inputs[0]); bark.node_tree.links.new(mapping.outputs['Vector'],noise.inputs['Vector'])
ramp=bn.new('ShaderNodeValToRGB'); ramp.color_ramp.elements[0].color=(.045,.018,.009,1); ramp.color_ramp.elements[1].color=(.23,.115,.045,1)
bark.node_tree.links.new(noise.outputs['Fac'],ramp.inputs[0]); bark.node_tree.links.new(ramp.outputs['Color'],bp.inputs['Base Color'])
bump=bn.new('ShaderNodeBump'); bump.inputs['Strength'].default_value=.3; bump.inputs['Distance'].default_value=.045
bark.node_tree.links.new(noise.outputs['Fac'],bump.inputs['Height']); bark.node_tree.links.new(bump.outputs['Normal'],bp.inputs['Normal']);tm.materials.append(bark)
for p in tm.polygons: p.use_smooth=True

bpy.ops.object.select_all(action='DESELECT')
fol.select_set(True); tr.select_set(True); bpy.context.view_layer.objects.active=fol
bpy.context.view_layer.update()
for a in bpy.context.screen.areas:
    if a.type=='VIEW_3D':
        a.spaces.active.shading.type='MATERIAL'
        a.spaces.active.overlay.show_overlays=False
        a.spaces.active.region_3d.view_location=root.location+Vector((0,0,3))
        a.spaces.active.region_3d.view_distance=11
        a.spaces.active.region_3d.view_rotation=Vector((8,-12,5)).to_track_quat('Z','Y')
        a.spaces.active.region_3d.view_perspective='PERSP'

# Save a self-contained reusable asset and a new scene version.
bpy.data.libraries.write(os.path.join(OUT,'Sapin_alpha_collection.blend'), {col}, fake_user=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.path.dirname(OUT),'Chateau_007_sapin_alpha.blend'))
result={'file':bpy.data.filepath,'collection':col.name,'cards':cards,'triangles_foliage':len(faces)*2,'atlas':list(img.size),'blender':bpy.app.binary_path}
with open(os.path.join(OUT,'validation.json'),'w',encoding='utf8') as f: json.dump(result,f,indent=2,ensure_ascii=False)
