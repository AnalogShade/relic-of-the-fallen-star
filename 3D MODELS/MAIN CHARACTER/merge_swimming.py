import json, struct, pathlib, copy
root=pathlib.Path(__file__).resolve().parents[2]
dest=root/'godot/assets/characters/nael.glb'
src=pathlib.Path(__file__).parent/'swimming_source.glb'
def read(path):
    raw=path.read_bytes();length,kind=struct.unpack_from('<II',raw,12)
    doc=json.loads(raw[20:20+length]);offset=20+length
    size,kind=struct.unpack_from('<II',raw,offset)
    return doc,raw[offset+8:offset+8+size]
d,db=read(dest);s,sb=read(src)
backup=pathlib.Path(__file__).parent/'nael_before_swimming.glb'
if not backup.exists():backup.write_bytes(dest.read_bytes())
names={n.get('name'):i for i,n in enumerate(d['nodes'])}
views={};accessors={};binary=bytearray(db)
def accessor(index):
    if index in accessors:return accessors[index]
    a=copy.deepcopy(s['accessors'][index]);vindex=a['bufferView']
    if vindex not in views:
        v=copy.deepcopy(s['bufferViews'][vindex]);start=v.get('byteOffset',0)
        while len(binary)%4:binary.append(0)
        v['buffer']=0;v['byteOffset']=len(binary)
        binary.extend(sb[start:start+v['byteLength']]);views[vindex]=len(d['bufferViews']);d['bufferViews'].append(v)
    a['bufferView']=views[vindex];accessors[index]=len(d['accessors']);d['accessors'].append(a)
    return accessors[index]
old=copy.deepcopy(d['animations'])
added=[]
for animation in s['animations']:
    if animation['name'] not in ['Nael_Float','Nael_Swim']:continue
    assert animation['name'] not in [a['name'] for a in d['animations']]
    a=copy.deepcopy(animation)
    for sampler in a['samplers']:
        sampler['input']=accessor(sampler['input']);sampler['output']=accessor(sampler['output'])
    for channel in a['channels']:
        node=s['nodes'][channel['target']['node']]['name']
        assert node in names,node
        channel['target']['node']=names[node]
    d['animations'].append(a)
    added.append(a['name'])
assert d['animations'][:len(old)]==old
d['buffers'][0]['byteLength']=len(binary)
while len(binary)%4:binary.append(0)
j=json.dumps(d,separators=(',',':')).encode()
while len(j)%4:j+=b' '
raw=struct.pack('<III',0x46546c67,2,28+len(j)+len(binary))+struct.pack('<II',len(j),0x4e4f534a)+j+struct.pack('<II',len(binary),0x004e4942)+binary
dest.write_bytes(raw)
print(json.dumps({'added':added,'existing_animations_preserved':len(old),'bytes':len(raw)}))
