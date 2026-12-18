extends Node
const AbilityHUD = preload("res://scripts/ability_hud.gd")
const COOLDOWN := 7.0
var cooldown := 0.0
var hud: AbilityHUD
var actor: CharacterBody3D

func _ready() -> void:
	actor = get_parent() as CharacterBody3D
	hud = AbilityHUD.new()
	add_child(hud)
	hud.setup("Supernova", preload("res://assets/ui/astral/supernova.png"), AbilityHUD.NOVA_X, _refresh_hud)

func _refresh_hud() -> void:
	hud.set_state(Inventory.equipment.has("primordial_wave"), int(cooldown <= 0.0), 1, cooldown, COOLDOWN)

func _physics_process(delta: float) -> void:
	if not actor._is_ui_blocking(): cooldown = maxf(0, cooldown - delta)

func try_cast() -> bool:
	if actor.trip_remaining > 0.0: return false
	var bag := get_node("/root/Inventory")
	if not bag.equipment.has("primordial_wave") or bag.is_open or actor._is_ui_blocking(): return false
	if get_tree().paused or get_node("/root/CabinTravel").busy or actor.health <= 0 or actor.guardian_knockback > 0 or actor.rest_state != "" or actor.swimming or actor.dodge.active or actor.is_attacking or cooldown > 0: return false
	actor.cancel_fireball_aim()
	var nova := preload("res://scripts/spells/primordial_nova.gd").new()
	nova.damage *= get_node("/root/Progression").magic_multiplier()
	actor.get_parent().add_child(nova)
	nova.global_position = actor.global_position
	nova.bind_caster(actor.get_node("Nael/Armature/Skeleton3D"), actor)
	cooldown = COOLDOWN
	return true
