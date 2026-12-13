extends RefCounted
## Coordonnées XZ du monde extérieur. Les intérieurs sont gérés par MusicManager.

const FOREST = preload("res://scripts/corrupted_forest_zone.gd")
const FARM = preload("res://scripts/farm_clearance.gd")
const LOWER_TOWN := Rect2(-263, -64, 69, 82)
const BRIDGE := Rect2(-200, -16, 26, 16)

const TRACKS := {
	&"forest": "res://assets/audio/music/les_racines_creuses.ogg",
	&"beach": "res://assets/audio/music/la_baie_de_nacre.ogg",
	&"desert": "res://assets/audio/music/le_vent_des_caravanes.ogg",
	&"farm": "res://assets/audio/music/la_ronde_des_moissons.ogg",
	&"town": "res://assets/audio/music/les_lanternes_du_pont.ogg",
}

static func at(p: Vector2, current: StringName = &"") -> StringName:
	# Une marge de sortie évite les allers-retours à la lisière d'une zone.
	if FOREST.corruption_mask(p) >= (0.20 if current == &"forest" else 0.5):
		return &"forest"
	if p.y >= (104.0 if current == &"beach" else 111.0):
		return &"beach"
	var town_margin := 4.0 if current == &"town" else 0.0
	if LOWER_TOWN.grow(town_margin).has_point(p) or BRIDGE.grow(town_margin).has_point(p):
		return &"town"
	var farm_margin := 10.0 if current == &"farm" else 6.0
	if FARM.FARM_RECT.grow(farm_margin).has_point(p) or FARM.SPUR_RECT.grow(farm_margin).has_point(p):
		return &"farm"

	# Même progression du sable vers l'est et le nord que dans world_ground.gdshader.
	var expansion := maxf(p.x - 96.0, -p.y - 104.0)
	var sand := smoothstep(39.0, 93.0, expansion) * (1.0 - smoothstep(96.0, 144.0, -p.x))
	var north := smoothstep(168.0, 195.0, -p.y) * smoothstep(-210.0, -90.0, p.x)
	if maxf(sand, north) >= (0.24 if current == &"desert" else 0.42):
		return &"desert"
	return &""
