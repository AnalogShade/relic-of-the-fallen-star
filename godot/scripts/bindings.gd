extends Node
## One binding per device family. The original physical keys come from project.godot.
signal prompts_changed
const KEYBOARD := 0
const PAD := 1
const GROUPS := {
	"movement": ["move_forward", "move_backward", "move_left", "move_right", "sprint", "jump", "dodge", "look_left", "look_right", "look_up", "look_down", "zoom_in", "zoom_out"],
	"combat": ["claw", "axe_modifier", "axe", "fireball", "primordial_nova", "interact", "read_book"],
	"menus": ["inventory", "journal", "release_mouse", "reset_player"]
}
const KEY_EXTRAS := {
	"claw": "m1", "fireball": "m2", "zoom_in": "m4", "zoom_out": "m5",
	"axe_modifier": "k%d" % KEY_CTRL, "read_book": "k%d" % KEY_E
}
# k = physical key, m = mouse, b = standard joypad button, +/- = signed axis.
const PAD_DEFAULTS := {
	"move_forward": "-1", "move_backward": "+1", "move_left": "-0", "move_right": "+0",
	"look_left": "-2", "look_right": "+2", "look_up": "-3", "look_down": "+3",
	"sprint": "b%d" % JOY_BUTTON_LEFT_STICK, "jump": "b%d" % JOY_BUTTON_A,
	"dodge": "b%d" % JOY_BUTTON_B, "claw": "+5", "fireball": "+4",
	"axe": "b%d" % JOY_BUTTON_RIGHT_SHOULDER, "primordial_nova": "b%d" % JOY_BUTTON_LEFT_SHOULDER,
	"interact": "b%d" % JOY_BUTTON_X, "inventory": "b%d" % JOY_BUTTON_Y,
	"journal": "b%d" % JOY_BUTTON_DPAD_LEFT, "read_book": "b%d" % JOY_BUTTON_DPAD_RIGHT,
	"zoom_in": "b%d" % JOY_BUTTON_DPAD_UP, "zoom_out": "b%d" % JOY_BUTTON_DPAD_DOWN,
	"release_mouse": "b%d" % JOY_BUTTON_START, "reset_player": "b%d" % JOY_BUTTON_BACK
}
const WHEEL_ACTIONS := ["zoom_in", "zoom_out", "claw", "primordial_nova", "interact", "journal", "inventory", "read_book", "reset_player"]
var defaults := [{}, PAD_DEFAULTS]
var profiles: Array
var active_device := KEYBOARD
var config_path := "user://controls.json"
var _hints := {}

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	defaults[KEYBOARD] = KEY_EXTRAS.duplicate()
	for group in GROUPS.values():
		for action in group:
			if InputMap.has_action(action):
				var key: InputEventKey = InputMap.action_get_events(action)[0]
				defaults[KEYBOARD][action] = "k%d" % key.physical_keycode
			else:
				InputMap.add_action(action, 0.2 if action.begins_with("look_") else 0.5)
	# Keep menu navigation independent of the editable gameplay layout.
	var navigation := {
		"ui_accept": ["b0"], "ui_cancel": ["b1"],
		"ui_up": ["b11", "-1"], "ui_down": ["b12", "+1"],
		"ui_left": ["b13", "-0"], "ui_right": ["b14", "+0"]
	}
	for action in navigation:
		for code in navigation[action]:
			var event := make_event(code)
			event.device = -1
			if not InputMap.action_has_event(action, event):
				InputMap.action_add_event(action, event)
	reload_profiles()
	Input.joy_connection_changed.connect(_connection_changed)
	Localization.language_changed.connect(func(_lang): _hints.clear())

func reload_profiles() -> void:
	profiles = defaults.duplicate(true)
	if FileAccess.file_exists(config_path):
		var data = JSON.parse_string(FileAccess.get_file_as_string(config_path))
		if data is Array and data.size() == 2:
			for device in [KEYBOARD, PAD]:
				if data[device] is Dictionary:
					var candidate: Dictionary = profiles[device].duplicate()
					candidate.merge(data[device], true)
					if _valid(candidate, device):
						profiles[device] = candidate
	_apply()

func _valid(candidate: Dictionary, device: int) -> bool:
	var seen := {}
	for action in candidate:
		if not defaults[device].has(action) or not candidate[action] is String: return false
		var code: String = candidate[action]
		if seen.has(code) or not allowed(action, code, device): return false
		seen[code] = true
	return true

func allowed(action: String, code: String, device: int) -> bool:
	if code.length() < 2 or not code.substr(1).is_valid_int(): return false
	var index := code.substr(1).to_int()
	if index < 0 or str(index) != code.substr(1): return false
	if device == PAD:
		if code[0] == "b": return index < JOY_BUTTON_MAX
		return code[0] in ["+", "-"] and index < JOY_AXIS_MAX and (index < 4 or code[0] == "+")
	if code[0] == "k": return index > 0 and index < KEY_UNKNOWN
	if code[0] != "m" or index < 1 or index > MOUSE_BUTTON_XBUTTON2: return false
	return index < 4 or index > 7 or action in WHEEL_ACTIONS

func bind_action(device: int, action: String, code: String) -> bool:
	var candidate: Dictionary = profiles[device].duplicate()
	if not candidate.has(action): return false
	var conflict = candidate.find_key(code)
	if conflict != null: candidate[conflict] = candidate[action]
	candidate[action] = code
	return _valid(candidate, device) and _save(device, candidate)

func reset(device: int) -> bool:
	return _save(device, defaults[device].duplicate())

func _save(device: int, candidate: Dictionary) -> bool:
	var updated := profiles.duplicate()
	updated[device] = candidate
	var file := FileAccess.open(config_path, FileAccess.WRITE)
	if file == null or not file.store_string(JSON.stringify(updated)): return false
	file.close()
	profiles = updated
	_apply()
	return true

func _apply() -> void:
	for group in GROUPS.values():
		for action in group:
			Input.action_release(action)
			InputMap.action_erase_events(action)
			for profile in profiles:
				if profile.has(action):
					var event := make_event(profile[action])
					event.device = -1
					InputMap.action_add_event(action, event)
	_hints.clear()
	prompts_changed.emit()

func make_event(code: String) -> InputEvent:
	var index := code.substr(1).to_int()
	match code[0]:
		"k":
			var key := InputEventKey.new()
			key.physical_keycode = index as Key
			return key
		"m":
			var mouse := InputEventMouseButton.new()
			mouse.button_index = index as MouseButton
			return mouse
		"b":
			var button := InputEventJoypadButton.new()
			button.button_index = index as JoyButton
			return button
	var motion := InputEventJoypadMotion.new()
	motion.axis = index as JoyAxis
	motion.axis_value = 1.0 if code[0] == "+" else -1.0
	return motion

func capture_code(event: InputEvent, device: int) -> String:
	if device == KEYBOARD:
		if event is InputEventKey and event.pressed and not event.echo:
			return "k%d" % (event.physical_keycode if event.physical_keycode else event.keycode)
		if event is InputEventMouseButton and event.pressed:
			return "m%d" % event.button_index
	else:
		if event is InputEventJoypadButton and event.pressed:
			return "b%d" % event.button_index
		if event is InputEventJoypadMotion and absf(event.axis_value) >= 0.7:
			return ("+" if event.axis_value > 0 else "-") + str(event.axis)
	return ""

# Axis motion emits many events during a single press.
func pressed(event: InputEvent, action: String) -> bool:
	if event is InputEventJoypadMotion:
		return Input.is_action_just_pressed_by_event(action, event)
	return event.is_action_pressed(action)

func released(event: InputEvent, action: String) -> bool:
	if event is InputEventJoypadMotion:
		return Input.is_action_just_released_by_event(action, event)
	return event.is_action_released(action)

# Gameplay shortcuts must not steal clicks or directional input from an open menu.
func is_navigation(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT: return true
	for action in ["ui_accept", "ui_up", "ui_down", "ui_left", "ui_right"]:
		if event.is_action(action): return true
	return false

func observe(event: InputEvent) -> void:
	if (event is InputEventJoypadMotion and absf(event.axis_value) > 0.35) or (event is InputEventJoypadButton and event.pressed):
		_set_device(PAD)
	elif ((event is InputEventKey or event is InputEventMouseButton) and event.pressed) or (event is InputEventMouseMotion and event.relative.length() > 2):
		_set_device(KEYBOARD)

func _connection_changed(_id: int, connected: bool) -> void:
	if not connected and Input.get_connected_joypads().is_empty():
		_set_device(KEYBOARD)

func _set_device(device: int) -> void:
	if active_device == device: return
	active_device = device
	_hints.clear()
	prompts_changed.emit()

func with_hints(message: String) -> String:
	while "{" in message:
		var action := message.get_slice("{", 1).get_slice("}", 0)
		if action == "accept":
			var accept := "A / ×" if active_device == PAD else caption("k%d" % KEY_SPACE)
			message = message.replace("{accept}", accept)
		elif action == "axe" or profiles[active_device].has(action):
			message = message.replace("{" + action + "}", hint(action))
		else:
			break
	return message

func hint(action: String) -> String:
	if not _hints.has(action):
		if action == "axe" and active_device == KEYBOARD:
			_hints[action] = hint("axe_modifier") + " + " + hint("claw")
		else:
			_hints[action] = caption(profiles[active_device][action])
	return _hints[action]

func caption(code: String) -> String:
	var index := code.substr(1).to_int()
	var fr := Localization.get_language() == "fr"
	match code[0]:
		"k":
			if fr and index == KEY_SPACE: return "Espace"
			if fr and index == KEY_ESCAPE: return "Échap"
			if fr and index == KEY_SHIFT: return "Maj"
			var local := index if DisplayServer.get_name() == "headless" else DisplayServer.keyboard_get_keycode_from_physical(index as Key)
			return OS.get_keycode_string(local if local else index)
		"m":
			var names := ["", "Clic gauche", "Clic droit", "Clic milieu", "Molette haut", "Molette bas", "Molette gauche", "Molette droite", "Souris 4", "Souris 5"] if fr else ["", "Left click", "Right click", "Middle click", "Wheel up", "Wheel down", "Wheel left", "Wheel right", "Mouse 4", "Mouse 5"]
			return names[index]
		"b":
			var buttons := ["A / ×", "B / ○", "X / □", "Y / △", "Back / Select", "Guide", "Start / Options", "L3", "R3", "LB / L1", "RB / R1", "D-pad ↑", "D-pad ↓", "D-pad ←", "D-pad →"]
			if index < buttons.size(): return buttons[index]
			return ("Bouton " if fr else "Button ") + str(index)
		_:
			if index == JOY_AXIS_TRIGGER_LEFT: return "LT / L2"
			if index == JOY_AXIS_TRIGGER_RIGHT: return "RT / R2"
			if index > 3: return ("Axe " if fr else "Axis ") + str(index) + code[0]
			var stick := ("Stick G " if fr else "L stick ") if index < 2 else ("Stick D " if fr else "R stick ")
			var arrows := ["←", "↑"] if code[0] == "-" else ["→", "↓"]
			return stick + arrows[index % 2]
