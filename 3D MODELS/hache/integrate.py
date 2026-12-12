from pathlib import Path
root=Path('godot')
def edit(p,f):
 p=root/p;s=p.read_text(encoding='utf-8-sig');p.write_text(f(s),encoding='utf-8')
edit(Path('scripts/inventory.gd'),lambda s:s.replace('const ITEMS := {','const ITEMS := {\n\t"axe": {"name": "Hache du camp", "description": "Clic gauche : frapper.\\nCtrl + clic gauche : lancer.\\nF près de la hache : la récupérer.", "icon": "res://assets/ui/items/axe.svg", "equipment": true},').replace('var equipped := ""','var equipped := ""\nvar axe_state: Dictionary = {}'))
edit(Path('scripts/held_equipment.gd'),lambda s:s.replace('var rod: Node3D','var rod: Node3D\nvar axe: Node3D').replace('\trod.visible =', '\tif not is_instance_valid(axe):\n\t\tvar attachment := BoneAttachment3D.new()\n\t\tattachment.name = "AxeHand"\n\t\tskeleton.add_child(attachment)\n\t\tattachment.bone_idx = skeleton.find_bone("RightHand")\n\t\taxe = preload("res://assets/items/axe.glb").instantiate()\n\t\tattachment.add_child(axe)\n\t\taxe.rotation = Vector3(0, 0, -PI * 0.5)\n\taxe.visible = get_node("/root/Inventory").equipped == "axe"\n\trod.visible ='))
edit(Path('scripts/player.gd'),lambda s:s.replace('var claw_requested := false','var claw_requested := false\nvar axe_throw_requested := false\nvar active_axe_strike := false').replace('\t\t\t\trequest_claw()','\t\t\t\tif event.ctrl_pressed and get_node("/root/Inventory").equipped == "axe":\n\t\t\t\t\taxe_throw_requested = true\n\t\t\t\telse:\n\t\t\t\t\trequest_claw()').replace('\tif fireball_requested:', '\tif axe_throw_requested:\n\t\taxe_throw_requested = false\n\t\tthrow_axe()\n\tif fireball_requested:',1).replace('\tactive_claw_left = claw_chain_count', '\tactive_axe_strike = get_node("/root/Inventory").equipped == "axe"\n\tactive_claw_left = not active_axe_strike and claw_chain_count').replace('if effective_dist > claw_range or', 'if effective_dist > (2.3 if active_axe_strike else claw_range) or').replace('enemy.take_damage(claw_damage * (left_claw_damage_multiplier if active_claw_left else 1.0), global_position)','enemy.take_damage(35.0 if active_axe_strike else claw_damage * (left_claw_damage_multiplier if active_claw_left else 1.0), global_position)').replace('var strike_name := "Griffe gauche puissante" if active_claw_left else "Coup de griffe"','var strike_name := "Coup de hache" if active_axe_strike else ("Griffe gauche puissante" if active_claw_left else "Coup de griffe")')+'''
func throw_axe() -> bool:
	var bag := get_node("/root/Inventory")
	if bag.equipped != "axe" or is_attacking or swimming or rest_state != "" or _is_ui_blocking() or not is_on_floor(): return false
	var camera := get_viewport().get_camera_3d()
	var direction := -camera.global_basis.z if camera else $Nael.global_basis.z
	direction.y = clampf(direction.y + 0.25, 0.12, 0.65)
	direction = direction.normalized()
	var projectile := preload("res://scripts/world_axe.gd").new()
	get_tree().current_scene.add_child(projectile)
	projectile.global_position = global_position + Vector3.UP * 1.15 + direction * 0.55
	projectile.last_safe = global_position + Vector3.UP * 0.3
	projectile.shooter = self
	projectile.velocity = direction * 14.0
	projectile.flight = true
	bag.equipment.erase("axe")
	bag.equipped = ""
	projectile.store_state()
	bag.changed.emit()
	claw_requested = false
	claw_buffer_remaining = 0.0
	$Nael.play_claw(false)
	return true
''')
edit(Path('scripts/save_manager.gd'),lambda s:s.replace('"equipped": inv_equipped','"equipped": inv_equipped,\n\t\t\t"axe_state": inventory.axe_state if inventory else {}').replace('inventory.equipped = str(inv_data.get("equipped", ""))','inventory.equipped = str(inv_data.get("equipped", ""))\n\t\tinventory.axe_state = inv_data.get("axe_state", {})'))
edit(Path('project.godot'),lambda s:s.replace('[autoload]','[autoload]\nAxeManager="*res://scripts/axe_manager.gd"'))
edit(Path('scenes/world/camp_bandits.tscn'),lambda s:s.replace('[sub_resource type="StandardMaterial3D" id="StandardMaterial3D_vwayy"]','[ext_resource type="Script" path="res://scripts/camp_axe.gd" id="axe_pickup"]\n\n[sub_resource type="StandardMaterial3D" id="StandardMaterial3D_vwayy"]').replace('[node name="Camp_Billot_Hache_Rochers" type="MeshInstance3D" parent="." unique_id=1419559976]','[node name="Camp_Billot_Hache_Rochers" type="MeshInstance3D" parent="." unique_id=1419559976]\nscript = ExtResource("axe_pickup")'))
