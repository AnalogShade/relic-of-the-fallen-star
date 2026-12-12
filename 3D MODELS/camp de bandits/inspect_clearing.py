import bpy, json
from pathlib import Path
out=Path(r'C:\Users\Utilisateur\Documents\Dev\Jeux\Relic of the fallen star\3D MODELS\camp de bandits')
data={'collections':[c.name for c in bpy.data.collections if 'sources' in c.name.lower()], 'nearby':[{'name':o.name,'loc':list(o.location),'collection':[c.name for c in o.users_collection]} for o in bpy.data.objects if 15<o.location.x<30 and 49<o.location.y<71]}
(out/'clearing_survey.json').write_text(json.dumps(data,indent=2),encoding='utf-8')
