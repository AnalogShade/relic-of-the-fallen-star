extends VBoxContainer

const Art = preload("res://scripts/astral_ui.gd")
const LABELS := {"primordial_nova": "nova", "release_mouse": "pause", "reset_player": "respawn"}
var device := Bindings.KEYBOARD
var tabs: Array[Button] = []
var buttons := {}
var heading: Label
var status: Label
var connection: Label
var back: Button
var reset: Button
var scroll: ScrollContainer
var content: VBoxContainer
var timer: Timer
var listening := ""
var pending_code := ""
var confirming_reset := false

func build() -> void:
	add_theme_constant_override("separation", 9)
	heading = _label(self, "", 24, Art.GOLD)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := _row(self)
	for index in [Bindings.KEYBOARD, Bindings.PAD]:
		var tab := _button(row, "", 16, 42)
		tab.pressed.connect(select.bind(index))
		tabs.append(tab)
	connection = _label(self, "", 14, Color("b4c9be"))
	connection.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	connection.clip_text = true
	connection.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(HSeparator.new())
	scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(560, 350)
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 4)
	scroll.add_child(content)
	add_child(HSeparator.new())
	status = _label(self, "", 15, Art.MINT)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.y = 44
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var footer := _row(self)
	reset = _button(footer, "", 16, 44)
	reset.pressed.connect(_confirm)
	back = _button(footer, "", 16, 44)
	timer = Timer.new()
	timer.one_shot = true
	timer.timeout.connect(cancel)
	add_child(timer)
	Input.joy_connection_changed.connect(_connected)

func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	return row

func _button(row: HBoxContainer, title: String, size_px: int, height: int) -> Button:
	var btn := Button.new()
	Art.button(btn, size_px, height)
	btn.text = title
	btn.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(btn)
	return btn

func _label(parent: Control, title: String, size_px: int, tint: Color) -> Label:
	var label: Label = Inventory.ui.label(title, size_px, tint)
	parent.add_child(label)
	return label

func _connected(_id: int, _added: bool) -> void:
	if device == Bindings.PAD:
		_update_connection.call_deferred()

func _update_connection() -> void:
	if device == Bindings.KEYBOARD:
		connection.text = Localization.t("ctrl.keyboard_hint")
	else:
		var names := PackedStringArray()
		for id in Input.get_connected_joypads():
			names.append(Input.get_joy_name(id))
		connection.text = Localization.t("ctrl.none") if names.is_empty() else "✓  " + ", ".join(names)
	connection.tooltip_text = connection.text

func select(index: int) -> void:
	device = index
	heading.text = Localization.t("ctrl.title")
	for i in tabs.size():
		var active := device == i
		var title := Localization.t("ctrl.keyboard" if i == Bindings.KEYBOARD else "ctrl.pad")
		tabs[i].text = ("✓  " if active else "") + title
		tabs[i].add_theme_stylebox_override("normal", Art.plate(Art.LIT if active else Art.REST))
		tabs[i].add_theme_color_override("font_color", Art.GOLD if active else Color("e8e1cc"))
	_update_connection()
	buttons.clear()
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	for category in Bindings.GROUPS:
		_label(content, Localization.t("ctrl.cat." + category), 14, Art.GOLD)
		for action in Bindings.GROUPS[category]:
			if not Bindings.profiles[device].has(action): continue
			var panel := PanelContainer.new()
			var style: StyleBoxFlat = Inventory.ui.style(Color("16201e", 0.65), Color("2e3b36", 0.45), 1)
			style.set_content_margin_all(3)
			style.content_margin_left = 12
			panel.add_theme_stylebox_override("panel", style)
			content.add_child(panel)
			var row := _row(panel)
			var label := _label(row, _title(action), 15, Color("e8e1cc"))
			label.size_flags_horizontal = SIZE_EXPAND_FILL
			var btn := _button(row, "", 14, 35)
			btn.custom_minimum_size.x = 204
			btn.size_flags_horizontal = SIZE_SHRINK_END
			btn.pressed.connect(_listen.bind(action))
			buttons[action] = btn
	# Explicit neighbours allow the focus to traverse the clipped part of the list.
	var list := buttons.values()
	for i in list.size():
		var btn: Button = list[i]
		btn.focus_neighbor_top = btn.get_path_to(list[i - 1] if i else tabs[device])
		btn.focus_neighbor_bottom = btn.get_path_to(list[i + 1] if i + 1 < list.size() else back)
	for tab in tabs:
		tab.focus_neighbor_bottom = tab.get_path_to(list.front())
	scroll.scroll_vertical = 0
	cancel()
	if is_visible_in_tree(): tabs[device].grab_focus()

func _title(action: String) -> String:
	return Localization.t("ctrl." + str(LABELS.get(action, action)))

func _lock(locked: bool) -> void:
	for btn in buttons.values() + tabs:
		btn.disabled = locked
	back.text = Localization.t("ctrl.cancel" if locked else "ctrl.back")
	# Keep focus in the confirmation row.
	for btn in [reset, back]:
		btn.focus_neighbor_top = btn.get_path_to(btn if locked else buttons.values().back())

func cancel(message := "") -> void:
	var previous := listening
	timer.stop()
	listening = ""
	pending_code = ""
	confirming_reset = false
	_lock(false)
	reset.disabled = false
	reset.text = Localization.t("ctrl.reset")
	status.text = Localization.t("ctrl.instructions") if message.is_empty() else message
	for action in buttons:
		var btn: Button = buttons[action]
		btn.text = Bindings.caption(Bindings.profiles[device][action])
		btn.accessibility_name = _title(action) + " · " + btn.text
	if not previous.is_empty() and is_visible_in_tree():
		buttons[previous].grab_focus()

func _listen(action: String) -> void:
	listening = action
	_lock(true)
	reset.disabled = true
	buttons[action].text = "…"
	status.text = Localization.t("ctrl.listen_key" if device == Bindings.KEYBOARD else "ctrl.listen_pad")
	timer.start(10)

func busy() -> bool:
	return confirming_reset or not listening.is_empty()

func handle(event: InputEvent) -> bool:
	if not busy(): return false
	var escape: bool = event is InputEventKey and event.pressed and (event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE)
	if escape or (device == Bindings.KEYBOARD and event.is_action_pressed("ui_cancel")):
		cancel()
		return true
	if confirming_reset or not pending_code.is_empty():
		if event.is_action_pressed("ui_cancel"):
			cancel()
			return true
		return false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and back.get_global_rect().has_point(event.position):
		return false
	var code := Bindings.capture_code(event, device)
	if code.is_empty(): return true
	timer.stop()
	var profile: Dictionary = Bindings.profiles[device]
	var other = profile.find_key(code)
	if not Bindings.allowed(listening, code, device) or (other != null and not Bindings.allowed(other, profile[listening], device)):
		cancel(Localization.t("ctrl.invalid"))
	elif other != null and other != listening:
		pending_code = code
		reset.disabled = false
		reset.text = Localization.t("ctrl.swap")
		status.text = Localization.tf("ctrl.conflict", [Bindings.caption(code), _title(other)])
		back.grab_focus()
	else:
		_finish(Bindings.bind_action(device, listening, code))
	return true

func _confirm() -> void:
	if not pending_code.is_empty():
		_finish(Bindings.bind_action(device, listening, pending_code))
	elif confirming_reset:
		_finish(Bindings.reset(device))
	else:
		confirming_reset = true
		_lock(true)
		reset.text = Localization.t("ctrl.confirm")
		status.text = Localization.t("ctrl.reset_pad" if device == Bindings.PAD else "ctrl.reset_key")
		back.grab_focus()

func _finish(ok: bool) -> void:
	cancel(Localization.t("ctrl.saved" if ok else "ctrl.error"))
