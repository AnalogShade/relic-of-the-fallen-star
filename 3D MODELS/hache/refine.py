from pathlib import Path
p=Path('3D MODELS/hache/build.py');s=p.read_text(encoding='utf-8-sig');s=s.replace("wood.diffuse_color=(.32,.19,.085,1);o.data.materials.append(wood)","wood.diffuse_color=(.32,.19,.085,1);wood.use_nodes=True;wood.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=wood.diffuse_color;o.data.materials.append(wood)")
s=s.replace('bm.to_mesh(o.data);bm.free()', '''unseen=set(bm.verts);groups=[]
while unseen:
 v=unseen.pop();stack=[v];group=[v]
 while stack:
  v=stack.pop()
  for e in v.link_edges:
   w=e.other_vert(v)
   if w in unseen:unseen.remove(w);stack.append(w);group.append(w)
 groups.append(group)
keep=max(groups,key=len)
bmesh.ops.delete(bm,geom=[v for g in groups if g is not keep for v in g],context='VERTS')
bm.to_mesh(o.data);bm.free()''')
s=s.replace("wood.diffuse_color=(.23,.105,.035,1)","wood.diffuse_color=(.23,.105,.035,1);wood.use_nodes=True;wood.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=wood.diffuse_color")
s=s.replace('steel.roughness=.45','steel.roughness=.45;steel.use_nodes=True;steel.node_tree.nodes[\'Principled BSDF\'].inputs[\'Base Color\'].default_value=steel.diffuse_color;steel.node_tree.nodes[\'Principled BSDF\'].inputs[\'Metallic\'].default_value=.75')
p.write_text(s,encoding='utf-8')
