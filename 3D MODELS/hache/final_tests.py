from pathlib import Path
p=Path('godot/tests/axe_regression.gd');s=p.read_text(encoding='utf-8-sig');s=s.replace('\tplayer.global_position = Vector3(27, 3, -54)', '''\tvar visual = player.get_node("Nael")
\tvisual.set_process(false)
\tvisual.animator.play("Nael_FrontFlip_InPlace")
\tvisual.animator.seek(0.0, true)
\tawait process_frame
\tvar flip_start: Basis = held.global_basis
\tvisual.animator.seek(visual.animator.current_animation_length * 0.5, true)
\tawait process_frame
\tcheck(not held.global_basis.is_equal_approx(flip_start), "Hache tourne pendant le vrai salto")
\tcheck(held.global_basis.get_scale().is_equal_approx(Vector3.ONE), "Échelle du rig compensée pour une hache visible")
\tvisual.set_process(true)
\tplayer.global_position = Vector3(27, 3, -54)''');s=s.replace('\tvar saved_pos: Vector3 = shot.global_position','''\tplayer.global_position = target.global_position - player.get_node("Nael").global_basis.z.normalized()
\tplayer.active_axe_strike = true
\tplayer.active_claw_left = false
\tawait physics_frame
\tplayer.apply_claw_hit()
\tcheck(target.health == 25.0, "Coup de hache inflige 35 PV")
\tvar saved_pos: Vector3 = shot.global_position''');p.write_text(s,encoding='utf-8')
p=Path('godot/tests/axe_preview.gd');s=p.read_text(encoding='utf-8-sig').replace('player.get_node("Nael").animator.play', 'player.get_node("Nael").set_process(false)\n\tplayer.get_node("Nael").animator.play');p.write_text(s,encoding='utf-8')
