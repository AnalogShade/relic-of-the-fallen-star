extends Node3D
## Only actual deaths in this cave count. A parked room or a freed body
## never advances the seal. Persist names, independent of patrol shuffling.
const Colossus = preload("res://scripts/ember_colossus.gd")
const BOSS = preload("res://scenes/ember_colossus.tscn")
const VICTORY := "cave/ember_colossus"
const SENTINEL := "cave/sentinel/"
const MOUND := Vector3(14.35,-7.0,32.15)
const Art = preload("res://scripts/astral_ui.gd")
var remaining := {}
var total := 0
var boss: CharacterBody3D
var mound: StaticBody3D
var stones: Array[Mesh] = []
var stone_skin: ShaderMaterial
var seal: Node3D
var hud
var delay := 0.0
var visited := false
@onready var chest := get_node("../EchoChest")
@onready var player: CharacterBody3D = get_node("../Player")

func cleared() -> bool:
	# Previously opened saves may have left the relic inside a full chest.
	return Inventory.collected.has(VICTORY) or chest.opened or Inventory.collected.has(chest.LOOT_KEY) or Inventory.has_fireball_relic()

func slain(id: String) -> bool:
	return Inventory.collected.has(SENTINEL + id)

func watch(golem: CharacterBody3D) -> void:
	remaining[golem.name] = golem
	golem.defeated.connect(_sentinel_down.bind(golem.name), CONNECT_ONE_SHOT)

func _sentinel_down(id: StringName) -> void:
	remaining.erase(id)
	Inventory.collected[SENTINEL+str(id)] = true
	if remaining.is_empty():
		delay = 0.85
		stone_skin.set_shader_parameter("heat",0.72)

func seal_chest(count: int) -> void:
	total = count
	chest.sealed = true
	hud = preload("res://scripts/forest_guardian_hud.gd").new()
	add_child(hud)
	hud.bar.add_theme_stylebox_override("fill",Art.bar_gradient_fill(Color("832333"),Color("ef7637"),Color("ffde82")))
	_build_seal()
	var library := preload("res://assets/environment/rocks_blender/roches_bibliotheque.glb").instantiate()
	for rock in library.find_children("*","MeshInstance3D",true,false):
		if not "Mouss" in rock.name and rock.mesh.get_aabb().size.length() > 1.0:
			stones.append(rock.mesh)
	library.free()
	stone_skin = Colossus.lava_material(stones[0],true)
	_pile()

func _build_seal() -> void:
	seal = Node3D.new()
	chest.add_child(seal)
	seal.position = Vector3(0,0.73,0.605)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("bf5c1e")
	gold.emission_enabled = true
	gold.emission = Color("ff6f17")
	gold.emission_energy_multiplier = 2.1
	for i in 2:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.outer_radius = 0.35 - i*0.12
		torus.inner_radius = torus.outer_radius - 0.022
		torus.rings = 48 if i==0 else 4
		ring.mesh = torus
		ring.material_override = gold
		ring.rotation.x = PI/2
		seal.add_child(ring)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ff7d28")
	lamp.position.z = 0.36
	lamp.omni_range = 2.2
	lamp.light_energy = 1.2
	seal.add_child(lamp)

func _pile() -> void:
	mound = StaticBody3D.new()
	mound.name = "Scree"
	mound.position = MOUND
	add_child(mound)
	var collider := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.height = 2.3
	shape.radius = 1.8
	collider.shape = shape
	collider.position.y = 1.15
	mound.add_child(collider)
	stone_skin.set_shader_parameter("heat",0.72 if remaining.is_empty() else 0.065)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1847
	for i in 23:
		var stone := MeshInstance3D.new()
		stone.mesh = stones[i%stones.size()]
		stone.material_override = stone_skin
		var floor_idx := 0 if i<13 else (1 if i<20 else 2)
		var angle := i*2.4
		var r := rng.randf_range(0.78,1.62) if floor_idx==0 else (0.84 if floor_idx==1 else 0.38)
		stone.position = Vector3(cos(angle)*r, floor_idx*0.68-0.14, sin(angle)*r)
		stone.rotation = Vector3(rng.randf_range(-0.25,0.25),angle,rng.randf_range(-0.21,0.21))
		stone.scale = Vector3(rng.randf_range(1.27,1.82),rng.randf_range(1.02,1.41),rng.randf_range(1.21,1.79)) / stone.mesh.get_aabb().size
		mound.add_child(stone)

func _erupt() -> void:
	mound.collision_layer = 0
	var scatter := mound.create_tween().set_parallel(true)
	for stone in mound.get_children():
		if not stone is MeshInstance3D: continue
		var t: float = 0.72 + 0.235*stone.position.y
		var outward: Vector3 = (stone.position*Vector3(1,0,1)).normalized()
		scatter.tween_method(_throw.bind(stone,stone.position,outward),0.0,1.0,t).set_delay(0.16+stone.position.y*0.11)
	scatter.chain().tween_callback(mound.queue_free)
	boss = BOSS.instantiate()
	boss.position = MOUND
	add_child(boss)
	boss.falling_rock.mesh = stones[1]
	boss.falling_rock.material_override = stone_skin
	boss.defeated.connect(_boss_down, CONNECT_ONE_SHOT)
	MusicManager.colossus_battle(true)

func _throw(t: float, stone: MeshInstance3D, origin: Vector3, direction: Vector3) -> void:
	stone.position = origin + direction * 2.4*t + Vector3.UP * (7.4*t*(1-t) - (origin.y+1.62)*t*t)
	stone.rotation.x = t*4.0
	stone.rotation.z = -t*3.0

func _boss_down() -> void:
	Inventory.collected[VICTORY] = true
	chest.sealed = false
	MusicManager.colossus_battle(false)
	hud.hide()
	set_process(false)
	var fade := seal.create_tween()
	fade.tween_property(seal,"scale",Vector3.ONE*0.01,0.45)
	fade.tween_callback(seal.queue_free)
	if not QuestManager.is_quest_active("echo_depths") and not QuestManager.is_quest_completed("echo_depths"):
		QuestManager.start_quest_from_cave()
	QuestManager.complete_objective("echo_depths","defeat_sentinels")
	Inventory.ui.notify(Localization.t("sanctuary.released"))

func _process(delta: float) -> void:
	if not hud: return
	delay = maxf(0,delay-delta)
	var p := player.global_position
	var in_room := p.distance_to(Colossus.ARENA) < 11.6 and p.y < -4.1 and p.x > -1.5
	visited = visited or in_room
	if is_instance_valid(boss) and (p.distance_to(Colossus.ARENA) > 14.0 or p.x < -3.2):
		boss.queue_free()
		boss = null
		MusicManager.colossus_battle(false)
		_pile()
		delay = 1.5
	if Inventory.is_open or QuestManager.is_journal_open or DialogueManager.is_open:
		hud.hide()
		return
	if not remaining.is_empty():
		# Keep hidden patrols a surprise. Guide the player back to stragglers
		# once the sanctuary has been seen or only two sentinels remain.
		if not visited and remaining.size() > 2:
			hud.show()
			hud.arrow.hide()
			hud.bar.hide()
			hud.label.text = Localization.tf("sanctuary.count",[total-remaining.size(),total])
			return
		var nearest: Node3D
		for guard in remaining.values():
			if not nearest or guard.global_position.distance_squared_to(p) < nearest.global_position.distance_squared_to(p):
				nearest = guard
		var distance := roundi(p.distance_to(nearest.global_position))
		hud.point_to_waypoint(nearest.global_position,p,Localization.tf("sanctuary.hunt",[total-remaining.size(),total,distance]))
	elif not is_instance_valid(boss):
		hud.point_to_waypoint(MOUND,p,Localization.tf("sanctuary.awake",[roundi(p.distance_to(MOUND))]))
		if in_room and delay <= 0: _erupt()
	else:
		hud.show()
		hud.arrow.hide()
		hud.bar.show()
		hud.bar.value = 100.0*boss.health/boss.max_health
		var text := Localization.t("enemy.name.colossus")
		var cue: String = boss.attack
		if boss.state == "rise": cue = "rise"
		if boss.state == "recover": cue = "opening"
		if not cue.is_empty(): text += "    ·    " + Localization.t("sanctuary."+cue)
		hud.label.text = text

func _exit_tree() -> void:
	if is_instance_valid(boss): MusicManager.colossus_battle(false)
