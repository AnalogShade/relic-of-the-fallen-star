extends Node3D
## Only the title scene owns the full-screen illustrations.
const WORLD := "res://scenes/world/open_world.tscn"
const Art = preload("res://scripts/astral_ui.gd")
const TITLE_FONT = Art.DISPLAY
const MENU_FONT = Art.FONT
const PAPER = preload("res://assets/ui/astral/parchemin.png")
const VALLEY = preload("res://assets/ui/astral/vallee.png")
const GOLD := Color("ffdfa3")
var backdrop: TextureRect
var paper: TextureRect
var stage: Control
var loading_label: Label
var world_progress: Label
var menu: VBoxContainer
var load_panel: PanelContainer
var load_list: VBoxContainer
var load_title_label: Label
var load_back_button: Button
var chapter_label: Label
var hint_label: Label
var location_label: Label
var tagline_label: Label
var new_button: Button
var status: Label
var status_key := "menu.status_default"
var fade: ColorRect
var busy := false
var menu_ready := false
var hidden_layers: Array[CanvasLayer] = []
var previous_modes: Dictionary = {}
var menu_music: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_start_menu_music()
	_suspend_game_ui()
	_build_ui()
	get_viewport().size_changed.connect(_resize)
	_resize()
	PauseMenu.title_options_closed.connect(_options_closed)
	Localization.language_changed.connect(_on_language_changed)
	# Display the loading label before warming up combat effects.
	await get_tree().process_frame
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var preview := preload("res://scenes/spells/fireball_projectile.tscn").instantiate()
		await preview.warm_up(self)
	loading_label.hide()
	stage.show()
	menu_ready = true
	new_button.grab_focus()

func _suspend_game_ui() -> void:
	for singleton in [Inventory, QuestManager]:
		previous_modes[singleton] = singleton.process_mode
		singleton.process_mode = Node.PROCESS_MODE_DISABLED
		for child in singleton.find_children("*", "CanvasLayer", true, false):
			if child.visible:
				hidden_layers.append(child)
				child.hide()

func _exit_tree() -> void:
	# This scene owns its music; it must never survive a new/load transition.
	if is_instance_valid(Localization) and Localization.language_changed.is_connected(_on_language_changed):
		Localization.language_changed.disconnect(_on_language_changed)
	if is_instance_valid(menu_music): menu_music.stop()
	if is_instance_valid(MusicManager): MusicManager.play_music()
	for singleton in previous_modes:
		if is_instance_valid(singleton): singleton.process_mode = previous_modes[singleton]
	for child in hidden_layers:
		if is_instance_valid(child): child.show()

func _start_menu_music() -> void:
	MusicManager.stop_music()
	menu_music = AudioStreamPlayer.new()
	menu_music.name = "TitleMusic"
	menu_music.bus = "Music"
	menu_music.stream = MusicManager.music_stream
	menu_music.volume_db = MusicManager.get_volume_db()
	add_child(menu_music)
	menu_music.play()

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 80
	add_child(layer)
	backdrop = Art.picture(VALLEY)
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	layer.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage = Control.new()
	stage.name = "TitleArtwork"
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.size = Vector2(1280, 720)
	stage.hide()
	layer.add_child(stage)
	_place(Art.picture(Art.sprite(Art.CREST)), Rect2(113, 8, 334, 100))
	var title := _label("Relic", 84, GOLD, TITLE_FONT)
	_place(title, Rect2(0, 97, 560, 105))
	var subtitle := _label("of the Fallen Star", 30, GOLD, TITLE_FONT)
	_place(subtitle, Rect2(0, 194, 560, 45))
	chapter_label = _label(Localization.t("menu.chapter"), 13, Color("afeae1"))
	_place(chapter_label, Rect2(0, 243, 560, 24))
	paper = Art.picture(PAPER)
	paper.stretch_mode = TextureRect.STRETCH_SCALE
	_place(paper, Rect2(46, 276, 468, 365))
	menu = VBoxContainer.new()
	menu.add_theme_constant_override("separation", 4)
	_place(menu, Rect2(90, 343, 380, 205))
	new_button = _menu_button("menu.new_game", _new_game)
	menu.add_child(new_button)
	menu.add_child(_menu_button("menu.load_game", _show_load))
	menu.add_child(_menu_button("menu.options", _show_options))
	menu.add_child(_menu_button("menu.quit", func(): get_tree().quit()))
	status = _label(Localization.t("menu.status_default"), 14, Color("d4d0b6"))
	_place(status, Rect2(0, 645, 560, 30))
	hint_label = _label(Localization.t("menu.hint"), 12, Color("bcd7d2"))
	_place(hint_label, Rect2(0, 679, 560, 22))
	location_label = _label(Localization.t("menu.location"), 13, Color("e0d9b7"))
	_place(location_label, Rect2(820, 647, 400, 28))
	tagline_label = _label(Localization.t("menu.tagline"), 12, Color("e9ebd6"))
	_place(tagline_label, Rect2(820, 678, 400, 25))
	world_progress = _label("", 21, Color("41230f"))
	world_progress.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	_place(world_progress, Rect2(90,409,380,70))
	world_progress.hide()
	_build_load_panel()
	loading_label = _label(Localization.t("menu.loading"), 30, GOLD)
	loading_label.name = "LoadingLabel"
	layer.add_child(loading_label)
	loading_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _place(control: Control, rect: Rect2) -> void:
	stage.add_child(control)
	control.position = rect.position
	control.size = rect.size

func _label(text: String, font_size: int, color: Color, font: Font = MENU_FONT) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.015, 0.025, 0.025, 0.95))
	label.add_theme_constant_override("shadow_offset_y", 3 if font_size > 26 else 1)
	label.add_theme_constant_override("shadow_outline_size", 1 if font_size > 26 else 0)
	return label

func _menu_button(key: String, action: Callable) -> Button:
	var button := Button.new()
	button.set_meta("tr_key", key)
	button.text = Localization.t(key)
	Art.button(button, 20, 50)
	button.add_theme_font_override("font", TITLE_FONT)
	button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", Color("41230f"))
	button.add_theme_color_override("font_outline_color", Color.TRANSPARENT)
	button.pressed.connect(action)
	button.mouse_entered.connect(button.grab_focus)
	return button

func _on_language_changed(_lang: String) -> void:
	chapter_label.text = Localization.t("menu.chapter")
	status.text = Localization.t(status_key)
	hint_label.text = Localization.t("menu.hint")
	location_label.text = Localization.t("menu.location")
	tagline_label.text = Localization.t("menu.tagline")
	if loading_label and loading_label.visible:
		loading_label.text = Localization.t("menu.loading")
	for child in menu.get_children():
		if child is Button and child.has_meta("tr_key"):
			var k: String = str(child.get_meta("tr_key"))
			child.text = Localization.t(k)
	if load_title_label:
		load_title_label.text = Localization.t("menu.load_panel_title")
	if load_back_button:
		load_back_button.text = Localization.t("opt.back")
	if load_panel and load_panel.visible:
		_populate_load_list()

func _build_load_panel() -> void:
	load_panel = PanelContainer.new()
	Art.frame(load_panel)
	_place(load_panel, Rect2(34, 277, 492, 356))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	load_panel.add_child(column)
	load_title_label = _label(Localization.t("menu.load_panel_title"), 23, GOLD)
	column.add_child(load_title_label)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 204
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	load_list = VBoxContainer.new()
	load_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_list.add_theme_constant_override("separation", 8)
	scroll.add_child(load_list)
	load_back_button = PauseMenu.make_button(Localization.t("opt.back"), Inventory.ui, 16, 40)
	load_back_button.pressed.connect(_close_load)
	column.add_child(load_back_button)
	load_panel.hide()

func _populate_load_list() -> void:
	for child in load_list.get_children():
		load_list.remove_child(child)
		child.queue_free()
	var saves := SaveManager.list_saves()
	if saves.is_empty():
		var empty := _label(Localization.t("menu.load_empty"), 16, Color("d6c8a4"))
		empty.custom_minimum_size.y = 160
		load_list.add_child(empty)
	for save in saves:
		var loc := Localization.location_name(str(save.get("location_name", Localization.t("loc.glimmering_forest"))))
		var text := "%s\n%s · %s" % [str(save.get("save_name", Localization.t("loc.adventure"))).left(35), loc.left(32), save.get("datetime_string", "")]
		var button := PauseMenu.make_button(text, Inventory.ui, 13, 64)
		# Save names are user supplied. Keep both lines inside the engraved area.
		button.clip_text = true
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.tooltip_text = text
		for state in ["normal","focus","hover","pressed"]:
			var plate := button.get_theme_stylebox(state).duplicate() as StyleBoxTexture
			plate.content_margin_left = 66
			plate.content_margin_right = 66
			button.add_theme_stylebox_override(state, plate)
		button.pressed.connect(_load_game.bind(str(save.file_path)))
		load_list.add_child(button)

func _show_load() -> void:
	if busy or not menu_ready: return
	menu.hide()
	paper.hide()
	load_panel.show()
	_populate_load_list()
	if load_list.get_child_count() > 0 and load_list.get_child(0) is Button:
		load_list.get_child(0).grab_focus()
	else:
		load_back_button.grab_focus()

func _close_load() -> void:
	if busy or not menu_ready: return
	load_panel.hide()
	menu.show()
	paper.show()
	menu.get_child(1).grab_focus()

func _show_options() -> void:
	if busy or not menu_ready: return
	PauseMenu.open_title_options()

func _options_closed() -> void:
	menu.get_child(2).grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if busy or not menu_ready or PauseMenu.is_open: return
	if event.is_action_pressed("ui_cancel") and load_panel.visible:
		_close_load()
		get_viewport().set_input_as_handled()

func _new_game() -> void:
	if busy or not menu_ready: return
	busy = true
	status_key = "menu.starting"
	status.text = Localization.t(status_key)
	# Stream only on demand. Never instantiate or render a duplicate world for the menu.
	if ResourceLoader.load_threaded_request(WORLD) != OK:
		busy = false
		status_key = "menu.world_load_error"
		status.text = Localization.t(status_key)
		return
	var progress := []
	var percent := -1
	menu.hide()
	hint_label.hide()
	world_progress.text = Localization.t("menu.loading")
	world_progress.show()
	while ResourceLoader.load_threaded_get_status(WORLD, progress) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if progress and int(progress[0] * 100) != percent:
			percent = int(progress[0] * 100)
			world_progress.text = "%s  %d%%" % [Localization.t("menu.loading"), percent]
		await get_tree().process_frame
	var world := ResourceLoader.load_threaded_get(WORLD) as PackedScene
	if not world:
		_restore_menu()
		busy = false
		status_key = "menu.world_load_error"
		status.text = Localization.t(status_key)
		return
	await _fade_out()
	# The launcher's New Game never overwrites existing saves.
	Inventory.stacks.clear()
	Inventory.equipment.clear()
	Inventory.collected.clear()
	Inventory.equipped = ""
	Inventory.axe_state.clear()
	Inventory.gold = 0
	Inventory.changed.emit()
	QuestManager.load_from_dict({})
	Progression.load_from_dict({})
	var error := get_tree().change_scene_to_packed(world)
	if error != OK:
		status_key = "menu.world_load_error"
		_show_error(Localization.t(status_key))

func _load_game(path: String) -> void:
	if busy or not menu_ready: return
	# Check before fading; rejected saves leave the title and current state intact.
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or SaveManager.normalize_save_data(data).is_empty():
		status_key = "menu.save_corrupt"
		status.text = Localization.t(status_key)
		return
	busy = true
	status_key = "menu.loading_save"
	status.text = Localization.t(status_key)
	await _fade_out()
	# SaveManager owns the asynchronous transition after this scene is freed.
	SaveManager.load_game_from_file(path)

func _fade_out() -> void:
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween().set_parallel(true)
	tween.tween_property(fade, "color:a", 1.0, 0.65)
	tween.tween_property(menu_music, "volume_db", -80.0, 0.65)
	await tween.finished
	menu_music.stop()

func _restore_menu() -> void:
	world_progress.hide()
	hint_label.show()
	menu.show()
	new_button.grab_focus()

func _show_error(message: String) -> void:
	_restore_menu()
	busy = false
	status.text = message
	menu_music.volume_db = MusicManager.get_volume_db()
	menu_music.play()
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	create_tween().tween_property(fade, "color:a", 0.0, 0.3)

func _resize() -> void:
	if not is_inside_tree(): return
	var viewport := get_viewport().get_visible_rect().size
	var factor := minf(viewport.x / 1280.0, viewport.y / 720.0)
	stage.scale = Vector2.ONE * factor
	stage.position = (viewport - Vector2(1280, 720) * factor) * 0.5
