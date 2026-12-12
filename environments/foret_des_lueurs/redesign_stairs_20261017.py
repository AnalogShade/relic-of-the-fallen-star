import bpy, math, json, hashlib, runpy
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
ROOT=Path(bpy.data.filepath).parent
scene=bpy.data.scenes['Scene']; bpy.context.window.scene=scene
terrain=bpy.data.objects['Terrain_03_Monts_de_schiste']
vs=[];fs=[]
for terrain in [o for o in scene.objects if o.name.startswith(('Terrain_03_','Terrain_05_'))]:
 offset=len(vs);vs.extend([terrain.matrix_world@v.co for v in terrain.data.vertices]);fs.extend([[offset+i for i in p.vertices] for p in terrain.data.polygons])
bv=BVHTree.FromPolygons(vs,fs)
def ground(x,y):
 p,*_=bv.ray_cast(Vector((x,y,160)),Vector((0,0,-1))); return p.z if p else -20
# Preserve the ruin and all interior steps exactly; only replace exterior ascent.
def fingerprint():
 return hashlib.sha256(str([(o.name,[tuple(v.co) for v in o.data.vertices],list(o.matrix_world)) for o in scene.objects if o.type=='MESH' and o.name.startswith('Vigie_')]).encode()).hexdigest()
before=fingerprint()
for o in list(bpy.data.objects):
 if o.name.startswith('Ascension_'): bpy.data.objects.remove(o,do_unlink=True)
col=bpy.data.collections['24 • Ascension — marches en schiste']; marks=bpy.data.collections['25 • Ascension — bornes et paliers']
helpers=runpy.run_path(str(ROOT/'build_watchtower.py'));slab=helpers['slab'];mesh=helpers['mesh']
stones=[bpy.data.materials['Schiste • '+str(i)] for i in range(3)];moss=bpy.data.materials['Mousse velours']
start=9.80; end=44.34137908935547; n=300
# One full winding ascent following rising terrain contours. Final approach due north, on portal axis.
angle0=math.atan2(49-77,49-66); angle1=-math.pi/2-math.tau
points=[]
for i in range(n+1):
 t=i/n; z=start+(end-start)*t; a=angle0+(angle1-angle0)*t
 lo,hi=0.,55.
 for _ in range(24):
  r=(lo+hi)/2
  # Include uphill edge of broad stairs, not just center.
  h=max(ground(66+(r+d)*math.cos(a),77+(r+d)*math.sin(a)) for d in [-1.6,0,1.6])
  if h>z-.28: lo=r
  else: hi=r
 r=(lo+hi)/2
 if t>.65: r=max(r,9.8)
 x,y=66+r*math.cos(a),77+r*math.sin(a)
 points.append((x,y,z))
# Extend final level landing through the open arch to courtyard floor.
points[-1]=(66,67.2,end)
for j in range(1,13):
 a=-math.pi/2-j/12*math.pi/2
 points.append((66+2*math.cos(a),69.2+2*math.sin(a),end))
points.extend([(64,69.2+j*.4,end) for j in range(1,11)])
# Smooth contour changes before forming the stair ribbon; avoid pinched inner turns.
for _ in range(5):
 old=points[:]
 for i in range(2,len(points)-2):
  if i>=n+1: continue
  x=sum(old[i+j][0]*w for j,w in [(-2,1),(-1,4),(0,6),(1,4),(2,1)])/16
  y=sum(old[i+j][1]*w for j,w in [(-2,1),(-1,4),(0,6),(1,4),(2,1)])/16
  points[i]=(x,y,old[i][2])
# Cap the actual collision grade, including slow horizontal progress at the summit.
for i in range(len(points)-2,-1,-1):
 x,y,z=points[i]; nxt=points[i+1]; rise=min(.16,.35*math.dist(points[i][:2],nxt[:2]))
 points[i]=(x,y,max(z,nxt[2]-rise))
first=points[0]; entry=(52,44,ground(52,44)+.04)
approach=[]
for j in range(14):
 t=j/14
 approach.append(tuple(entry[k]*(1-t)+first[k]*t for k in range(3)))
points=approach+points
verts=[];faces=[];route=[]
for i,p in enumerate(points):
 prev=points[max(0,i-1)];nxt=points[min(len(points)-1,i+1)]
 dx,dy=nxt[0]-prev[0],nxt[1]-prev[1]; l=math.hypot(dx,dy);dx/=l;dy/=l
 a=math.atan2(dy,dx)-math.pi/2
 depth=max(.72,math.dist(p[:2],nxt[:2])+.16)
 slab('Ascension_Marche_%03d'%i,*p,3.15,depth,.28,a,col,stones)
 support=max(.0,p[2]-.28-ground(*p[:2])+.25)
 courses=math.ceil(support/.48)
 for k in range(courses):
  top=p[2]-.28-k*.48
  slab('Ascension_Soubassement_%03d_%02d'%(i,k),p[0],p[1],top,3.12,depth,.49,a,col,stones)
 route.append([*p,a])
 # Continuous collision ribbon specific to exterior stairs, full width.
 verts.extend([(p[0]-dy*1.48,p[1]+dx*1.48,p[2]+.025),(p[0],p[1],p[2]+.025),(p[0]+dy*1.48,p[1]-dx*1.48,p[2]+.025)])
 if i:
  j=3*i;faces.extend([(j-3,j-2,j+1,j),(j-2,j-1,j+2,j+1)])
 if i%18==8:
  slab('Ascension_Mousse_%03d'%i,p[0]-dy*1.3,p[1]+dx*1.3,p[2]+.015,.25,depth*.75,.035,a,marks,[moss]*3)
 if i%36==16:
  slab('Ascension_Palier_%03d'%i,*p,3.8,depth,.5,a,marks,stones)
rampcol=bpy.data.collections.new('26 • Ascension — collision douce');scene.collection.children.link(rampcol)
ramp=mesh('Ascension_Collision',verts,faces,rampcol,stones);ramp.hide_render=True;ramp.hide_set(True)
assert fingerprint()==before
removed={}; removed_names=[]
for tree_name in [o.name for o in scene.objects if o.name.startswith('Wood_')]:
 o=bpy.data.objects.get(tree_name)
 if not o.name.startswith('Wood_') or o.type!='MESH': continue
 base=o.matrix_world.translation
 if not any(math.hypot(p[0]-base.x,p[1]-base.y)<5.0 and base.z-1<p[2]<base.z+o.dimensions.z+1 for p in points): continue
 for name in [o.name,o.name.replace('Wood_','Leaves_',1)]:
  tree=bpy.data.objects.get(name)
  if tree:
   removed[name]=[list(tree.matrix_world@v.co) for v in tree.data.vertices]
   removed_names.append(name)
   bpy.data.objects.remove(tree,do_unlink=True)
(ROOT/'stairs_removed_trees.json').write_text(json.dumps(removed))
out=ROOT/'Foret_des_lueurs14.blend'
scene['exterior_stairs_source']='Foret_des_lueurs13.blend; exterior only, ruin fingerprint preserved'
bpy.ops.wm.save_as_mainfile(filepath=str(out))
report={'source':str(ROOT/'Foret_des_lueurs13.blend'),'blend':str(out),'route':route,'steps':len(route),'removed_trees':removed_names,'ruin_unchanged':True,'ruin_sha256':before,'max_rise':max(b[2]-a[2] for a,b in zip(points,points[1:])),'length':sum(math.dist(a[:2],b[:2]) for a,b in zip(points,points[1:]))}
(ROOT/'stairs_route_20261017.json').write_text(json.dumps(report,indent=2))
(ROOT.parents[1]/'godot/tests/vigie_route.json').write_text(json.dumps(report))
runpy.run_path(str(ROOT/'export_vigie.py'))
print(json.dumps({k:v for k,v in report.items() if k!='route'}))









