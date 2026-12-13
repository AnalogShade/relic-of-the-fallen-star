extends Node3D
const Reed = preload("res://scripts/dream_reed.gd")
const ToolPose = preload("res://scripts/nael_tool_pose.gd")
const RAISE_TIME := 0.25
var rod: Node3D
var axe: Node3D
var reed: Node3D
var pose_active := false
var lift := 0.0
var cast := 0.0
var tug := 0.0
var fishing: Node3D
@onready var player := get_parent()
@onready var model: Node3D = player.get_node("Nael")
var aim_reticle: Control

func _enter_tree() -> void:
	# The outdoor player returns here after equipment changes in the cabin.
	call_deferred("refresh")

func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 11
	add_child(layer)
	aim_reticle = preload("res://scripts/spells/fireball_reticle.gd").new()
	aim_reticle.compact = true
	layer.add_child(aim_reticle)
	aim_reticle.hide()
	Inventory.changed.connect(refresh)

func refresh() -> void:
	if not is_inside_tree() or not is_node_ready(): return
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if not skeleton: return
	if not is_instance_valid(rod):
		rod = preload("res://assets/items/fishing_rod.glb").instantiate()
		add_child(rod)
		reed = Reed.new()
		add_child(reed)
		var pose := ToolPose.new()
		pose.held = self
		skeleton.add_child(pose)
		var attachment := BoneAttachment3D.new()
		attachment.name = "AxeHand"
		attachment.bone_idx = skeleton.find_bone("RightHand")
		skeleton.add_child(attachment)
		axe = preload("res://assets/items/axe.glb").instantiate()
		attachment.add_child(axe)
		var palm := Basis(Vector3.UP, ToolPose.PALM_TWIST)
		var compensation := Vector3.ONE / skeleton.global_basis.get_scale()
		axe.position = palm * Vector3(ToolPose.GRIP_OFFSET, ToolPose.KNUCKLES, 0) * compensation
		axe.basis = (palm * Basis(Vector3.UP, Vector3.FORWARD, Vector3.LEFT)).scaled(compensation)
	_update_tools()

func _update_tools() -> void:
	var casting: bool = player.is_casting_spell and player.ranged_item == "sleep_dart"
	var free_hands: bool = (not player.swimming and player.rest_state == ""
			and player.trip_remaining <= 0 and not player.dodge.active and not player.dive_kick.active)
	axe.visible = free_hands and Inventory.equipped == "axe" and not player.is_casting_spell
	free_hands = free_hands and (not player.is_attacking or casting)
	rod.visible = free_hands and Inventory.equipped == "fishing_rod"
	reed.visible = free_hands and Inventory.equipped == "sleep_dart" and Inventory.get_item_count("sleep_dart") > 0
	pose_active = rod.visible or reed.visible
	if not reed.visible: lift = 0
	if not rod.visible: cast = 0

func _physics_process(delta: float) -> void:
	if not is_instance_valid(rod): return
	_update_tools()
	_frame_reed(delta)
	var aiming: bool = player.ranged_item == "sleep_dart" and (player.fireball_aiming or player.fireball_requested or player.is_casting_spell)
	lift = move_toward(lift, 1.0 if reed.visible and aiming else 0.0, delta / RAISE_TIME)
	var waiting: bool = rod.visible and is_instance_valid(fishing) and fishing.state != "idle"
	cast = move_toward(cast, 1.0 if waiting else 0.0, delta * 3.0)
	tug = move_toward(tug, 1.0 if waiting and fishing.state == "bite" else 0.0, delta * 6.0)

# Shift the spring arm on equip so the hood doesn't cover the action.
# Keep the existing zoom and mouse-controlled camera angles.
func _frame_reed(delta: float) -> void:
	var arm: SpringArm3D = player.arm
	if not reed.visible and is_zero_approx(arm.position.x): return
	var offset := 0.0
	if reed.visible:
		var pivot := arm.get_parent() as Node3D
		var start := pivot.global_position
		var end := start + pivot.global_basis.x * 0.97
		var ray := PhysicsRayQueryParameters3D.create(start, end, 1, [player.get_rid()])
		var wall := get_world_3d().direct_space_state.intersect_ray(ray)
		offset = 0.75 if wall.is_empty() else maxf(0.0, start.distance_to(wall.position) - arm.margin)
	arm.position.x = move_toward(arm.position.x, offset, delta * 3.5)

func facing_target() -> Vector3:
	if reed and reed.visible and player.fireball_aiming:
		return player.fireball_target - player.global_position
	if rod and rod.visible and is_instance_valid(fishing) and fishing.state != "idle":
		return fishing.global_position - player.global_position
	return Vector3.ZERO

func _process(_delta: float) -> void:
	aim_reticle.visible = is_instance_valid(axe) and axe.visible and not player.fireball_aiming and not player._is_ui_blocking() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not get_tree().paused
