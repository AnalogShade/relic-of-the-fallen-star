import bpy, math, os
from mathutils import Vector

folder = r'C:\Users\Utilisateur\Documents\Dev\Jeux\Relic of the fallen star\3D MODELS\camp de bandits'
previous = bpy.context.window.scene
scene = bpy.data.scenes.new('Tente_Bandits')
bpy.context.window.scene = scene

def material(name, color):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1)
    m.use_nodes = True
    bs = m.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Base Color'].default_value = (*color, 1)
    bs.inputs['Roughness'].default_value = .92
    bs.inputs['Metallic'].default_value = 0
    return m

canvas = material('Toile_ocre_usee', (.39, .27, .13))
patch = material('Toile_piece_rapiecee', (.25, .13, .065))
wood = material('Piquets_bois_sombre', (.16, .085, .035))
rope = material('Cordage_chanvre', (.40, .32, .19))
trim = material('Bordure_rouge_terre', (.28, .055, .025))

def mesh(name, v, f, mat):
    me = bpy.data.meshes.new(name)
    me.from_pydata(v, [], f)
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    return ob

def rod(name, a, b, radius, mat, sides=6):
    d = Vector(b)-Vector(a)
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=radius, depth=d.length, location=(Vector(a)+Vector(b))/2)
    o = bpy.context.object
    o.name = name
    o.rotation_euler = d.to_track_quat('Z','Y').to_euler()
    o.data.materials.append(mat)

# Two pitched cloth walls, slightly sagging between the ridge poles.
for side in [-1, 1]:
    v=[]
    for y, sag in [(-1.9,0), (0,.13), (1.9,0)]:
        v.extend([(side*1.65,y,.12),(side*.85,y,1.23-sag),(0,y,2.4-sag)])
    mesh('Toile_Gauche' if side<0 else 'Toile_Droite',v,[(0,3,4,1),(1,4,5,2),(3,6,7,4),(4,7,8,5)],canvas)
mesh('Fond_Toile',[(-1.65,1.9,.12),(1.65,1.9,.12),(0,1.9,2.4)],[(0,1,2)],canvas)
# Open entrance with pulled-back fabric, leaving a walkable opening.
mesh('Entree_Pan_Gauche',[(-1.65,-1.9,.12),(-.86,-2.02,.16),(-.54,-1.99,1.58),(0,-1.9,2.4)],[(0,1,2,3)],canvas)
mesh('Entree_Pan_Droit',[(1.65,-1.9,.12),(.86,-2.02,.16),(.54,-1.99,1.58),(0,-1.9,2.4)],[(3,2,1,0)],canvas)
mesh('Reprise_Toile',[(-.88,-.7,1.19),(-1.23,-.7,.72),(-1.23,.03,.70),(-.88,.03,1.17)],[(0,1,2,3)],patch)
for y in [-1.91,1.91]:
    rod('Mat_Faitage',(0,y,-.08),(0,y,2.52),.055,wood)
rod('Barre_Faitage',(0,-2.04,2.42),(0,2.04,2.42),.045,wood)
for x in [-1.65,1.65]:
    rod('Ourlet_Toile',(x,-1.9,.12),(x,1.9,.12),.027,trim)
    for y in [-1.65,1.65]:
        stake=(x*1.38,y*1.2,.10)
        rod('Hauban',(x*.52,y,1.25),stake,.016,rope,5)
        rod('Sardine', (stake[0],stake[1],-.12),(stake[0]+.06,stake[1],.27),.032,wood)
mesh('Tapis_Couchage',[(-.70,-.65,.035),(.70,-.65,.035),(.70,1.5,.035),(-.70,1.5,.035)],[(0,1,2,3)],patch)
for o in scene.objects:
    if o.type=='MESH':
        for m in o.data.materials:
            m.use_backface_culling=False
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.join(folder,'tente_bandits.glb'),export_format='GLB',use_active_scene=True,export_apply=True)
bpy.data.libraries.write(os.path.join(folder,'tente_bandits.blend'),{scene},fake_user=True)
bpy.context.window.scene=previous
result={'tent':os.path.join(folder,'tente_bandits.glb'),'objects':len(scene.objects),'faces':sum(len(o.data.polygons) for o in scene.objects if o.type=='MESH')}
