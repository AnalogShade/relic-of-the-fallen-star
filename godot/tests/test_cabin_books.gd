extends SceneTree
const BooksData = preload("res://scripts/cabin_books_data.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	if not ok:
		failures += 1

func frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func run() -> void:
	# Reset shared state cleanly
	var inv := root.get_node("/root/Inventory")
	for entry in BooksData.BOOKS:
		inv.collected.erase(BooksData.flag_key(entry.id))
	var prog := root.get_node("/root/Progression")
	prog.level = 1
	prog.experience = 110
	prog.points = 0
	prog.attributes = {"strength": 0, "vitality": 0, "speed": 0, "magic": 0}
	prog.changed.emit()

	var room: Node3D = load("res://scenes/interiors/cabin_room.tscn").instantiate()
	root.add_child(room)
	current_scene = room
	await frames(45)

	var player: CharacterBody3D = room.get_node("Player")
	var chair: Node3D = room.get_node("ArmchairSeat")
	var table_books: Node3D = room.get_node_or_null("CabinTableBooks")
	var reader: CanvasLayer = room.get_node_or_null("CabinBookReader")

	check(table_books != null, "CabinTableBooks node exists in cabin_room")
	check(reader != null, "CabinBookReader node exists in cabin_room")
	check(table_books.book_nodes.size() == 3, "Three antique volumes spawned on table")

	# Verify legacy flat box book surfaces were stripped from Interior-col
	var interior := room.get_node("Architecture/Interior")
	var legacy_left := 0
	for mi in interior.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		if mesh:
			for s in range(mesh.get_surface_count()):
				var mat := mesh.surface_get_material(s)
				if mat and mat.resource_name.begins_with("Livre"):
					legacy_left += 1
	check(legacy_left == 0, "Legacy flat box book surfaces stripped cleanly")

	# Books on the table must NOT compete with the fishing rod or armchair prompts.
	check(not table_books.is_in_group("interactable"), "Table books are purely visual (reading happens from the armchair)")

	# Verify FishingRodPickup is effortlessly targeted from across the front of the table/books.
	var rod_pickup: Node3D = room.get_node_or_null("FishingRodPickup")
	check(rod_pickup != null, "FishingRodPickup exists above the table")
	for spot in [Vector3(-0.15, 0.46, -1.25), Vector3(-0.65, 0.46, -1.35), Vector3(0.20, 0.46, -1.45)]:
		player.global_position = spot
		player.velocity = Vector3.ZERO
		await frames(4)
		check(rod_pickup.can_interact() and inv.target == rod_pickup, "Fishing rod targeted cleanly from " + str(spot))

	if DisplayServer.get_name() != "headless":
		player.hide()
		var table_cam := Camera3D.new()
		room.add_child(table_cam)
		table_cam.position = Vector3(-0.08, 1.38, -1.35)
		table_cam.look_at(Vector3(-0.12, 0.70, -2.18))
		table_cam.fov = 50.0
		table_cam.current = true
		await frames(4)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/cabin_books_table.png")
		table_cam.queue_free()
		player.show()
		player.get_node("CameraPivot/SpringArm3D/Camera3D").make_current()

	# Walk near armchair, sit via chair.interact(), then open book picker from the chair.
	player.global_position = Vector3(-0.6, 0.46, -0.6)
	player.velocity = Vector3.ZERO
	await frames(6)
	check(chair.can_interact() and inv.target == chair, "Armchair targeted cleanly when standing beside it")
	chair.interact()
	check(player.rest_state == "approaching_seat", "Chair interaction walks Nael to armchair")
	for i in range(900):
		await physics_frame
		if player.rest_state == "seated" or player.rest_state == "":
			break
	await frames(5)
	check(player.rest_state == "seated", "Nael reaches seated state in armchair")
	check(not rod_pickup.can_interact(), "Fishing rod cannot be grabbed while seated")
	reader.open_picker()
	await frames(2)
	check(reader.is_open and reader.mode == "picker", "Book picker opens cleanly from the armchair")
	check(player._is_ui_blocking(), "Player controls blocked while picker is open")

	# Verify bilingual chair seated prompt
	var loc := root.get_node("/root/Localization")
	loc.set_language("fr")
	check(chair.interaction_text().contains("Lire un livre"), "FR seated chair prompt mentions reading")
	loc.set_language("en")
	check(chair.interaction_text().contains("Read a book"), "EN seated chair prompt mentions reading")
	loc.set_language("fr")

	# Open Volume I (herbier)
	reader.open_book("herbier")
	await frames(25)
	check(reader.mode == "reading" and reader.current_book_id == "herbier", "Volume I opens in reader mode")
	check(not table_books.book_nodes["herbier"].visible, "Volume I temporarily removed from table while reading")
	check(is_instance_valid(reader.open_book_prop), "3D open book prop spawned in Nael's hands")
	check(prog.level == 1 and prog.experience == 110, "Opening book alone does not grant XP before scrolling")

	# Verify Nael's head stays rock-steady while reading (never accumulates spin!)
	var skel := player.get_node("Nael").find_child("Skeleton3D", true, false) as Skeleton3D
	var head_idx := skel.find_bone("Head")
	var head_rot_a := skel.get_bone_pose_rotation(head_idx)
	await frames(35)
	var head_rot_b := skel.get_bone_pose_rotation(head_idx)
	check(head_rot_a.angle_to(head_rot_b) < 0.12, "Nael's head remains steady while reading (no spinning)")

	if DisplayServer.get_name() != "headless":
		# Let reading camera finish smooth glide
		await frames(45)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/cabin_books_reading.png")

	# Scroll to bottom -> should grant +1 guaranteed level while preserving 110 XP
	var vbar: VScrollBar = reader.reader_scroll.get_v_scroll_bar()
	var max_scroll := maxf(0.0, vbar.max_value - vbar.page)
	if DisplayServer.get_name() != "headless":
		check(max_scroll > 20.0, "Book text comfortably overflows scroll area (" + str(max_scroll) + " px)")
	if max_scroll > 1.0:
		reader.reader_scroll.scroll_vertical = int(ceilf(max_scroll))
		vbar.value = max_scroll
	else:
		# Headless dummy text server has zero glyph height; verify completion trigger directly.
		reader._complete_current_book()
	await frames(6)
	check(BooksData.is_read(room, "herbier"), "Volume I marked read after scrolling to bottom")
	check(prog.level == 2 and prog.experience == 110 and prog.points == 2, "Volume I grants exactly +1 level (kept 110 XP, +2 points)")

	# Re-reading Volume I must NOT grant a second level
	reader.open_picker()
	reader.open_book("herbier")
	await frames(5)
	reader.reader_scroll.scroll_vertical = int(ceilf(max_scroll))
	await frames(5)
	check(prog.level == 2, "Re-reading Volume I does not grant duplicate XP")

	# Open Volume III (bottom of left stack) -> verify Volume II drops flush onto tabletop (no floating)
	reader.open_book("chroniques")
	await frames(6)
	check(not table_books.book_nodes["chroniques"].visible, "Volume III hidden from table while held")
	check(absf(table_books.book_nodes["decoctions"].position.y) < 0.001, "Volume II drops flush onto table when Volume III is picked up")

	var vbar3: VScrollBar = reader.reader_scroll.get_v_scroll_bar()
	var max3 := maxf(0.0, vbar3.max_value - vbar3.page)
	if max3 > 1.0:
		reader.reader_scroll.scroll_vertical = int(ceilf(max3))
		vbar3.value = max3
	else:
		reader._complete_current_book()
	await frames(6)
	check(prog.level == 3, "Volume III grants +1 level (now level 3)")

	# Open Volume II and finish it
	reader.open_book("decoctions")
	await frames(6)
	var vbar2: VScrollBar = reader.reader_scroll.get_v_scroll_bar()
	var max2 := maxf(0.0, vbar2.max_value - vbar2.page)
	if max2 > 1.0:
		reader.reader_scroll.scroll_vertical = int(ceilf(max2))
		vbar2.value = max2
	else:
		reader._complete_current_book()
	await frames(6)
	check(prog.level == 4 and prog.points == 6, "Volume II grants +1 level (all 3 books -> level 4, 6 points)")

	# Close reader -> restores all books on table, removes open book prop, keeps Nael seated
	reader.close()
	await frames(5)
	check(not reader.is_open, "Reader closed cleanly")
	check(not is_instance_valid(reader.open_book_prop), "3D open book prop removed on close")
	check(table_books.book_nodes["herbier"].visible and table_books.book_nodes["decoctions"].visible and table_books.book_nodes["chroniques"].visible, "All 3 volumes restored on table")
	check(table_books.book_nodes["decoctions"].position.y > 0.05, "Volume II restored back atop Volume III")
	check(player.rest_state == "seated", "Nael remains comfortably seated after closing book")

	# Verify SaveManager persists book read flags under story/
	var save_path: String = root.get_node("/root/SaveManager").save_game("test_books_tmp", "user://saves/_test_books_tmp.json")
	check(not save_path.is_empty(), "SaveManager saves cabin state")
	var saved_json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	var flags: Dictionary = saved_json.get("story_flags", {})
	check(bool(flags.get("story/cabin_books/herbier", false)) and bool(flags.get("story/cabin_books/decoctions", false)) and bool(flags.get("story/cabin_books/chroniques", false)), "All 3 book read flags persisted in story_flags")
	DirAccess.remove_absolute(save_path)

	room.free()
	print("CABIN_BOOKS_FAILURES: ", failures)
	quit(failures)
