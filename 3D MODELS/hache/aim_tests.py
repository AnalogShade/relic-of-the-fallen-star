from pathlib import Path
p=Path('godot/tests/axe_regression.gd');s=p.read_text(encoding='utf-8-sig');s=s.replace('\tcheck(not bag.equipment.has("axe") and bag.equipped == "", "Lancer retire équipement et inventaire")','''\tcheck(not bag.equipment.has("axe") and bag.equipped == "", "Lancer retire équipement et inventaire")
\tvar launched = get_first_node_in_group("world_axe")
\tcheck(absf(launched.global_basis.z.y) < 0.001, "Axe de rotation horizontal perpendiculaire à la trajectoire")
\tvar spin_axis: Vector3 = launched.model.global_basis.z
\tfor i in range(2): await physics_frame
\tcheck(launched.model.global_basis.z.is_equal_approx(spin_axis), "Rotation bout sur bout sans changement d’axe")''');s=s.replace('\tshape.shape = sphere','\tshape.name = "CollisionShape3D"\n\tshape.shape = sphere');s=s.replace('\tDirAccess.remove_absolute(path)','''\tDirAccess.remove_absolute(path)
\tplayer = get_first_node_in_group("player")
\tplayer.global_position = Vector3(27,3,-54)
\tfor i in range(90): await physics_frame
\tplayer.cancel_claw()
\tplayer.set_physics_process(false)
\tvar aim_target = preload("res://tests/axe_target.gd").new()
\tcurrent_scene.add_child(aim_target)
\taim_target.add_to_group("enemies")
\taim_target.collision_layer = 4
\tvar aim_shape := CollisionShape3D.new()
\taim_shape.name = "CollisionShape3D"
\taim_shape.shape = sphere
\taim_target.add_child(aim_shape)
\taim_target.global_position = player.global_position + Vector3(0,1,-4)
\tvar camera := Camera3D.new()
\tcurrent_scene.add_child(camera)
\tcamera.global_position = player.global_position + Vector3(0,2,4)
\tcamera.look_at(aim_target.global_position)
\tcamera.current = true
\tbag.add_item("axe")
\tbag.equipped = "axe"
\tbag.changed.emit()
\tawait physics_frame
\tvar aim: Vector3 = player.axe_aim_point(camera, player.global_position + Vector3.UP * 1.15, -camera.global_basis.z)
\tcheck(aim.distance_to(aim_target.global_position) < 0.1, "Visée sélectionne le centre de l’ennemi")
\tcheck(player.throw_axe(), "Lancer réel sur cible visée")
\tfor i in range(40): await physics_frame
\tcheck(aim_target.health == 60.0, "Trajectoire balistique touche l’ennemi visé")''');p.write_text(s,encoding='utf-8')
