from pathlib import Path
p=Path('godot/scripts/held_equipment.gd');s=p.read_text(encoding='utf-8-sig').replace('\t\taxe.rotation =', '\t\taxe.scale = Vector3.ONE / skeleton.global_basis.get_scale()\n\t\taxe.rotation =');p.write_text(s,encoding='utf-8')
p=Path('godot/tests/axe_preview.gd');s=p.read_text(encoding='utf-8-sig').replace('"Nael_Idle"','"Nael_Idle_Breathe"');p.write_text(s,encoding='utf-8')
