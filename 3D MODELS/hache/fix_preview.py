from pathlib import Path
p=Path('godot/tests/axe_preview.gd');s=p.read_text(encoding='utf-8-sig').replace('\\n','\n').replace('\\t','\t');p.write_text(s,encoding='utf-8')
