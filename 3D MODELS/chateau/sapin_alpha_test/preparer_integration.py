from pathlib import Path
import struct,json,shutil
root=Path(__file__).resolve().parents[3]
game=root/'godot';backup=root/'diagnostics/sapins_jeu_20261030/before';backup.mkdir(parents=True,exist_ok=True)
for rel in ['scripts/open_world.gd','assets/environment/foliage_alpha/manifest.json','scenes/vegetation/sapin_elance.tscn']:
    dst=backup/rel;dst.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(game/rel,dst)
p=game/'assets/environment/vegetation/sapin_alpha.glb';data=p.read_bytes();n=struct.unpack_from('<I',data,12)[0];j=json.loads(data[20:20+n]);binary=data[20+n:]
for m in j.get('materials',[]):
    if 'Aiguilles' in m.get('name',''):
        m['alphaMode']='MASK';m['alphaCutoff']=.35;m['doubleSided']=True
text=json.dumps(j,ensure_ascii=False,separators=(',',':')).encode();text+=b' '*((-len(text))%4)
p.write_bytes(struct.pack('<III',0x46546c67,2,20+len(text)+len(binary))+struct.pack('<II',len(text),0x4e4f534a)+text+binary)
p=game/'assets/environment/foliage_alpha/manifest.json';a=json.loads(p.read_text());a=[x for x in a if x['path']!='Sectors/WesternPlains/ChateauDesPlaines/CastlePreserved'];p.write_text(json.dumps(a,ensure_ascii=False,indent='\t')+'\n',encoding='utf8')
