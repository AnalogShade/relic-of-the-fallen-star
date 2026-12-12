extends SceneTree
## Headless regression test for the upgraded Cave Antechamber (textures, sign, grounding, portal safety).

var failures: Array[String] = []
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures.append(label)

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var loc := root.get_node("Localization")
	var original_language: String = loc.get_language()
	loc.set_language("fr")
	var room: Node3D = load("res://scenes/interiors/cave_room.tscn").instantiate()
	root.add_child(room)
	current_scene = room
	await frames(20)

	var arch := room.get_node("Architecture")
	var old_walls := arch.find_children("*Fond*", "MeshInstance3D", true, false)
	check(old_walls.size() == 1 and not old_walls[0].visible, "Echo_Fond-col hidden cleanly")

	var sign_meshes := arch.find_children("*Ecriteau*", "MeshInstance3D", true, false)
	check(sign_meshes.size() >= 4, "3D warning signpost meshes imported")

	var player: CharacterBody3D = room.get_node("Player")
	check(player.is_on_floor(), "Player grounded at entry spawn")

	var sign_node := room.get_node_or_null("CaveWarningSign")
	check(sign_node != null and sign_node.is_in_group("interactable"), "CaveWarningSign interactable exists")

	var portal := room.get_node("DepthsPortal")
	player.position = Vector3(0.65, 0.08, -6.2)
	player.velocity = Vector3.ZERO
	await frames(12)

	check(player.is_on_floor(), "Player grounded beside warning sign")
	check(sign_node.can_interact(), "Warning sign interactable on approach")
	check(not portal.dialog.visible, "Reading sign does not prematurely trigger DepthsPortal")

	check(sign_node.interaction_text() == "Lire l’écriteau", "French interaction prompt")
	sign_node.interact()
	await frames(6)
	var dlg := root.get_node_or_null("DialogueManager")
	check(dlg != null and dlg.is_open, "Interacting with sign opens DialogueManager")
	if dlg and dlg.is_open:
		var notice = dlg.notice
		check(notice.visible and not dlg.panel.visible, "Sign uses its own single-page layout")
		check(notice.message.text.contains("Un mal ancien") and notice.primary.text.contains("Espace"), "French inscription and close key")
		var pause_menu := root.get_node("PauseMenu")
		pause_menu.open()
		pause_menu.show_options_view()
		pause_menu.lang_en_btn.pressed.emit()
		pause_menu.resume()
		await frames(3)
		check(sign_node.interaction_text() == "Read the warning sign", "English interaction prompt")
		check(notice.caption.text == "CAVERN SIGNPOST" and notice.narration.text == loc.t("world.cave_sign_intro"), "Caption and narration switch in place")
		check(notice.message.text.contains("An ancient evil") and notice.primary.text == "Close  [ Space ]", "Options switch the open warning to English")
		notice.primary.pressed.emit()
		check(not dlg.is_open and not notice.visible, "Close button dismisses the warning")
		sign_node.interact()
		check(dlg.notice == notice and notice.visible, "Reopening reuses the same warning")
		var space := InputEventKey.new()
		space.keycode = KEY_SPACE
		space.pressed = true
		root.push_input(space, true)
		space.pressed = false
		root.push_input(space, true)
		check(not dlg.is_open, "Space closes the sign")
		var pages: Array[String] = ["Test"]
		dlg.show_dialogue("NPC", "Test", pages)
		check(dlg.panel.visible and not notice.visible and dlg.rich_text.text == "Test", "Ordinary dialogue still uses its own layout")
		dlg.hide_dialogue()

	var mode_before := player.process_mode
	player.position = Vector3(0, 0.5, -10.7)
	player.velocity = Vector3.ZERO
	await frames(5)
	check(portal.dialog.visible and portal.dialog.primary.text == "Enter" and portal.dialog.cancel.text == "Stay here", "English descent confirmation")
	loc.set_language("fr")
	check(portal.dialog.primary.text == "Entrer" and portal.dialog.cancel.text == "Rester ici", "Confirmation switches to French")
	portal.dialog.cancel.pressed.emit()
	await frames(3)
	check(not portal.dialog.visible and not root.get_node("CabinTravel").busy and player.process_mode == mode_before, "Cancel restores control without reopening")
	loc.set_language(original_language)

	print("ANTECHAMBER TEST ", checks, " checks / ", failures.size(), " failures")
	quit(0 if failures.is_empty() else 1)
