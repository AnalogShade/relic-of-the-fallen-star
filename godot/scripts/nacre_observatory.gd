extends Node3D
## Coastal branch of the First Echo. The journal owns both encounters. Only
## the two unfinished dial settings need separate save data.
const Beast = preload("res://scripts/nacre_beast.gd")
const ASTROLABE := preload("res://assets/enemies/nacre/Astrolabe.glb")
const REEFS := [
	preload("res://assets/enemies/nacre/Recif.glb"),
	preload("res://assets/enemies/nacre/Recif_Rosace.glb"),
	preload("res://assets/enemies/nacre/Recif_Pourpre.glb")
]
const LEDGER := preload("res://assets/enemies/nacre/Registre.glb")
const CHIME := preload("res://assets/audio/sfx/interactions/first_echo.wav")
const TIDE := "nacre_tide"
const WATCH := "watch_signal"
const BAYSIDE := Vector3(-32, 0.625, 134)
const SUMMIT := Vector3(64, 44.30, -74.45)
const HOMES := {"crab": Vector3(-15, 2.66, 127), "ray": Vector3(-52, 1.83, 128)}
const KEYS := ["story/nacre/gold", "story/nacre/blue"]
const DIRECTIONS := ["nacre.up", "nacre.right", "nacre.down", "nacre.left"]
const GOLD := Color("ffb535")
const BLUE := Color("27defe")

class Station extends Node3D:
	var reach := 3.9
	var marker: Label3D
	var dial: Node3D
	var hands: Array[Node3D] = []
	var core: MeshInstance3D
	var chart: ShaderMaterial
	var light: OmniLight3D

	func can_interact() -> bool:
		if DialogueManager.is_open or CabinTravel.busy: return false
		var p = get_tree().get_first_node_in_group("player")
		return p != null and p.global_position.distance_squared_to(global_position) <= reach * reach

	func interaction_text() -> String:
		return Localization.t("nacre.prompt.travel" if QuestManager.is_quest_completed(WATCH) else "nacre.prompt." + str(name))

	func interact() -> void:
		if can_interact(): get_parent().visit(self)

var bay: Station
var tower: Station
var beasts := {}
var poll := 0.0
var chime := AudioStreamPlayer.new()
var puzzle_camera: Camera3D
var previous_camera: Camera3D
var residents: Node3D
var tide_time := 0.0
var compass := preload("res://scripts/forest_guardian_hud.gd").new()
var stairs := PackedVector3Array()
var reef_surface := ShaderMaterial.new()

func _ready() -> void:
	bay = _make_station("bay", BAYSIDE, 1.0)
	tower = _make_station("tower", SUMMIT, 0.39)
	var book := LEDGER.instantiate() as Node3D
	book.position.z = 0.68
	tower.add_child(book)
	var book_rest := BoxShape3D.new()
	book_rest.size = Vector3(1.22, 0.88, 0.82)
	_body(tower, book_rest, Vector3(0, 0.4, 0.68))
	set_process(false)
	add_child(compass)
	compass.arrow.color = GOLD
	var steps := get_node_or_null("../Vigie/MarchesNaturelles/Marches")
	if steps:
		for step in steps.get_children():
			if step is MeshInstance3D and step.name.begins_with("Marche_"):
				stairs.append(step.global_position)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.113
	noise.fractal_octaves = 4
	var grain := NoiseTexture2D.new()
	grain.width = 256
	grain.height = 256
	grain.seamless = true
	grain.noise = noise
	reef_surface.shader = preload("res://shaders/nacre_reef.gdshader")
	reef_surface.set_shader_parameter("grain", grain)
	# Two tide pools and a smaller pair at the foot of the dial.
	_reef(Vector3(-41, 0.37, 137), 1.75, 1)
	_reef(Vector3(-38.8, 0.28, 138.2), 1.1, 0)
	_reef(Vector3(-43, 0.18, 140), 0.9, 2)
	_reef(Vector3(-45, 0.04, 142.5), 1.4, 0)
	_reef(Vector3(-47, -0.25, 146), 1.94, 2)
	_reef(Vector3(-24, 0.59, 136), 1.38, 2)
	_reef(Vector3(-22, 0.46, 137.3), 0.94, 1)
	_reef(Vector3(-24, 0.14, 141.5), 0.72, 0)
	_reef(Vector3(-18, 0.10, 143), 1.45, 1)
	_reef(Vector3(-20.3, -0.13, 145), 1.0, 2)
	_reef(Vector3(-34.7, 0.55, 134.4), 0.61, 0)
	_reef(Vector3(-29.2, 0.73, 134.2), 0.49, 1)
	chime.stream = CHIME
	chime.bus = &"SFX"
	chime.volume_db = -6
	add_child(chime)
	QuestManager.quest_started.connect(_refresh)
	QuestManager.quest_completed.connect(_refresh)
	QuestManager.objective_updated.connect(_refresh)
	_refresh()

func _reef(at: Vector3, size: float, variant: int) -> void:
	var rock := REEFS[variant].instantiate() as Node3D
	rock.scale = Vector3.ONE * size
	rock.position = at
	rock.rotation.y = at.x * 2.6
	add_child(rock)
	for mesh in rock.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = reef_surface
		mesh.lod_bias = 1.35
		mesh.visibility_range_end = 100
	if size < 0.8: return
	var shape := CylinderShape3D.new()
	shape.radius = size * 0.83
	shape.height = size * 0.92
	_body(self, shape, at + Vector3.UP * size * 0.19)

func _body(parent: Node3D, shape: Shape3D, at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_mask = 0
	body.position = at
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)

func _make_station(id: String, at: Vector3, size: float) -> Station:
	var station := Station.new()
	station.name = id
	station.position = at
	add_child(station)
	station.add_to_group("interactable")
	if id == "bay": station.rotation.y = PI
	else: station.reach = 3.1
	station.dial = ASTROLABE.instantiate()
	station.dial.scale = Vector3.ONE * size
	station.add_child(station.dial)
	for spec: Vector4 in [Vector4(4.14,1.38,1.95,0.1),Vector4(5.40,3.65,0.78,1.65),Vector4(3.20,1.22,0.55,4.08)]:
		var box := BoxShape3D.new()
		box.size = Vector3(spec.x, spec.y, spec.z) * size
		_body(station, box, Vector3.UP * spec.w * size)
	var centre := Node3D.new()
	centre.position.y = 2.73
	station.dial.add_child(centre)
	var plate := MeshInstance3D.new()
	var face := QuadMesh.new()
	face.size = Vector2(2.94, 2.94)
	plate.mesh = face
	plate.position.z = -0.184
	station.chart = ShaderMaterial.new()
	station.chart.shader = preload("res://shaders/nacre_chart.gdshader")
	plate.material_override = station.chart
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	centre.add_child(plate)
	for i in 2:
		var hand := Node3D.new()
		centre.add_child(hand)
		hand.position.z = 0.09 if i == 0 else -0.09
		station.hands.append(hand)
		var pointer := CylinderMesh.new()
		pointer.top_radius = 0.0
		pointer.bottom_radius = 0.155
		pointer.height = 1.32
		pointer.radial_segments = 6
		var tip := MeshInstance3D.new()
		tip.mesh = pointer
		tip.position.y = 0.66
		tip.material_override = _enamel(GOLD if i == 0 else BLUE, 1.25)
		hand.add_child(tip)
	station.core = MeshInstance3D.new()
	var jewel := SphereMesh.new()
	jewel.radial_segments = 8
	jewel.rings = 4
	jewel.radius = 0.25
	jewel.height = 0.5
	station.core.mesh = jewel
	centre.add_child(station.core)
	station.light = OmniLight3D.new()
	station.light.omni_range = 5.4 * size
	station.light.light_color = BLUE
	station.light.light_energy = 2.0
	station.light.distance_fade_enabled = true
	station.light.distance_fade_begin = 30
	centre.add_child(station.light)
	station.marker = Label3D.new()
	station.marker.text = "✦"
	station.marker.modulate = Color("ffe095")
	station.marker.outline_modulate = Color("4d351c")
	station.marker.font_size = 68
	station.marker.position.y = 5.43 * size + 0.35
	station.marker.visibility_range_end = 45
	station.marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	station.add_child(station.marker)
	return station

func _enamel(colour: Color, power: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.emission_enabled = true
	material.emission = colour
	material.emission_energy_multiplier = power
	return material

func _angle(i: int) -> int:
	return posmod(int(Inventory.collected.get(KEYS[i], 3 if i == 0 else 0)), 4)

func _refresh(_id := "", _index := 0, _done := false) -> void:
	if _id not in ["", TIDE, WATCH]: return
	var aligned := QuestManager.is_quest_completed(TIDE)
	var read := QuestManager.is_objective_completed(WATCH, "summit")
	var travel := QuestManager.is_quest_completed(WATCH)
	bay.marker.visible = QuestManager.is_quest_active(TIDE) and _both()
	tower.marker.visible = QuestManager.is_quest_active(WATCH) and not read
	for station: Station in [bay, tower]:
		var lit := aligned if station == bay else read
		station.chart.set_shader_parameter("awake", lit)
		station.light.visible = lit
		station.core.material_override = _enamel(BLUE if lit else Color("8e508f"), 2.5 if lit else 0.35)
		for i in 2:
			var hand := station.hands[i]
			hand.visible = (aligned or QuestManager.is_objective_completed(TIDE, "crab" if i == 0 else "ray")) if station == bay else aligned
			hand.rotation.z = -PI * (i if aligned else _angle(i) * 0.5)
		station.light.light_color = GOLD if travel else BLUE

func _both() -> bool:
	return QuestManager.is_objective_completed(TIDE, "crab") and QuestManager.is_objective_completed(TIDE, "ray")

func _guide(p: Vector3) -> void:
	if Inventory.is_open or DialogueManager.is_open or QuestManager.is_journal_open or CabinTravel.busy:
		compass.hide()
		return
	var target := BAYSIDE
	var waypoint := BAYSIDE
	var key := "nacre.bay"
	if QuestManager.active_quest_id == TIDE and QuestManager.is_quest_active(TIDE):
		var nearest := INF
		for kind in HOMES:
			if QuestManager.is_objective_completed(TIDE, kind): continue
			var point: Vector3 = beasts[kind].global_position if beasts.has(kind) else HOMES[kind]
			if point.distance_squared_to(p) >= nearest: continue
			nearest = point.distance_squared_to(p)
			target = point
			key = "enemy.name.glass_crab" if kind == "crab" else "enemy.name.eclipse_ray"
		waypoint = target
	elif QuestManager.active_quest_id == WATCH and QuestManager.is_quest_active(WATCH):
		var returning := QuestManager.is_objective_completed(WATCH, "summit")
		var npc := get_node_or_null("../MaelorHerboriste") as Node3D
		target = npc.global_position if returning and npc else SUMMIT
		key = "npc.maelor.name" if returning else "nacre.tower"
		waypoint = _stairs_waypoint(p, target, returning)
	else:
		compass.hide()
		return
	if p.distance_to(target) < (10.0 if key.begins_with("enemy.") else 4.0) or p.x < -110 or p.z < -140:
		compass.hide()
		return
	compass.point_to_waypoint(waypoint, p, "%s   ·   %d m" % [Localization.t(key), roundi(p.distance_to(target))])

func _stairs_waypoint(p: Vector3, target: Vector3, returning: bool) -> Vector3:
	# The path winds around the mountain. The direct bearing crosses a cliff.
	if stairs.is_empty(): return target
	var nearest := -1
	var best := 7.0 * 7.0
	for i in stairs.size():
		var d := p.distance_squared_to(stairs[i])
		if d < best:
			nearest = i
			best = d
	if nearest < 0:
		return target if returning or p.y > 39.0 else stairs[0]
	var next := nearest + (-11 if returning else 11)
	return stairs[next] if next >= 0 and next < stairs.size() else target

func _physics_process(delta: float) -> void:
	poll -= delta
	if poll > 0.0: return
	poll = 0.25
	if not QuestManager.is_quest_completed("echo_depths"): return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if not player: return
	var p := player.global_position
	_guide(p)
	if CabinTravel.busy: return
	if compass.visible: poll = 0.10
	var distance := p.distance_to(BAYSIDE)
	if QuestManager.is_quest_completed(TIDE):
		# Peaceful animals only exist close to the restored bay. They have
		# no combat groups, physics bodies or collision queries.
		if not compass.visible: poll = 0.55
		if distance < 48.0 and not residents:
			_return_to_sea()
		elif distance > 63.0 and residents:
			set_process(false)
			residents.queue_free()
			residents = null
		return
	if not QuestManager.is_quest_active(TIDE):
		if distance > 60.0 and not (p.x > -30.0 and p.x < 0.0 and p.z > 46.0 and p.z < 105.0): return
		QuestManager.start_quest(TIDE)
	if distance > 70.0:
		for actor in beasts.values():
			if is_instance_valid(actor): actor.queue_free()
		beasts.clear()
	elif distance < 56.0:
		for kind in HOMES:
			if beasts.has(kind) or QuestManager.is_objective_completed(TIDE, kind): continue
			var actor := Beast.new()
			actor.kind = kind
			actor.name = kind
			actor.position = HOMES[kind]
			actor.freed.connect(_recover)
			beasts[kind] = actor
			add_child(actor)

func _return_to_sea() -> void:
	residents = Node3D.new()
	residents.name = "TidePool"
	add_child(residents)
	for animal: PackedScene in [Beast.CRAB, Beast.RAY]:
		var model := animal.instantiate() as Node3D
		var crab := animal == Beast.CRAB
		model.scale = Vector3.ONE * (0.45 if crab else 0.78)
		residents.add_child(model)
		var animation := model.get_node("AnimationPlayer") as AnimationPlayer
		var clip := "Scuttle" if crab else "Glide"
		animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		animation.play(clip)
	_process(0.0)
	set_process(true)

func _process(delta: float) -> void:
	tide_time += delta
	var crab := residents.get_child(0) as Node3D
	var ray := residents.get_child(1) as Node3D
	var a := tide_time * 0.38
	crab.position = Vector3(-32 + 3.3 * sin(a), 0.15 - 0.07 * cos(a), 139.2 + 1.1 * cos(a))
	crab.rotation.y = atan2(3.3 * cos(a), -1.1 * sin(a))
	var b := tide_time * 0.32
	ray.position = Vector3(-32 + 15.0 * sin(b), 1.35 + 0.55 * sin(b * 4.0), 153.0 + 5.0 * cos(b))
	ray.rotation.y = atan2(15.0 * cos(b), -5.0 * sin(b))
	ray.rotation.z = sin(b) * 0.42

func _recover(kind: String) -> void:
	beasts.erase(kind)
	if not QuestManager.is_quest_active(TIDE): return
	QuestManager.complete_objective(TIDE, kind)
	chime.play()

func visit(station: Station) -> void:
	var speaker := Localization.t("nacre." + str(station.name))
	if QuestManager.is_quest_completed(WATCH):
		var options: Array[String] = [
			Localization.t("nacre.to.tower" if station == bay else "nacre.to.bay"),
			Localization.t("nacre.review"), Localization.t("nacre.stay")]
		DialogueManager.show_choices(speaker, "", [Localization.t("nacre.travel")], options,
			func(index: int):
				if index == 0: _travel(station)
				elif index == 1: _read(station)
		)
	elif QuestManager.is_quest_completed(TIDE):
		_read(station)
	elif station == tower:
		DialogueManager.show_dialogue("Naël", speaker, [Localization.t("nacre.sealed")])
	elif not QuestManager.is_quest_completed("echo_depths"):
		DialogueManager.show_dialogue("Naël", speaker, [Localization.t("nacre.sleep")])
	elif not _both():
		if not QuestManager.is_quest_active(TIDE): QuestManager.start_quest(TIDE)
		DialogueManager.show_dialogue("Naël", speaker, [Localization.t("nacre.broken")])
	else:
		_puzzle()

func _puzzle() -> void:
	# Frame the dial above the choice panel, even when approached from behind.
	if not puzzle_camera:
		puzzle_camera = Camera3D.new()
		add_child(puzzle_camera)
		puzzle_camera.position = BAYSIDE + Vector3(0, 4.5, -10.6)
		puzzle_camera.fov = 56
		puzzle_camera.look_at(BAYSIDE + Vector3(0, -0.42, 0))
	previous_camera = get_viewport().get_camera_3d()
	puzzle_camera.make_current()
	DialogueManager.dialogue_finished.connect(_restore_view, CONNECT_ONE_SHOT)
	var options: Array[String] = []
	for i in 2:
		var current := _angle(i)
		options.append(Localization.tf("nacre.gold" if i == 0 else "nacre.blue",
			[Localization.t(DIRECTIONS[current]), Localization.t(DIRECTIONS[(current+1)%4])]))
	DialogueManager.show_choices(Localization.t("nacre.bay"), Localization.t("quest.nacre_tide.title"),
		[Localization.t("nacre.riddle")], options, _turn)

func _restore_view(_speaker: String) -> void:
	if is_instance_valid(previous_camera) and previous_camera.is_inside_tree():
		previous_camera.make_current()

func _turn(index: int) -> void:
	if not QuestManager.is_quest_active(TIDE) or not _both(): return
	Inventory.collected[KEYS[index]] = (_angle(index) + 1) % 4
	if _angle(0) != 0 or _angle(1) != 2:
		_refresh()
		_puzzle()
		return
	QuestManager.complete_objective(TIDE, "align")
	QuestManager.complete_quest(TIDE)
	Progression.add_experience(80)
	QuestManager.start_quest(WATCH)
	chime.play()
	_read(bay)

func _read(station: Station) -> void:
	var prefix := "nacre.memory." if station == bay else "nacre.log."
	var pages: Array[String] = [Localization.t(prefix + "1"), Localization.t(prefix + "2")]
	if station == tower and QuestManager.is_quest_active(WATCH) and not QuestManager.is_objective_completed(WATCH,"summit"):
		DialogueManager.show_choices(Localization.t("nacre.tower"), Localization.t("quest.watch_signal.title"), pages,
			[Localization.t("nacre.keep")], func(index: int):
				if index == 0 and QuestManager.is_quest_active(WATCH):
					QuestManager.complete_objective(WATCH,"summit")
					chime.play()
		)
	else:
		DialogueManager.show_dialogue("Naël", Localization.t("nacre." + str(station.name)), pages)

func _travel(station: Station) -> void:
	var p = get_tree().get_first_node_in_group("player")
	if not p or not station.can_interact() or not QuestManager.is_quest_completed(WATCH): return
	if not p.is_on_floor() or p.gliding or p.dodge.active or p.is_attacking or p.is_casting_spell or p.rest_state != "" or p.damage_invulnerability > 0 or p.trip_remaining > 0:
		Inventory.ui.notify(Localization.t("nacre.wait"))
		return
	p.velocity = Vector3.ZERO
	p.restore_position(Vector3(64, 45.0, -72) if station == bay else Vector3(-32, 1.46, 131))
	p.stuck_recovery.reset()
	p.reset_physics_interpolation()
	chime.play()

