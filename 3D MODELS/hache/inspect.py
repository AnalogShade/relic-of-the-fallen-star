import bpy,json
from mathutils import Vector
result=[]
for o in bpy.data.objects:
 if any(s in o.name.lower() for s in ['billot','hache']):
  result.append(dict(name=o.name,vertices=len(o.data.vertices),location=list(o.location),dimensions=list(o.dimensions),bounds=[list(Vector(v)) for v in o.bound_box]))
print('AXE_REPORT',json.dumps(result))
