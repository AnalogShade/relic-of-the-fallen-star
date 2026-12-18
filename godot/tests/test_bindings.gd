extends SceneTree
## Run with --script res://tests/test_bindings.gd. Camera and aiming require a display.
var bindings
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)
	else:
		print("PASS ", description)

func send(code: String, value := 1.0) -> void:
	var event: InputEvent = bindings.make_event(code)
	event.device = 3 if event is InputEventJoypadMotion or event is InputEventJoypadButton else 0
	if event is InputEventJoypadMotion:
		event.axis_value *= value
	else:
		event.pressed = value > 0.0
	if event is InputEventKey: event.keycode = event.physical_keycode
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(code: String) -> void:
	send(code)
	send(code, 0.0)

func run() -> void:
	bindings = root.get_node("Bindings")
	bindings.config_path = "user://test_controls_%d.json" % OS.get_process_id()
	bindings.reload_profiles()
	var menu = root.get_node("PauseMenu")
	var view = menu.controls_view
	var inventory = root.get_node("Inventory")
	var journal = root.get_node("QuestManager")
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	await process_frame
	for action in bindings.defaults[0]:
		if ProjectSettings.has_setting("input/" + action):
			var original = ProjectSettings.get_setting("input/" + action).events[0]
			check(InputMap.action_has_event(action, original), action + " unchanged")
	check(bindings.hint("axe") == "Ctrl + " + bindings.hint("claw"), "axe chord")
	tap("b6")
	check(menu.is_open and paused and menu.continue_button.has_focus(), "Start pauses from controller 3")
	await process_frame
	for i in 3:
		tap("b12")
		await process_frame
	check(menu.options_button.has_focus(), "D-pad navigates pause")
	tap("b0")
	await process_frame
	check(menu.options_view.visible, "A opens options")
	tap("b11")
	await process_frame
	tap("b0")
	await process_frame
	check(view.visible and view.device == 1 and view.tabs[1].has_focus(), "controller opens correct tab")
	if not view.visible: menu.show_controls_view()
	tap("b12")
	tap("b0")
	check(view.listening == "move_forward", "gamepad enters capture")
	send("-3", 0.15)
	check(view.listening == "move_forward" and view.pending_code.is_empty(), "ignores drift")
	send("-3", 0.85)
	send("-3", 0.0)
	check(view.pending_code == "-3", "axis conflict needs confirmation")
	tap("b1")
	check(not view.busy() and view.visible, "B cancels swap")
	view.buttons.look_down.grab_focus()
	tap("b12")
	await process_frame
	check(view.scroll.scroll_vertical > 0, "controller focus scrolls through bindings")
	view.buttons.jump.pressed.emit()
	tap("b8")
	check(bindings.profiles[1].jump == "b8" and bindings.profiles[0].jump == "k32", "separate bindings")
	view.tabs[0].pressed.emit()
	view.buttons.interact.pressed.emit()
	tap("k%d" % KEY_ESCAPE)
	check(view.visible and not view.busy(), "Escape cancels capture")
	view.buttons.jump.pressed.emit()
	tap("m8")
	check(bindings.profiles[0].jump == "m8", "extra mouse button")
	view.buttons.sprint.pressed.emit()
	tap("m4")
	check(bindings.profiles[0].sprint != "m4", "wheel cannot replace hold")
	view.buttons.journal.pressed.emit()
	tap("k73")
	check(view.pending_code == "k73" and bindings.profiles[0].journal == "k74", "keyboard conflict pending")
	view.reset.pressed.emit()
	bindings.reload_profiles()
	check(bindings.profiles[0].journal == "k73" and bindings.profiles[0].inventory == "k74" and bindings.profiles[1].jump == "b8", "swap and persistence")
	check(inventory.ui.inv_btn.text.begins_with("J"), "new shortcut on HUD")
	view.reset.pressed.emit()
	view.back.pressed.emit()
	check(bindings.profiles[0].jump == "m8", "cancel reset")
	menu.resume()
	tap("k74")
	check(inventory.is_open and not journal.is_journal_open, "old journal key opens only inventory")
	tap("b1")
	tap("k73")
	check(not inventory.is_open and journal.is_journal_open, "swapped journal key")
	tap("b1")
	check(not journal.is_journal_open, "B closes journal")
	check(bindings.reset(0) and bindings.profiles[0] == bindings.defaults[0] and bindings.profiles[1].jump == "b8", "independent reset")
	menu.open()
	menu.show_controls_view()
	view.select(1)
	view.reset.grab_focus()
	tap("b0")
	tap("b13")
	tap("b0")
	check(bindings.profiles == bindings.defaults, "reset all defaults via menu")
	menu.resume()
	var player = load("res://scenes/player.tscn").instantiate()
	world.add_child(player)
	player.gravity = 0
	player.position.y = 5
	inventory.add_item("first_echo")
	await physics_frame
	await process_frame
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	send("-1", 0.7)
	var axis := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	check(axis.y < -0.4 and axis.y > -1.0, "analog movement")
	tap("b1")
	check(player.dodge.pending == "move_forward", "directional charge")
	send("-1", 0.0)
	var zoom: float = player.arm.spring_length
	tap("b11")
	check(player.arm.spring_length < zoom, "D-pad zoom")
	tap("m5")
	check(is_equal_approx(player.arm.spring_length, zoom), "mouse remains active")
	check(bindings.bind_action(0, "zoom_in", "k86"), "change wheel binding")
	tap("m4")
	check(is_equal_approx(player.arm.spring_length, zoom), "old wheel binding inactive")
	tap("k86")
	check(player.arm.spring_length < zoom, "new key changes zoom")
	bindings.reset(0)
	if DisplayServer.get_name() != "headless":
		test_capture(player, inventory)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(bindings.config_path))
	print("Bindings failures = ", failures)
	quit(1 if failures else 0)

func test_capture(player: Node, inventory: Node) -> void:
	inventory.equipped = "axe"
	send("k%d" % KEY_CTRL)
	tap("m1")
	send("k%d" % KEY_CTRL, 0.0)
	check(player.axe_throw_requested, "Ctrl + click throws axe")
	inventory.equipped = ""
	var yaw: float = player.pivot.rotation.y
	send("+2")
	player._process(0.05)
	send("+2", 0.0)
	check(player.pivot.rotation.y < yaw, "right stick camera")
	send("+4", 0.8)
	check(player.fireball_aiming, "trigger aims")
	var cursor: Vector2 = player.fireball_cursor
	send("+2")
	player._process(0.05)
	send("+2", 0.0)
	check(player.fireball_cursor.x > cursor.x, "right stick aims")
	send("+4", 0.95)
	check(player.fireball_aiming and not player.fireball_requested, "holding trigger")
	send("+4", 0.0)
	check(not player.fireball_aiming and player.fireball_requested, "trigger release casts")
	player.cancel_fireball_aim()
	send("+4", 0.9)
	player._on_pad_changed(3, false)
	check(not player.fireball_aiming and not player.fireball_requested, "disconnect cancels aim")
	send("+4", 0.0)
