"""Initial editable controls for the 22 m stream trial. Does not overwrite edits."""
import json
import math
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'godot/assets/environment/stream_grass_trial'
MAPS = OUT / 'maps'
MAPS.mkdir(exist_ok=True)
N = 256

def save_map(name, sample):
    path = MAPS / (name+'.png')
    if not path.exists():
        im = Image.new('L', (N, N))
        im.putdata([round(255*max(0,min(1,sample(x/(N-1), y/(N-1)))))
                    for y in range(N) for x in range(N)])
        im.save(path)
    return 'res://assets/environment/stream_grass_trial/maps/'+name+'.png'

save_map('density', lambda u,v: .78+.13*math.sin(u*17)*math.sin(v*13))
save_map('size', lambda u,v: .25+.18*math.sin(u*9+v*8))
# Field influence is deliberately local; this is not a castle-wide change.
field = lambda u,v: max(0, 1-math.hypot((u-.25)/.42,(v-.30)/.48))
save_map('field_region', field)
catalog = json.loads((OUT/'catalog.json').read_text('utf-8'))
for entry in catalog['variants']:
    family = entry['family']
    odds = lambda u,v,f=family: {'base':.86,'tuft':.13,'tall':.14}[f]
    # 3 base models, 21 tuft models, 3 tall models: family totals, not per-model bias.
    count = sum(v['family']==family for v in catalog['variants'])
    entry['weight'] = 1.0/count
    entry['probability_map'] = save_map('probability_'+entry['id'], odds)
(OUT/'catalog.json').write_text(json.dumps(catalog,ensure_ascii=False,indent=2),'utf-8')
settings = {'enabled':True,'rect':[-2,-6,22,22],'seed':3102026,'spacing':.30,
    'density_map':'res://assets/environment/stream_grass_trial/maps/density.png',
    'size_map':'res://assets/environment/stream_grass_trial/maps/size.png',
    'field_map':'res://assets/environment/stream_grass_trial/maps/field_region.png',
    'suitability_map':'res://assets/environment/stream_grass_trial/maps/allowed_ground.png'}
if not (OUT/'settings.json').exists():
    (OUT/'settings.json').write_text(json.dumps(settings,indent=2),'utf-8')
print('Editable maps ready:',len(catalog['variants']),'model probability maps')
