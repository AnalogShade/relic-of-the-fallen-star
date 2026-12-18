extends CanvasLayer
## Gestionnaire universel de dialogues narratifs pour Relic of the Fallen Star.
## Affiche une boîte de dialogue élégante avec barre de défilement, pagination,
## typographie dorée et gestion des contrôles.

signal dialogue_started(speaker: String)
signal dialogue_page_changed(page_idx: int, total_pages: int)
signal dialogue_finished(speaker: String)

var is_open := false
const Art = preload("res://scripts/astral_ui.gd")
const Notice = preload("res://scripts/astral_notice.gd")
var notice: Notice
var notice_prefix := ""
var previous_mouse := Input.MOUSE_MODE_CAPTURED

var current_speaker := ""
var current_title := ""
var current_pages: Array[String] = []
var current_page_idx := 0
var current_callback: Callable = Callable()
var current_locale_provider: Callable = Callable()

var shade: ColorRect
var panel: PanelContainer
var speaker_label: Label
var title_label: Label
var rich_text: RichTextLabel
var scroll_container: ScrollContainer
var page_label: Label
var prev_btn: Button
var next_btn: Button
var close_btn: Button
var footer: HBoxContainer
var choices_box: VBoxContainer
var current_choices: Array[String] = []
var choice_callback := Callable()

# Palette graphique harmonisée
const GOLD := Color("d9ba7c")
const INK := Color("171e1d")
const SUB_GOLD := Color("8da79c")
const PARCHMENT := Color("e8e1cc")
const BORDER_COLOR := Color("45514a")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 85
	_build_ui()
	Localization.language_changed.connect(_on_language_changed)
	Bindings.prompts_changed.connect(_refresh_keys)
	hide_dialogue()

func _refresh_keys() -> void:
	if not notice_prefix.is_empty():
		_refresh_notice()
	elif is_open:
		next_btn.text = Localization.t("dlg.finish" if current_page_idx == current_pages.size() - 1 else "dlg.next")

func _on_language_changed(_lang: String) -> void:
	if prev_btn:
		prev_btn.text = Localization.t("dlg.prev")
	if not notice_prefix.is_empty():
		_refresh_notice()
	elif is_open:
		if current_locale_provider.is_valid():
			var refreshed: Dictionary = current_locale_provider.call()
			if refreshed.has("speaker"):
				current_speaker = str(refreshed.speaker)
				speaker_label.text = current_speaker.to_upper()
			if refreshed.has("title"):
				current_title = str(refreshed.title)
				title_label.text = current_title
			if refreshed.has("pages") and refreshed.pages is Array and not refreshed.pages.is_empty():
				current_pages.clear()
				for p in refreshed.pages:
					current_pages.append(str(p))
			if refreshed.has("options") and refreshed.options.size() == current_choices.size():
				for i in current_choices.size():
					current_choices[i] = refreshed.options[i]
					choices_box.get_child(i).text = "%d · %s" % [i + 1, current_choices[i]]
		_update_page()
	else:
		if speaker_label: speaker_label.text = Localization.t("dlg.default_speaker")
		if title_label: title_label.text = Localization.t("dlg.default_role")
		if page_label: page_label.text = Localization.tf("dlg.page", [1, 1])
		if next_btn: next_btn.text = Localization.t("dlg.next")

func _style(bg: Color, border: Color, width := 1, radius := 6) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 22
	box.content_margin_right = 22
	box.content_margin_top = 16
	box.content_margin_bottom = 16
	return box

func _rule(parent: Control) -> void:
	var line := ColorRect.new()
	line.custom_minimum_size.y = 1
	line.color = Color("aa854980")
	parent.add_child(line)

func _build_ui() -> void:
	# Ombrage léger en arrière-plan
	shade = ColorRect.new()
	shade.color = Color(0.015, 0.02, 0.025, 0.48)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_PASS
	shade.gui_input.connect(_on_shade_gui_input)
	add_child(shade)
	
	# Panneau principal Astral UI ancré en bas de l'écran (cadre forgé + coins dorés/turquoise)
	panel = PanelContainer.new()
	panel.name = "DialoguePanel"
	Art.frame(panel, 48, 30)
	add_child(panel)
	
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -465
	panel.offset_right = 465
	panel.offset_top = -345
	panel.offset_bottom = -26
	
	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 11)
	panel.add_child(main_vbox)
	
	# En-tête : Médaillon astral + Nom du personnage + Titre + Bouton fermer
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	main_vbox.add_child(header)
	
	var emblem := Art.picture(Art.sprite(Art.COMPASS))
	emblem.custom_minimum_size = Vector2(40, 40)
	header.add_child(emblem)
	
	var titles_vbox := VBoxContainer.new()
	titles_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles_vbox.add_theme_constant_override("separation", 2)
	header.add_child(titles_vbox)
	
	speaker_label = Label.new()
	speaker_label.text = Localization.t("dlg.default_speaker")
	speaker_label.add_theme_font_size_override("font_size", 23)
	Art.heading(speaker_label)
	titles_vbox.add_child(speaker_label)
	
	title_label = Label.new()
	title_label.text = Localization.t("dlg.default_role")
	title_label.add_theme_font_override("font", Art.FONT)
	title_label.add_theme_font_size_override("font_size", 13)
	title_label.add_theme_color_override("font_color", Color("b2c8bc"))
	titles_vbox.add_child(title_label)
	
	close_btn = Button.new()
	close_btn.text = "✕"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.custom_minimum_size = Vector2(38, 38)
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_btn.add_theme_font_override("font", Art.FONT)
	close_btn.add_theme_font_size_override("font_size", 16)
	close_btn.add_theme_color_override("font_color", Color("e8d2a2"))
	close_btn.add_theme_color_override("font_hover_color", Color("fffdec"))
	close_btn.add_theme_stylebox_override("normal", Art.plate(Art.SLOT))
	close_btn.add_theme_stylebox_override("hover", Art.plate(Art.SLOT, Color("d8f3eb")))
	close_btn.add_theme_stylebox_override("pressed", Art.plate(Art.SLOT, Color("a5c7be")))
	close_btn.pressed.connect(hide_dialogue)
	header.add_child(close_btn)
	
	# Filet doré astral
	_rule(main_vbox)
	
	# Conteneur de défilement (ScrollContainer) avec le texte
	scroll_container = ScrollContainer.new()
	scroll_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll_container.custom_minimum_size = Vector2(0, 90)
	main_vbox.add_child(scroll_container)
	
	rich_text = RichTextLabel.new()
	rich_text.bbcode_enabled = true
	rich_text.fit_content = true
	rich_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rich_text.add_theme_font_size_override("normal_font_size", 18)
	rich_text.add_theme_font_size_override("italics_font_size", 18)
	rich_text.add_theme_font_size_override("bold_font_size", 18)
	rich_text.add_theme_color_override("default_color", Color("fff0d5"))
	rich_text.add_theme_constant_override("line_separation", 6)
	rich_text.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll_container.add_child(rich_text)
	
	# Barre inférieure de navigation
	choices_box = VBoxContainer.new()
	choices_box.add_theme_constant_override("separation", 8)
	main_vbox.add_child(choices_box)
	_rule(main_vbox)
	footer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 14)
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	main_vbox.add_child(footer)
	
	page_label = Label.new()
	page_label.text = Localization.tf("dlg.page", [1, 1])
	page_label.add_theme_font_override("font", Art.FONT)
	page_label.add_theme_font_size_override("font_size", 14)
	page_label.add_theme_color_override("font_color", Color("b8c4b4"))
	page_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(page_label)
	
	prev_btn = _make_btn(Localization.t("dlg.prev"), 170)
	prev_btn.pressed.connect(_on_prev_pressed)
	footer.add_child(prev_btn)
	
	next_btn = _make_btn(Localization.t("dlg.next"), 255)
	next_btn.pressed.connect(_on_next_pressed)
	footer.add_child(next_btn)

func _make_btn(btn_text: String, min_w := 170) -> Button:
	var btn := Button.new()
	btn.text = btn_text
	btn.focus_mode = Control.FOCUS_NONE
	Art.button(btn, 14, 40, min_w)
	return btn

func show_notice(prefix: String) -> void:
	if not notice:
		notice = Notice.new(true)
		notice.primary.pressed.connect(hide_dialogue)
		add_child(notice)
	_clear_choices()
	notice_prefix = prefix
	current_page_idx = 0
	current_callback = Callable()
	_refresh_notice()
	_open_dialogue()

func _refresh_notice() -> void:
	current_speaker = Localization.t(notice_prefix + "_speaker")
	current_title = Localization.t(notice_prefix + "_title")
	current_pages = [Localization.t(notice_prefix + "_text")]
	notice.caption.text = current_speaker.to_upper()
	notice.heading.text = current_title
	notice.narration.text = Localization.t(notice_prefix + "_intro")
	notice.message.text = current_pages[0]
	notice.primary.text = Localization.t(notice_prefix + "_close")

func show_dialogue(speaker: String, title: String, pages: Array[String], on_finished: Callable = Callable(), locale_provider: Callable = Callable()) -> void:
	if pages.is_empty():
		return
	notice_prefix = ""
	_clear_choices()
	current_speaker = speaker
	current_title = title
	current_pages = pages
	current_page_idx = 0
	current_callback = on_finished
	current_locale_provider = locale_provider
	
	speaker_label.text = speaker.to_upper()
	title_label.text = title
	_open_dialogue()

func _open_dialogue() -> void:
	if not is_open:
		previous_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	is_open = true
	
	shade.visible = true
	panel.visible = notice_prefix.is_empty()
	if notice: notice.visible = not panel.visible
	if panel.visible:
		_update_page()
	else:
		dialogue_page_changed.emit(0, 1)
	dialogue_started.emit(current_speaker)

func _clear_choices() -> void:
	current_choices.clear()
	choice_callback = Callable()
	for child in choices_box.get_children():
		choices_box.remove_child(child)
		child.queue_free()
	choices_box.hide()
	panel.offset_top = -345
	footer.show()

func show_choices(speaker: String, title: String, pages: Array[String], options: Array[String], on_choice: Callable, locale_provider: Callable = Callable()) -> void:
	show_dialogue(speaker, title, pages, Callable(), locale_provider)
	current_choices = options.duplicate()
	choice_callback = on_choice
	for i in options.size():
		var button := _make_btn("%d · %s" % [i + 1, options[i]], 0)
		button.focus_mode = Control.FOCUS_ALL
		button.pressed.connect(choose.bind(i))
		choices_box.add_child(button)
	_update_page()

func choose(index: int) -> void:
	if not is_open or index < 0 or index >= current_choices.size(): return
	if current_page_idx != current_pages.size() - 1: return
	var callback := choice_callback
	hide_dialogue()
	if callback.is_valid(): callback.call(index)

func _update_page() -> void:
	if current_page_idx < 0 or current_page_idx >= current_pages.size():
		return
	
	rich_text.text = current_pages[current_page_idx]
	page_label.text = Localization.tf("dlg.page", [current_page_idx + 1, current_pages.size()])
	
	prev_btn.visible = current_page_idx > 0
	var choosing := not current_choices.is_empty() and current_page_idx == current_pages.size() - 1
	choices_box.visible = choosing
	if choosing: choices_box.get_child(0).grab_focus()
	footer.visible = not choosing
	next_btn.visible = not choosing
	panel.offset_top = -405 if choosing else -345
	if current_page_idx == current_pages.size() - 1:
		next_btn.text = Localization.t("dlg.finish")
		next_btn.custom_minimum_size.x = 265
	else:
		next_btn.text = Localization.t("dlg.next")
		next_btn.custom_minimum_size.x = 255
		
	# Remettre l'ascenseur en haut de page
	scroll_container.scroll_vertical = 0
	dialogue_page_changed.emit(current_page_idx, current_pages.size())

func _on_prev_pressed() -> void:
	if current_page_idx > 0:
		current_page_idx -= 1
		_update_page()

func _on_next_pressed() -> void:
	if not current_choices.is_empty() and current_page_idx == current_pages.size() - 1: return
	if current_page_idx < current_pages.size() - 1:
		current_page_idx += 1
		_update_page()
	else:
		hide_dialogue()

func hide_dialogue() -> void:
	notice_prefix = ""
	if notice: notice.hide()
	if not is_open:
		shade.visible = false
		panel.visible = false
		return
		
	is_open = false
	shade.visible = false
	panel.visible = false
	
	# Restaurer le mode de capture de la souris si aucun menu n'est ouvert
	var inv = get_node_or_null("/root/Inventory")
	var pause = get_node_or_null("/root/PauseMenu")
	var quest_mgr = get_node_or_null("/root/QuestManager")
	var is_inv_open: bool = inv and inv.is_open
	var is_pause_open: bool = pause and pause.is_open
	var is_journal_open: bool = quest_mgr and quest_mgr.is_journal_open
	
	if not is_inv_open and not is_pause_open and not is_journal_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		
	var cb := current_callback
	current_callback = Callable()
	current_locale_provider = Callable()
	_clear_choices()
	var spk := current_speaker
	
	if cb.is_valid():
		cb.call()
		
	dialogue_finished.emit(spk)

func _on_shade_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# Clic en dehors du dialogue n'interfère pas
		pass

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or not is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo and not current_choices.is_empty():
		var index: int = event.keycode - KEY_1
		if index >= 0 and index < current_choices.size():
			get_viewport().set_input_as_handled()
			choose(index)
			return
		
	if Bindings.pressed(event, "interact") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_on_next_pressed()
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		hide_dialogue()
