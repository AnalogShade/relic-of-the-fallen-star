extends Node3D
## Proximity invitation; cancel rearms only after stepping away.
@export var returning := false
@export var reach := 2.5
var was_near := false
const Notice = preload("res://scripts/astral_notice.gd")
var dialog: Notice
var actor: CharacterBody3D
var previous_mode: Node.ProcessMode
var previous_mouse: Input.MouseMode

func _ready() -> void:
	add_to_group("interactable")
	var overlay := CanvasLayer.new()
	overlay.layer = 86
	add_child(overlay)
	dialog = Notice.new()
	dialog.hide()
	overlay.add_child(dialog)
	dialog.draw.connect(func(): dialog.draw_rect(Rect2(Vector2.ZERO, dialog.size), Color("06080c99")))
	dialog.primary.pressed.connect(_confirm)
	dialog.cancel.pressed.connect(_cancel)
	_refresh_dialog_texts()
	# CabinTravel parks and restores the same room. Keep the connection until
	# Godot frees the portal, since _ready won't run again on return.
	Localization.language_changed.connect(_on_language_changed)

func _on_language_changed(_lang: String) -> void:
	_refresh_dialog_texts()

func _refresh_dialog_texts() -> void:
	if not is_instance_valid(dialog): return
	dialog.heading.text = Localization.t("world.depths_dialog_title")
	dialog.message.text = Localization.t("world.depths_dialog_return" if returning else "world.depths_dialog_enter")
	dialog.primary.text = Localization.t("world.depths_ok_return" if returning else "world.depths_ok_enter")
	dialog.cancel.text = Localization.t("world.depths_cancel")

func _unhandled_input(event: InputEvent) -> void:
	if dialog.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel()

func _near() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	return player != null and player.global_position.distance_to(global_position) < reach

func _physics_process(_delta: float) -> void:
	var near := _near()
	if near and not was_near and not get_node("/root/CabinTravel").busy and not get_node("/root/Inventory").is_open:
		interact()
	was_near = near

func interaction_text() -> String:
	return Localization.t("world.return_entrance") if returning else Localization.t("world.enter_cave")

func can_interact() -> bool:
	return not get_node("/root/CabinTravel").busy and _near()

func interact() -> void:
	if not can_interact(): return
	# A manual interaction may arrive before the first proximity check.
	was_near = true
	actor = get_tree().get_first_node_in_group("player") as CharacterBody3D
	previous_mode = actor.process_mode
	previous_mouse = Input.mouse_mode
	actor.velocity = Vector3.ZERO
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	var travel := get_node("/root/CabinTravel")
	travel.busy = true
	travel.confirmation_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialog.show()
	dialog.primary.grab_focus()

func _release() -> void:
	dialog.hide()
	if is_instance_valid(actor): actor.process_mode = previous_mode
	Input.mouse_mode = previous_mouse
	var travel := get_node("/root/CabinTravel")
	travel.busy = false
	travel.confirmation_open = false

func _cancel() -> void:
	_release()

func _confirm() -> void:
	_release()
	var travel := get_node("/root/CabinTravel")
	if returning: travel.call_deferred("leave_subroom")
	else: travel.call_deferred("enter_subroom", "res://scenes/interiors/cave_depths.tscn")
