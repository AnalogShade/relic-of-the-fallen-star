"""Graft the shipped clips onto a new Blender skin without resampling channels."""
import json
import struct
from pathlib import Path


def read(path):
    raw = Path(path).read_bytes()
    length = struct.unpack_from('<I', raw, 12)[0]
    return json.loads(raw[20:20+length]), raw[28+length:]


def transfer(source, skin, output):
    old, data = read(source)
    doc, binary = read(skin)
    binary = bytearray(binary)
    names = {n['name']: i for i,n in enumerate(doc['nodes'])}
    old_names = [n['name'] for n in old['nodes']]
    original = [old_names[j] for j in old['skins'][0]['joints']][:24]
    assert doc['skins'][0]['joints'][:24] == [names[n] for n in original]
    for name in original:
        node = doc['nodes'][names[name]]
        parent = old['nodes'][old_names.index(name)]
        for prop, default in [('translation',[0]*3), ('scale',[1]*3), ('rotation',[0,0,0,1])]:
            values = parent.get(prop,default)
            assert max(abs(a-b) for a,b in zip(node.get(prop,default),values)) < .0001, name
            node[prop] = values
    # Keep the body first for effects which use the first skinned instance.
    doc['nodes'][names['Armature']]['children'] = [names[k] for k in ['char1','Cape','Hips']]
    for mat in doc['materials']:
        pbr = mat['pbrMetallicRoughness']
        for role, texture in [('normal',mat['normalTexture']), ('albedo',pbr['baseColorTexture']),
                              ('orm',pbr['metallicRoughnessTexture'])]:
            image = doc['images'][doc['textures'][texture['index']]['source']]
            image['name'] = mat['name']+'_'+role
    accessors = {}
    def copy(index):
        if index in accessors:
            return accessors[index]
        a = old['accessors'][index].copy()
        view = old['bufferViews'][a['bufferView']].copy()
        start = view.get('byteOffset',0)
        binary.extend(bytes(-len(binary)%4))
        view['byteOffset'] = len(binary)
        binary.extend(data[start:start+view['byteLength']])
        a['bufferView'] = len(doc['bufferViews'])
        doc['bufferViews'].append(view)
        accessors[index] = len(doc['accessors'])
        doc['accessors'].append(a)
        return accessors[index]
    for clip in old['animations']:
        for channel in clip['channels']:
            target = channel['target']
            target['node'] = names[old_names[target['node']]]
        for sampler in clip['samplers']:
            for role in ('input','output'):
                sampler[role] = copy(sampler[role])
    assert len(old['animations']) >= 21
    doc['animations'] = old['animations']
    doc['buffers'][0]['byteLength'] = len(binary)
    binary.extend(bytes(-len(binary)%4))
    header = json.dumps(doc,separators=(',',':')).encode()
    header += b' '*(-len(header)%4)
    raw = struct.pack('<5I',0x46546C67,2,28+len(header)+len(binary),len(header),0x4E4F534A)
    Path(output).write_bytes(raw+header+struct.pack('<II',len(binary),0x004E4942)+binary)


if __name__ == '__main__':
    import sys
    transfer(*sys.argv[1:])
