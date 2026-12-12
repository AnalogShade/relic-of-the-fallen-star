"""Independent check of projected exported vertices against the actual ground mask."""
import hashlib
import json
import struct
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
DIR = ROOT/'godot/assets/environment/stream_grass_trial'
catalog = json.loads((DIR/'catalog.json').read_text('utf-8'))
layout = json.loads((DIR/'layout.json').read_text('utf-8'))
mask = np.array(Image.open(DIR/'maps/allowed_ground.png').convert('L'))
rect = np.array(layout['rect'])
checked = violations = 0
models = []
for entry in catalog['variants']:
    data = (ROOT/'godot'/entry['file'].removeprefix('res://')).read_bytes()
    size = struct.unpack_from('<I', data, 12)[0]
    gltf = json.loads(data[20:20+size])
    binary = data[28+size:]
    nodes = [n for n in gltf['nodes'] if n.get('name')=='GrassSource']
    assert len(nodes)==1 and len(gltf['nodes'])==1, entry['id']
    vertices = []
    for primitive in gltf['meshes'][nodes[0]['mesh']]['primitives']:
        accessor = gltf['accessors'][primitive['attributes']['POSITION']]
        view = gltf['bufferViews'][accessor['bufferView']]
        assert accessor['componentType']==5126 and accessor['type']=='VEC3'
        offset = view.get('byteOffset',0)+accessor.get('byteOffset',0)
        stride = view.get('byteStride',12)
        vertices.append(np.ndarray((accessor['count'],3),dtype='<f4',buffer=binary,
            offset=offset,strides=(stride,4)).copy())
    vertices = np.concatenate(vertices)
    height = np.ptp(vertices[:,1])
    assert abs(height-entry['source_height'])<.001
    assert abs(vertices[:,1].min())<.001
    for placement in layout['placements'].get(entry['id'],[]):
        p = np.array(placement)
        n = p[3:6]/np.linalg.norm(p[3:6])
        v = np.cross([0,1,0],n)
        skew = np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]])
        align = np.eye(3)+skew+skew@skew/(1+n[1])
        c,s = np.cos(p[6]),np.sin(p[6])
        yaw = np.array([[c,0,s],[0,1,0],[-s,0,c]])
        world = vertices*(p[7]/height)@(align@yaw).T+p[:3]
        uv = (world[:,[0,2]]-rect[:2])/rect[2:]
        inside = (uv>=0).all(axis=1)&(uv<1).all(axis=1)
        pixels = (uv*np.array([mask.shape[1],mask.shape[0]])).astype(int)
        pixels[:,0] = pixels[:,0].clip(0,mask.shape[1]-1)
        pixels[:,1] = pixels[:,1].clip(0,mask.shape[0]-1)
        violations += int((~inside|(mask[pixels[:,1],pixels[:,0]]<250)).sum())
        checked += len(vertices)
    models.append({'id':entry['id'],'instances':len(layout['placements'].get(entry['id'],[])),
        'mesh_height':float(height)})
protected = json.loads((ROOT/'diagnostics/stream_grass_trial/protected_hashes.json').read_text('utf-8-sig'))
for item in protected:
    assert hashlib.sha256(Path(item['Path']).read_bytes()).hexdigest().upper()==item['Hash']
assert violations==0, f'{violations} vertices project outside permitted grass'
assert sum(m['instances'] for m in models)==layout['total']
report = {'instances':layout['total'],'projected_vertices_checked':checked,
          'vertices_on_forbidden_ground':violations,'protected_shader_hashes_unchanged':True,
          'all_models_single_source':True,'models':models}
(ROOT/'diagnostics/stream_grass_trial/verification.json').write_text(json.dumps(report,indent=2),'utf-8')
print(json.dumps({k:v for k,v in report.items() if k!='models'}))
