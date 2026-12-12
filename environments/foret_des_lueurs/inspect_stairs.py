import bpy,json
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from pathlib import Path
s=bpy.data.scenes['Scene'];bpy.context.window.scene=s
t=bpy.data.objects['Terrain_03_Monts_de_schiste'];bv=BVHTree.FromPolygons([t.matrix_world@v.co for v in t.data.vertices],[list(p.vertices) for p in t.data.polygons])
def g(x,y):
 p,*_=bv.ray_cast(Vector((x,y,150)),Vector((0,0,-1)));return round(p.z,2) if p else None
r={'file':bpy.data.filepath,'ascension':len([o for o in s.objects if o.name.startswith('Ascension')]),'grid':[[x,y,g(x,y)] for x in range(36,89,4) for y in range(44,97,4)]}
Path('environments/foret_des_lueurs/stairs_inspection.json').write_text(json.dumps(r))
