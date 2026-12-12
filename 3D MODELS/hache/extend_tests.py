from pathlib import Path
p=Path('godot/tests/axe_regression.gd');s=p.read_text(encoding='utf-8-sig');at='\tprint("AXE_FAILURES ", failures)';s=s.replace(at,'''\tplayer = get_first_node_in_group("player")
\tplayer.set_physics_process(false)
\tvar target = preload("res://tests/axe_target.gd").new()
\tcurrent_scene.add_child(target)
\ttarget.add_to_group("enemies")
\ttarget.collision_layer = 4
\tvar shape := CollisionShape3D.new()
\tvar sphere := SphereShape3D.new()
\tsphere.radius = 0.5
\tshape.shape = sphere
\ttarget.add_child(shape)
\ttarget.global_position = Vector3(26, 9, -55)
\tvar shot = preload("res://scripts/world_axe.gd").new()
\tcurrent_scene.add_child(shot)
\tshot.global_position = target.global_position + Vector3(0,0,2)
\tshot.velocity = Vector3(0,0,-14)
\tshot.shooter = player
\tshot.flight = true
\tshot.last_safe = shot.global_position
\tbag.equipment.erase("axe")
\tbag.equipped = ""
\tfor i in range(20): await physics_frame
\tcheck(target.health == 60.0 and shot.attached_enemy == target, "Impact inflige 40 PV et hache reste sur ennemi")
\ttarget.global_position.x += 1
\tawait physics_frame
\tcheck(shot.global_position.x > 26.5, "Hache suit ennemi touché")
\tvar saved_pos: Vector3 = shot.global_position
\tvar manager = root.get_node("SaveManager")
\tvar path: String = manager.save_game("Test hache", "user://saves/axe_regression_temp.json")
\tvar data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
\tcheck(data.inventory.axe_state.has("position"), "Sauvegarde conserve position de hache lancée")
\tawait manager.apply_save_data(data)
\tfor i in range(8): await physics_frame
\taxes = get_nodes_in_group("world_axe")
\tcheck(axes.size() == 1 and axes[0].global_position.distance_to(saved_pos) < 1.0, "Chargement restaure une seule hache près du dernier impact")
\tDirAccess.remove_absolute(path)
\tprint("AXE_FAILURES ", failures)''');p.write_text(s,encoding='utf-8')
