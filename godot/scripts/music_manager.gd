extends Node
## MusicManager — Gestionnaire de musique de fond (Autoload Singleton)
## Diffuse le thème principal et les musiques de lieu en fondu.

const DEFAULT_MUSIC_PATH := "res://assets/audio/music/main_music.mp3"
const DEFAULT_VOLUME_DB := -14.0
const CAVE_MUSIC_PATH := "res://assets/audio/music/cave_sous_la_pierre_noire.ogg"
const COLOSSUS_MUSIC_PATH := "res://assets/audio/music/colosse_de_braise.ogg"
const MAELOR_MUSIC_PATH := "res://assets/audio/music/la_lumiere_des_fenetres.ogg"
const TRANSITION_SECONDS := 1.5
const REGIONS = preload("res://scripts/music_regions.gd")
const OUTDOOR_FADE := 3.5
const REGION_INTERVAL := 0.25
const REGION_HOLD := 1.0

var player: AudioStreamPlayer
var music_stream: AudioStream
var cave_player: AudioStreamPlayer
var colossus_player: AudioStreamPlayer
var _battle := false
var maelor_player: AudioStreamPlayer
var _in_cave := false
var _in_maelor := false
var _volume_db := DEFAULT_VOLUME_DB
var _music_stopped := false
var _paused := false
var _transition: Tween
var _regions: Dictionary[StringName, AudioStreamPlayer] = {}
var _mix: Dictionary[AudioStreamPlayer, float] = {}
var _positions: Dictionary[AudioStreamPlayer, float] = {}
var _active: AudioStreamPlayer
var _region: StringName
var _candidate: StringName
var _held := 0.0
var _elapsed := 0.0

func _ready() -> void:
	# PROCESS_MODE_ALWAYS assure que la musique continue de jouer
	# même si le reste du jeu est mis en pause (ex: inventaire ou menu).
	process_mode = Node.PROCESS_MODE_ALWAYS

	player = AudioStreamPlayer.new()
	player.name = "BGMPlayer"
	player.bus = "Music"
	player.volume_db = DEFAULT_VOLUME_DB
	add_child(player)

	load_and_play(DEFAULT_MUSIC_PATH)
	_active = player
	_mix[player] = 1.0
	cave_player = _create_location_player("CaveBGMPlayer", CAVE_MUSIC_PATH)
	colossus_player = _create_location_player("ColossusBGMPlayer", COLOSSUS_MUSIC_PATH)
	maelor_player = _create_location_player("MaelorBGMPlayer", MAELOR_MUSIC_PATH)
	for id in REGIONS.TRACKS:
		_regions[id] = _create_location_player(str(id).capitalize() + "BGMPlayer", REGIONS.TRACKS[id])
	_apply_volumes()
	get_tree().node_added.connect(_on_location_node_changed)
	get_tree().node_removed.connect(_on_location_node_changed)
	_sync_location_music.call_deferred()

func _create_location_player(player_name: String, path: String) -> AudioStreamPlayer:
	var location_player := AudioStreamPlayer.new()
	location_player.name = player_name
	location_player.bus = "Music"
	var stream := load(path) as AudioStreamOggVorbis
	if stream:
		stream.loop = true
		location_player.stream = stream
	add_child(location_player)
	_mix[location_player] = 0.0
	return location_player

func _process(delta: float) -> void:
	if _music_stopped or _paused or _in_cave or _in_maelor:
		return
	_elapsed += delta
	if _elapsed < REGION_INTERVAL:
		return
	var region := _current_region()
	if region != _candidate:
		_candidate = region
		_held = 0.0
	else:
		_held += _elapsed
	_elapsed = 0.0
	if region != _region and _held >= REGION_HOLD:
		_select_region(region, OUTDOOR_FADE)

func _current_region() -> StringName:
	var scene := get_tree().current_scene
	if not scene:
		return &""
	if scene.scene_file_path == "res://scenes/interiors/farmhouse_room.tscn":
		return &"farm"
	if scene.scene_file_path != "res://scenes/world/open_world.tscn":
		return &""
	var hero := scene.get_node_or_null("Original/Player") as Node3D
	if not hero:
		return &""
	var p := hero.global_position
	return REGIONS.at(Vector2(p.x, p.z), _region)

func _select_region(region: StringName, duration: float) -> void:
	_region = region
	_candidate = region
	_held = 0.0
	var target: AudioStreamPlayer = _regions.get(region, player)
	_fade_to(target if target.stream else player, duration)

func _on_location_node_changed(node: Node) -> void:
	if node.is_in_group("cave_music") or node.is_in_group("maelor_music"):
		_sync_location_music.call_deferred()

func _sync_location_music() -> void:
	var in_maelor := maelor_player.stream != null and get_tree().get_first_node_in_group("maelor_music") != null
	var in_cave := not in_maelor and cave_player.stream != null and get_tree().get_first_node_in_group("cave_music") != null
	if in_cave == _in_cave and in_maelor == _in_maelor:
		return
	_in_cave = in_cave
	_in_maelor = in_maelor
	if not in_cave: _battle = false
	if in_maelor or in_cave:
		_fade_to(maelor_player if in_maelor else (colossus_player if _battle else cave_player), TRANSITION_SECONDS)
	else:
		_select_region(_current_region(), TRANSITION_SECONDS)

func colossus_battle(active: bool) -> void:
	if _battle == active: return
	_battle = active
	if _in_cave:
		_fade_to(colossus_player if active else cave_player, 0.68 if active else 1.8)

func _fade_to(target: AudioStreamPlayer, duration: float) -> void:
	if target == _active:
		return
	_active = target
	if _transition and _transition.is_valid():
		_transition.kill()
	if not _music_stopped:
		_play_active_location_music()
	# En cas de demi-tour, repartir des gains audibles à cet instant.
	_transition = create_tween()
	_transition.tween_method(_crossfade.bind(_mix.duplicate()), 0.0, 1.0, duration)
	_transition.tween_callback(_stop_inactive_location_music)

func _crossfade(progress: float, initial: Dictionary) -> void:
	for track in _mix:
		_mix[track] = lerpf(initial[track], 1.0 if track == _active else 0.0, progress)
	_apply_volumes()

func _play_active_location_music() -> void:
	if not _active.playing:
		_active.play(_positions.get(_active, 0.0))
	_active.stream_paused = _paused

func _stop_inactive_location_music() -> void:
	for track in _mix:
		if track == _active or not track.playing:
			continue
		if track == player:
			# Keep the stream position without decoding a silent MP3 throughout
			# a region, interior or boss encounter.
			player.stream_paused = true
			continue
		if track != cave_player and track != maelor_player and track != colossus_player:
			_positions[track] = track.get_playback_position()
		track.stop()

func _apply_volumes() -> void:
	for track in _mix:
		track.volume_db = _volume_db + linear_to_db(maxf(_mix[track], 0.0001))

func load_and_play(path: String) -> void:
	if ResourceLoader.exists(path):
		music_stream = load(path)
		if music_stream is AudioStreamMP3:
			music_stream.loop = true
		player.stream = music_stream

		# Sécurité supplémentaire pour garantir le bouclage en continu
		if not player.finished.is_connected(_on_music_finished):
			player.finished.connect(_on_music_finished)

		player.play()
	else:
		push_warning("[MusicManager] Fichier musical introuvable : %s" % path)

func _on_music_finished() -> void:
	if player and player.stream and not _music_stopped and _active == player:
		player.play()

func play_music() -> void:
	if _music_stopped:
		if not _in_cave and not _in_maelor:
			_select_region(_current_region(), OUTDOOR_FADE)
		# Après le menu, aucun morceau précédent ne reste à atténuer.
		if _transition and _transition.is_valid():
			_transition.kill()
		_crossfade(1.0, _mix)
		_music_stopped = false
	_play_active_location_music()

func stop_music() -> void:
	_music_stopped = true
	_paused = false
	_positions.clear()
	for music_player in _mix:
		music_player.stop()

func pause_music() -> void:
	_paused = true
	for music_player in _mix:
		music_player.stream_paused = true

func resume_music() -> void:
	_paused = false
	for music_player in _mix:
		music_player.stream_paused = music_player == player and _active != player and _mix[player] == 0.0

func set_volume_db(value: float) -> void:
	_volume_db = value
	_apply_volumes()

func get_volume_db() -> float:
	return _volume_db

func is_playing() -> bool:
	return _active.playing if _active else false
