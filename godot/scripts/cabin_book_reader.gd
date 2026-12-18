extends CanvasLayer
## Cozy armchair book picker & parchment reader for the cabin's three antique leather volumes.
const Art = preload("res://scripts/astral_ui.gd")
const BooksData = preload("res://scripts/cabin_books_data.gd")
const BookMesh = preload("res://scripts/cabin_book_mesh.gd")

const SFX_OPEN_PATH := "res://assets/audio/sfx/books/book_open.wav"
const SFX_PAGE_PATH := "res://assets/audio/sfx/books/page_turn.wav"

const GOLD := Color("e6c884")
const SUB_GOLD := Color("9bb3a8")
const PARCHMENT := Color("efe7d2")
const SUCCESS_GREEN := Color("76d496")

signal book_completed(book_id: String, first_time: bool)

var is_open := false
var mode := "" # "" | "picker" | "reading"
var current_book_id := ""
var pending_open_after_sit := false
var previous_mouse := Input.MOUSE_MODE_CAPTURED
var layout_settle_frames := 0
var user_has_scrolled := false
var read_completed_this_session := false

# 3D open book & camera staging
var open_book_prop: Node3D
var head_pose_captured := false
var base_neck_rot := Quaternion.IDENTITY
var base_head_rot := Quaternion.IDENTITY
var reading_camera: Camera3D
var prev_camera: Camera3D
var camera_blend := 0.0
var camera_start_transform := Transform3D.IDENTITY
var camera_target_transform := Transform3D.IDENTITY
var sfx_player: AudioStreamPlayer

# UI nodes
var backdrop: ColorRect
var picker_panel: PanelContainer
var picker_title_lbl: Label
var picker_sub_lbl: Label
var picker_cards_box: VBoxContainer
var picker_close_btn: Button

var reader_panel: PanelContainer
var reader_vol_lbl: Label
var reader_title_lbl: Label
var reader_status_lbl: Label
var reader_scroll: ScrollContainer
var reader_body: RichTextLabel
var reader_progress_bar: ProgressBar
var reader_hint_lbl: Label
var reader_back_btn: Button
var reader_close_btn: Button

func _ready() -> void:
	name = "CabinBookReader"
	# Layer 14 sits cleanly under ProgressionHUD (layer 15) so LevelUpBanner shines on top!
	layer = 14
	add_to_group("cabin_reader")
	sfx_player = AudioStreamPlayer.new()
	sfx_player.bus = "Master"
	sfx_player.volume_db = -4.0
	add_child(sfx_player)
	_build_ui()
	Localization.language_changed.connect(_on_language_changed)
	Bindings.prompts_changed.connect(_refresh_keys)

func _exit_tree() -> void:
	_clear_reading_head_pose()
	_clear_open_book_prop()
	_restore_camera(true)
	if is_instance_valid(Localization) and Localization.language_changed.is_connected(_on_language_changed):
		Localization.language_changed.disconnect(_on_language_changed)

func _player() -> CharacterBody3D:
	return get_tree().get_first_node_in_group("player") as CharacterBody3D

func _chair() -> Node3D:
	var parent := get_parent()
	if not parent:
		return null
	return parent.get_node_or_null("ArmchairSeat") as Node3D

func _table_books() -> Node:
	return get_tree().get_first_node_in_group("cabin_table_books")

func _is_seated_in_armchair() -> bool:
	var p := _player()
	var c := _chair()
	if not p or not c:
		return false
	return p.rest_state == "seated" and p.rest_controller and p.rest_controller.seat == c

func _other_ui_blocking() -> bool:
	var inv := get_node_or_null("/root/Inventory")
	if inv and inv.is_open:
		return true
	var dlg := get_node_or_null("/root/DialogueManager")
	if dlg and dlg.is_open:
		return true
	var qm := get_node_or_null("/root/QuestManager")
	if qm and qm.is_journal_open:
		return true
	var pause := get_node_or_null("/root/PauseMenu")
	if pause and pause.is_open:
		return true
	var travel := get_node_or_null("/root/CabinTravel")
	if travel and (travel.busy or travel.confirmation_open):
		return true
	return false

func sit_and_open_picker() -> void:
	var p := _player()
	var c := _chair()
	if not p or not c:
		return
	if _is_seated_in_armchair():
		open_picker()
		return
	if p.rest_state == "":
		pending_open_after_sit = true
		p.rest_controller.begin(c, c.global_position - Vector3.UP * 0.05, c.FACING)

func open_picker() -> void:
	if not _is_seated_in_armchair():
		return
	if _other_ui_blocking():
		return
	var was_open := is_open
	is_open = true
	mode = "picker"
	current_book_id = ""
	pending_open_after_sit = false
	_clear_reading_head_pose()
	_clear_open_book_prop()
	var tb := _table_books()
	if tb and tb.has_method("show_all_books"):
		tb.show_all_books()
	if not was_open:
		previous_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_enter_reading_camera()
	backdrop.visible = true
	picker_panel.visible = true
	reader_panel.visible = false
	_refresh_picker_cards()
	picker_cards_box.get_child(0).grab_focus()

func open_book(book_id: String) -> void:
	if BooksData.get_book(book_id).is_empty():
		return
	if not _is_seated_in_armchair():
		return
	var was_open := is_open
	is_open = true
	mode = "reading"
	current_book_id = book_id
	layout_settle_frames = 2
	user_has_scrolled = false
	read_completed_this_session = BooksData.is_read(self, book_id)

	if not was_open:
		previous_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_enter_reading_camera()

	var tb := _table_books()
	if tb and tb.has_method("show_all_books"):
		tb.show_all_books()
		tb.set_book_visible(book_id, false)

	_spawn_open_book_prop(book_id)
	_play_sfx(SFX_OPEN_PATH)

	backdrop.visible = true
	picker_panel.visible = false
	reader_panel.visible = true
	_populate_reader_view()
	reader_back_btn.grab_focus()

func close() -> void:
	if not is_open:
		return
	var was_reading := mode == "reading"
	is_open = false
	mode = ""
	current_book_id = ""
	pending_open_after_sit = false
	backdrop.visible = false
	picker_panel.visible = false
	reader_panel.visible = false
	_clear_reading_head_pose()
	_clear_open_book_prop()
	var tb := _table_books()
	if tb and tb.has_method("show_all_books"):
		tb.show_all_books()
	_restore_camera(false)
	if was_reading:
		_play_sfx(SFX_PAGE_PATH)
	if not _other_ui_blocking():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _play_sfx(path: String) -> void:
	if not is_instance_valid(sfx_player):
		return
	if not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStream
	if stream:
		sfx_player.stream = stream
		sfx_player.play()

func _spawn_open_book_prop(book_id: String) -> void:
	_clear_open_book_prop()
	var p := _player()
	if not p:
		return
	var nael := p.get_node_or_null("Nael") as Node3D
	if not nael:
		return
	open_book_prop = BookMesh.build_open_book(book_id)
	nael.add_child(open_book_prop)
	_position_open_book_prop()

func _position_open_book_prop() -> void:
	if not is_instance_valid(open_book_prop):
		return
	var p := _player()
	if not p:
		return
	var nael := p.get_node_or_null("Nael") as Node3D
	if not nael:
		return
	# Place the open tome cleanly inside Naël's seated hands/lap so his face stays clearly visible above it.
	var local_pos := Vector3(0.0, 0.50, 0.28)
	var skeleton := nael.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton:
		var l_idx := skeleton.find_bone("LeftHand")
		var r_idx := skeleton.find_bone("RightHand")
		if l_idx >= 0 and r_idx >= 0:
			var l_g := skeleton.global_transform * skeleton.get_bone_global_pose(l_idx).origin
			var r_g := skeleton.global_transform * skeleton.get_bone_global_pose(r_idx).origin
			var mid_local := nael.to_local((l_g + r_g) * 0.5)
			local_pos = Vector3(mid_local.x, mid_local.y + 0.055, mid_local.z + 0.045)
	var bob := sin(Time.get_ticks_msec() * 0.0022) * 0.004
	open_book_prop.scale = Vector3.ONE * 0.88
	open_book_prop.position = local_pos + Vector3(0.0, bob, 0.0)
	# Gently angled toward Naël's downward gaze while keeping pages readable from the reading camera.
	open_book_prop.rotation = Vector3(-0.38, PI, 0.0)

func _capture_reading_head_pose() -> void:
	if head_pose_captured:
		return
	var p := _player()
	if not p:
		return
	var nael := p.get_node_or_null("Nael") as Node3D
	if not nael:
		return
	var skeleton := nael.find_child("Skeleton3D", true, false) as Skeleton3D
	if not skeleton:
		return
	var neck_idx := skeleton.find_bone("neck")
	var head_idx := skeleton.find_bone("Head")
	base_neck_rot = skeleton.get_bone_pose_rotation(neck_idx) if neck_idx >= 0 else Quaternion.IDENTITY
	base_head_rot = skeleton.get_bone_pose_rotation(head_idx) if head_idx >= 0 else Quaternion.IDENTITY
	head_pose_captured = true

func _apply_reading_head_pose() -> void:
	if not head_pose_captured:
		_capture_reading_head_pose()
	if not head_pose_captured:
		return
	var p := _player()
	if not p:
		return
	var nael := p.get_node_or_null("Nael") as Node3D
	if not nael:
		return
	var skeleton := nael.find_child("Skeleton3D", true, false) as Skeleton3D
	if not skeleton:
		return
	# Fixed absolute offset from captured baseline (never cumulative!) + tiny breathing sway.
	var sway := sin(Time.get_ticks_msec() * 0.0020) * 0.015
	var neck_idx := skeleton.find_bone("neck")
	var head_idx := skeleton.find_bone("Head")
	if neck_idx >= 0:
		skeleton.set_bone_pose_rotation(neck_idx, (base_neck_rot * Quaternion(Vector3.RIGHT, 0.16)).normalized())
	if head_idx >= 0:
		skeleton.set_bone_pose_rotation(head_idx, (base_head_rot * Quaternion(Vector3.RIGHT, 0.18 + sway)).normalized())

func _clear_reading_head_pose() -> void:
	if not head_pose_captured:
		return
	head_pose_captured = false
	var p := _player()
	if not p:
		return
	var nael := p.get_node_or_null("Nael") as Node3D
	if not nael:
		return
	var skeleton := nael.find_child("Skeleton3D", true, false) as Skeleton3D
	if not skeleton:
		return
	var neck_idx := skeleton.find_bone("neck")
	var head_idx := skeleton.find_bone("Head")
	if neck_idx >= 0:
		skeleton.set_bone_pose_rotation(neck_idx, base_neck_rot)
	if head_idx >= 0:
		skeleton.set_bone_pose_rotation(head_idx, base_head_rot)

func _clear_open_book_prop() -> void:
	if is_instance_valid(open_book_prop):
		open_book_prop.queue_free()
	open_book_prop = null

func _enter_reading_camera() -> void:
	var p := _player()
	var c := _chair()
	if not p or not c:
		return
	var player_cam := p.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if not player_cam:
		return
	prev_camera = player_cam
	if not is_instance_valid(reading_camera):
		reading_camera = Camera3D.new()
		reading_camera.name = "ReadingCamera"
		reading_camera.fov = 52.0
		reading_camera.near = 0.08
		reading_camera.far = 40.0
		get_parent().add_child(reading_camera)

	camera_start_transform = player_cam.global_transform
	var facing: Vector3 = c.FACING.normalized()
	var right: Vector3 = facing.cross(Vector3.UP).normalized()
	# Cozy 3/4 front-right vantage showing Naël, the open tome, and the hearth glow behind.
	var cam_pos := c.global_position + facing * 1.68 + right * 0.78 + Vector3.UP * 0.72
	var nael_focus := c.global_position + facing * 0.12 + Vector3.UP * 0.44
	var view_dir := (nael_focus - cam_pos).normalized()
	var cam_right := view_dir.cross(Vector3.UP).normalized()
	# Shift look target to camera-right so Naël sits cleanly on the left half while UI occupies the right half.
	var look_target := nael_focus + cam_right * 0.48
	var target_basis := Basis.looking_at((look_target - cam_pos).normalized(), Vector3.UP)
	camera_target_transform = Transform3D(target_basis, cam_pos)

	reading_camera.global_transform = camera_start_transform
	reading_camera.make_current()
	camera_blend = 0.0

func _restore_camera(immediate: bool) -> void:
	if is_instance_valid(prev_camera):
		prev_camera.make_current()
	prev_camera = null
	if immediate and is_instance_valid(reading_camera):
		reading_camera.queue_free()
		reading_camera = null

func _input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if is_open:
		if Bindings.pressed(event, "release_mouse") or event.is_action_pressed("ui_cancel"):
			close()
			get_viewport().set_input_as_handled()
			return
		if mode == "picker" and event is InputEventKey and event.pressed and not event.echo:
			if event.physical_keycode == KEY_1:
				open_book(BooksData.BOOKS[0].id)
				get_viewport().set_input_as_handled()
			elif event.physical_keycode == KEY_2:
				open_book(BooksData.BOOKS[1].id)
				get_viewport().set_input_as_handled()
			elif event.physical_keycode == KEY_3:
				open_book(BooksData.BOOKS[2].id)
				get_viewport().set_input_as_handled()
		return

	if Bindings.pressed(event, "read_book"):
		if _is_seated_in_armchair() and not _other_ui_blocking():
			open_picker()
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if pending_open_after_sit:
		var p := _player()
		if not p or p.rest_state == "":
			pending_open_after_sit = false
		elif _is_seated_in_armchair():
			pending_open_after_sit = false
			open_picker()

	if not is_open:
		return

	if not _is_seated_in_armchair():
		close()
		return

	if is_instance_valid(reading_camera) and camera_blend < 1.0:
		camera_blend = minf(1.0, camera_blend + delta * 2.6)
		var eased := smoothstep(0.0, 1.0, camera_blend)
		reading_camera.global_transform = camera_start_transform.interpolate_with(camera_target_transform, eased)

	if mode == "reading":
		reader_scroll.scroll_vertical += roundi(Input.get_axis("look_up", "look_down") * 500.0 * delta)
		_position_open_book_prop()
		_apply_reading_head_pose()
		_update_scroll_completion()

func _update_scroll_completion() -> void:
	if not is_instance_valid(reader_scroll):
		return
	var vbar := reader_scroll.get_v_scroll_bar()
	if not vbar:
		return
	if layout_settle_frames > 0:
		layout_settle_frames -= 1
		return
	if vbar.max_value <= 1.0:
		return
	var scrollable := maxf(0.0, vbar.max_value - vbar.page)
	var scroll_pos := maxf(vbar.value, float(reader_scroll.scroll_vertical))
	var ratio := 1.0 if scrollable <= 1.0 else clampf(scroll_pos / scrollable, 0.0, 1.0)
	if scroll_pos > 2.0:
		user_has_scrolled = true
	if is_instance_valid(reader_progress_bar):
		reader_progress_bar.value = 100.0 if read_completed_this_session else ratio * 100.0

	if read_completed_this_session:
		return

	var reached_bottom := scrollable > 1.0 and user_has_scrolled and scroll_pos >= scrollable - 12.0
	if reached_bottom:
		_complete_current_book()

func _complete_current_book() -> void:
	if read_completed_this_session or current_book_id.is_empty():
		return
	read_completed_this_session = true
	var first_time := BooksData.mark_read_and_reward(self, current_book_id)
	_play_sfx(SFX_PAGE_PATH)
	_refresh_reader_status(first_time)
	if first_time:
		var inv := get_node_or_null("/root/Inventory")
		if inv and inv.ui:
			var title := Localization.t("books." + current_book_id + ".title")
			inv.ui.notify(Localization.tf("books.notify_level_up", [title]))
	book_completed.emit(current_book_id, first_time)

func _refresh_keys() -> void:
	picker_close_btn.text = Localization.t("books.close")
	reader_close_btn.text = Localization.t("books.close")

func _on_language_changed(_lang: String) -> void:
	if picker_title_lbl:
		picker_title_lbl.text = Localization.t("books.picker_title")
	if picker_sub_lbl:
		picker_sub_lbl.text = Localization.t("books.picker_sub")
	if picker_close_btn:
		picker_close_btn.text = Localization.t("books.close")
	if reader_back_btn:
		reader_back_btn.text = Localization.t("books.back")
	if reader_close_btn:
		reader_close_btn.text = Localization.t("books.close")
	if mode == "picker":
		_refresh_picker_cards()
	elif mode == "reading":
		_populate_reader_view(true)

func _build_ui() -> void:
	# Subtle edge vignette on right side only — keeps Naël & the hearth crisp on the left.
	backdrop = ColorRect.new()
	backdrop.name = "ReadingBackdrop"
	backdrop.color = Color(0.02, 0.02, 0.03, 0.28)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_PASS
	backdrop.visible = false
	add_child(backdrop)

	# --- Book Picker Panel (Right Side) ---
	picker_panel = PanelContainer.new()
	picker_panel.name = "BookPickerPanel"
	Art.frame(picker_panel, 34, 26)
	picker_panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	picker_panel.offset_left = -610
	picker_panel.offset_right = -36
	picker_panel.offset_top = 56
	picker_panel.offset_bottom = -118
	picker_panel.visible = false
	add_child(picker_panel)

	var pvbox := VBoxContainer.new()
	pvbox.add_theme_constant_override("separation", 12)
	picker_panel.add_child(pvbox)

	var phead := HBoxContainer.new()
	phead.add_theme_constant_override("separation", 10)
	pvbox.add_child(phead)

	var ptitles := VBoxContainer.new()
	ptitles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ptitles.add_theme_constant_override("separation", 2)
	phead.add_child(ptitles)

	picker_title_lbl = Label.new()
	picker_title_lbl.text = Localization.t("books.picker_title")
	picker_title_lbl.add_theme_font_size_override("font_size", 21)
	Art.heading(picker_title_lbl)
	ptitles.add_child(picker_title_lbl)

	picker_sub_lbl = Label.new()
	picker_sub_lbl.text = Localization.t("books.picker_sub")
	picker_sub_lbl.add_theme_font_size_override("font_size", 13)
	picker_sub_lbl.add_theme_color_override("font_color", SUB_GOLD)
	picker_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ptitles.add_child(picker_sub_lbl)

	pvbox.add_child(HSeparator.new())

	picker_cards_box = VBoxContainer.new()
	picker_cards_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picker_cards_box.add_theme_constant_override("separation", 12)
	pvbox.add_child(picker_cards_box)

	picker_close_btn = Button.new()
	picker_close_btn.text = Localization.t("books.close")
	picker_close_btn.focus_mode = Control.FOCUS_ALL
	Art.button(picker_close_btn, 14, 38, 220)
	picker_close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	picker_close_btn.pressed.connect(close)
	pvbox.add_child(picker_close_btn)

	# --- Book Reader Panel (Right Half) ---
	reader_panel = PanelContainer.new()
	reader_panel.name = "BookReaderPanel"
	Art.frame(reader_panel, 36, 26)
	reader_panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	reader_panel.offset_left = -640
	reader_panel.offset_right = -34
	reader_panel.offset_top = 48
	reader_panel.offset_bottom = -118
	reader_panel.visible = false
	add_child(reader_panel)

	var rvbox := VBoxContainer.new()
	rvbox.add_theme_constant_override("separation", 10)
	reader_panel.add_child(rvbox)

	var rhead := HBoxContainer.new()
	rhead.add_theme_constant_override("separation", 10)
	rvbox.add_child(rhead)

	var rtitles := VBoxContainer.new()
	rtitles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rtitles.add_theme_constant_override("separation", 2)
	rhead.add_child(rtitles)

	reader_vol_lbl = Label.new()
	reader_vol_lbl.add_theme_font_override("font", Art.FONT)
	reader_vol_lbl.add_theme_font_size_override("font_size", 12)
	reader_vol_lbl.add_theme_color_override("font_color", SUB_GOLD)
	rtitles.add_child(reader_vol_lbl)

	reader_title_lbl = Label.new()
	reader_title_lbl.add_theme_font_size_override("font_size", 21)
	reader_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Art.heading(reader_title_lbl)
	reader_title_lbl.add_theme_font_override("font", Art.DISPLAY)
	rtitles.add_child(reader_title_lbl)

	reader_status_lbl = Label.new()
	reader_status_lbl.add_theme_font_override("font", Art.FONT)
	reader_status_lbl.add_theme_font_size_override("font_size", 12)
	reader_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	reader_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	reader_status_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rhead.add_child(reader_status_lbl)

	rvbox.add_child(HSeparator.new())

	# Warm antique parchment well inside the AstralUI gilded frame
	var page_well := PanelContainer.new()
	page_well.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var well_style := StyleBoxFlat.new()
	well_style.bg_color = Color(0.11, 0.095, 0.075, 0.88)
	well_style.border_color = Color(0.58, 0.46, 0.25, 0.55)
	well_style.set_border_width_all(1)
	well_style.set_corner_radius_all(5)
	well_style.content_margin_left = 18
	well_style.content_margin_right = 14
	well_style.content_margin_top = 14
	well_style.content_margin_bottom = 14
	page_well.add_theme_stylebox_override("panel", well_style)
	rvbox.add_child(page_well)

	reader_scroll = ScrollContainer.new()
	reader_scroll.name = "BookScrollContainer"
	reader_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	reader_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reader_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	reader_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	reader_scroll.get_v_scroll_bar().value_changed.connect(func(_val: float):
		if is_open and mode == "reading":
			_update_scroll_completion())
	page_well.add_child(reader_scroll)

	var body_pad := MarginContainer.new()
	body_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_pad.add_theme_constant_override("margin_right", 10)
	body_pad.add_theme_constant_override("margin_bottom", 8)
	reader_scroll.add_child(body_pad)

	reader_body = RichTextLabel.new()
	reader_body.bbcode_enabled = true
	reader_body.fit_content = true
	reader_body.scroll_active = false
	reader_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reader_body.add_theme_font_size_override("normal_font_size", 16)
	reader_body.add_theme_font_size_override("bold_font_size", 17)
	reader_body.add_theme_font_size_override("italics_font_size", 15)
	reader_body.add_theme_color_override("default_color", PARCHMENT)
	reader_body.add_theme_constant_override("line_separation", 6)
	body_pad.add_child(reader_body)

	# Scroll progress bar & hint
	reader_progress_bar = ProgressBar.new()
	reader_progress_bar.custom_minimum_size.y = 6
	reader_progress_bar.max_value = 100.0
	reader_progress_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.14, 0.12, 0.10, 0.9)
	bar_bg.set_corner_radius_all(3)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = GOLD
	bar_fill.set_corner_radius_all(3)
	reader_progress_bar.add_theme_stylebox_override("background", bar_bg)
	reader_progress_bar.add_theme_stylebox_override("fill", bar_fill)
	rvbox.add_child(reader_progress_bar)

	reader_hint_lbl = Label.new()
	reader_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reader_hint_lbl.add_theme_font_size_override("font_size", 13)
	reader_hint_lbl.add_theme_color_override("font_color", GOLD)
	rvbox.add_child(reader_hint_lbl)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	rvbox.add_child(footer)

	reader_back_btn = Button.new()
	reader_back_btn.text = Localization.t("books.back")
	reader_back_btn.focus_mode = Control.FOCUS_ALL
	Art.button(reader_back_btn, 14, 38, 220)
	reader_back_btn.pressed.connect(open_picker)
	footer.add_child(reader_back_btn)

	reader_close_btn = Button.new()
	reader_close_btn.text = Localization.t("books.close")
	reader_close_btn.focus_mode = Control.FOCUS_ALL
	Art.button(reader_close_btn, 14, 38, 220)
	reader_close_btn.pressed.connect(close)
	footer.add_child(reader_close_btn)

func _refresh_picker_cards() -> void:
	for child in picker_cards_box.get_children():
		picker_cards_box.remove_child(child)
		child.queue_free()

	var lang: String = Localization.get_language()
	for idx in range(BooksData.BOOKS.size()):
		var entry: Dictionary = BooksData.BOOKS[idx]
		var bid: String = entry.id
		var already_read := BooksData.is_read(self, bid)

		var card := Button.new()
		card.focus_mode = Control.FOCUS_ALL
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 118)
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

		var normal_sb := StyleBoxFlat.new()
		normal_sb.bg_color = Color(0.11, 0.10, 0.085, 0.90)
		normal_sb.border_color = Color(0.55, 0.44, 0.24, 0.65)
		normal_sb.set_border_width_all(1)
		normal_sb.set_corner_radius_all(6)
		var hover_sb := normal_sb.duplicate() as StyleBoxFlat
		hover_sb.bg_color = Color(0.17, 0.15, 0.115, 0.96)
		hover_sb.border_color = GOLD
		hover_sb.set_border_width_all(2)
		card.add_theme_stylebox_override("normal", normal_sb)
		card.add_theme_stylebox_override("hover", hover_sb)
		card.add_theme_stylebox_override("focus", hover_sb)
		card.add_theme_stylebox_override("pressed", hover_sb)
		card.pressed.connect(open_book.bind(bid))
		picker_cards_box.add_child(card)

		var pad := MarginContainer.new()
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pad.add_theme_constant_override("margin_left", 14)
		pad.add_theme_constant_override("margin_right", 14)
		pad.add_theme_constant_override("margin_top", 10)
		pad.add_theme_constant_override("margin_bottom", 10)
		card.add_child(pad)

		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 14)
		pad.add_child(row)

		var thumb := Art.picture(BooksData.load_cover_texture(bid, lang))
		thumb.custom_minimum_size = Vector2(68, 94)
		thumb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(thumb)

		var info_col := VBoxContainer.new()
		info_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info_col.add_theme_constant_override("separation", 4)
		row.add_child(info_col)

		var top_line := HBoxContainer.new()
		top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_col.add_child(top_line)

		var vol_lbl := Label.new()
		vol_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vol_lbl.text = "[%d]  %s" % [idx + 1, Localization.t("books." + bid + ".vol").to_upper()]
		vol_lbl.add_theme_font_override("font", Art.FONT)
		vol_lbl.add_theme_font_size_override("font_size", 12)
		vol_lbl.add_theme_color_override("font_color", SUB_GOLD)
		vol_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_line.add_child(vol_lbl)

		var badge := Label.new()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.text = Localization.t("books.badge_read") if already_read else Localization.t("books.badge_unread")
		badge.add_theme_font_override("font", Art.FONT)
		badge.add_theme_font_size_override("font_size", 12)
		badge.add_theme_color_override("font_color", SUCCESS_GREEN if already_read else GOLD)
		top_line.add_child(badge)

		var title_lbl := Label.new()
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_lbl.text = Localization.t("books." + bid + ".title")
		title_lbl.add_theme_font_size_override("font_size", 17)
		Art.heading(title_lbl)
		title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_col.add_child(title_lbl)

		var teaser := Label.new()
		teaser.mouse_filter = Control.MOUSE_FILTER_IGNORE
		teaser.text = Localization.t("books." + bid + ".teaser")
		teaser.add_theme_font_size_override("font_size", 13)
		teaser.add_theme_color_override("font_color", PARCHMENT)
		teaser.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_col.add_child(teaser)

func _populate_reader_view(preserve_scroll := false) -> void:
	if current_book_id.is_empty():
		return
	var prev_scroll := reader_scroll.scroll_vertical if preserve_scroll else 0
	reader_vol_lbl.text = Localization.t("books." + current_book_id + ".vol").to_upper()
	reader_title_lbl.text = Localization.t("books." + current_book_id + ".title")
	reader_body.text = Localization.t("books." + current_book_id + ".body")
	reader_scroll.scroll_vertical = prev_scroll
	_refresh_reader_status(false)

func _refresh_reader_status(just_earned_level: bool) -> void:
	if read_completed_this_session:
		reader_status_lbl.text = Localization.t("books.badge_read")
		reader_status_lbl.add_theme_color_override("font_color", SUCCESS_GREEN)
		reader_hint_lbl.text = Localization.t("books.reading_complete") if just_earned_level else Localization.t("books.reading_already_done")
		reader_hint_lbl.add_theme_color_override("font_color", SUCCESS_GREEN)
		reader_progress_bar.value = 100.0
	else:
		reader_status_lbl.text = Localization.t("books.badge_unread")
		reader_status_lbl.add_theme_color_override("font_color", GOLD)
		reader_hint_lbl.text = Localization.t("books.reading_reward_hint")
		reader_hint_lbl.add_theme_color_override("font_color", GOLD)
