"""Supplement only: preserve every existing branch and the trunk exactly."""
import bpy, math, random, os, hashlib, json
from mathutils import Vector
out=os.path.dirname(__file__)
root=bpy.data.objects['Sapin alpha • TEST 01']
col=root.users_collection[0]
assert not bpy.data.objects.get('Sapin alpha • Petites pousses de cime')
old=bpy.data.objects['Sapin alpha • Branches texturées']
before=[tuple(v.co) for v in old.data.vertices]
rng=random.Random(193)
verts=[];faces=[];uvs=[]
for tier in range(10):
    f=tier/9
    z=3.65+2.0*f
    for b in range(5):
        a=b*math.tau/5+tier*2.399963+rng.uniform(-.13,.13)
        radial=Vector((math.cos(a),math.sin(a),0))
        side=Vector((-math.sin(a),math.cos(a),0))
        length=(.32-.17*f)*rng.uniform(.9,1.1)
        rise=(.33-.08*f)*rng.uniform(.9,1.1)
        width=(.46-.22*f)*rng.uniform(.9,1.1)
        start=len(verts)
        for j in range(4):
            t=j/3
            center=radial*(.015+length*t)+Vector((.035*math.sin(z/5.88*5),0,z+rise*t))
            for k in range(3):
                s=k/2
                co=center+side*((s-.5)*width)+radial*((1-abs(s*2-1))*.025*math.sin(math.pi*t))
                verts.append(tuple(co))
        # Use only the green upper part of the same existing sprays, excluding bare stems.
        variant=rng.choice([0,1,2]);tx=variant%2;ty=1-variant//2
        for j in range(3):
            for k in range(2):
                faces.append((start+j*3+k,start+j*3+k+1,start+(j+1)*3+k+1,start+(j+1)*3+k))
                uvs.append([((tx+u)/2,(ty+.25+.75*v)/2) for u,v in [(k/2,j/3),((k+1)/2,j/3),((k+1)/2,(j+1)/3),(k/2,(j+1)/3)]])
me=bpy.data.meshes.new('Sapin • Pousses courtes près du tronc');me.from_pydata(verts,[],faces);me.update()
uv=me.uv_layers.new(name='Branches_Atlas_2x2')
for p,coords in zip(me.polygons,uvs):
    for li,c in zip(p.loop_indices,coords):uv.data[li].uv=c
ob=bpy.data.objects.new('Sapin alpha • Petites pousses de cime',me);col.objects.link(ob);ob.parent=root
me.materials.append(old.data.materials[0])
ob['description']='50 pousses courtes ascendantes près du tronc, de 3,65 à 5,9 m ; texture existante, partie verte sans tige nue'
assert before==[tuple(v.co) for v in old.data.vertices]
bpy.context.view_layer.update()
bpy.data.libraries.write(os.path.join(out,'Sapin_alpha_collection_cime.blend'),{col},fake_user=True)
bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
result={'added_shoots':50,'added_triangles':len(faces)*2,'original_branches_unchanged':True,'saved':bpy.data.filepath}
with open(os.path.join(out,'validation_cime.json'),'w',encoding='utf8') as f:json.dump(result,f,indent=2,ensure_ascii=False)
