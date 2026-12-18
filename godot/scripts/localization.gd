extends Node
## Localization — Centralized FR / EN language manager (Autoload Singleton).
## Persists user language choice and notifies live UI nodes on change.

signal language_changed(lang: String)

const Data = preload("res://scripts/translations_data.gd")
const CONFIG_PATH := "user://language_settings.cfg"
const SECTION := "language"
const SUPPORTED := ["fr", "en"]
const DISPLAY_NAMES := {
	"fr": "Français",
	"en": "English",
}

const ENEMY_NAME_KEYS := {
	"Tourteau de verre": "enemy.name.glass_crab",
	"Raie d’éclipse": "enemy.name.eclipse_ray",
	"Gardien de la forêt": "enemy.name.forest_guardian",
	"Scorpion des sables": "enemy.name.emberclaw",
	"Sand Scorpion": "enemy.name.emberclaw",
	"Jeune scorpion des sables": "enemy.name.emberclaw_young",
	"Young Sand Scorpion": "enemy.name.emberclaw_young",
	"Scorpion des dunes": "enemy.name.emberclaw_medium",
	"Dune Scorpion": "enemy.name.emberclaw_medium",
	"Araignée géante": "enemy.name.giant_spider",
	"Giant Spider": "enemy.name.giant_spider",
	"Araignée de la couvée": "enemy.name.brood_spider",
	"Brood Spider": "enemy.name.brood_spider",
	"Araignée Rôdeuse": "enemy.name.prowler_spider",
	"Prowler Spider": "enemy.name.prowler_spider",
	"Araignée Gardienne": "enemy.name.guardian_spider",
	"Guardian Spider": "enemy.name.guardian_spider",
	"Matriarche de la Forêt Maléfique": "enemy.name.matriarch",
	"Matriarch of the Cursed Forest": "enemy.name.matriarch",
	"Bandit": "enemy.name.bandit",
	"Bandit vert": "enemy.name.bandit_green",
	"Green Bandit": "enemy.name.bandit_green",
	"Bandit jaune": "enemy.name.bandit_yellow",
	"Yellow Bandit": "enemy.name.bandit_yellow",
	"Bandit noir": "enemy.name.bandit_black",
	"Black Bandit": "enemy.name.bandit_black",
	"Petit Golem": "enemy.name.small_golem",
	"Small Golem": "enemy.name.small_golem",
	"Golem": "enemy.name.golem",
	"Grand Golem": "enemy.name.great_golem",
	"Great Golem": "enemy.name.great_golem",
	"Colosse de braise": "enemy.name.colossus",
	"Dévoreur du lac": "enemy.name.lake_devourer",
	"Lake Devourer": "enemy.name.lake_devourer",
	"Ogre gardien": "enemy.name.ogre_guardian",
	"Guardian Ogre": "enemy.name.ogre_guardian",
}

const LOCATION_NAME_KEYS := {
	"Aventure": "loc.adventure",
	"Adventure": "loc.adventure",
	"Profondeurs de la grotte": "loc.cave_depths",
	"Cave Depths": "loc.cave_depths",
	"Entrée de la grotte": "loc.cave_entrance",
	"Cave Entrance": "loc.cave_entrance",
	"Cabane du forestier": "loc.forester_cabin",
	"Forester's Cabin": "loc.forester_cabin",
	"Forêt des lueurs": "loc.glimmering_forest",
	"Glimmering Forest": "loc.glimmering_forest",
	"Inconnu": "pause.unknown_location",
	"Unknown": "pause.unknown_location",
}

var current_language: String = "fr"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	TranslationServer.set_locale(current_language)

func set_language(lang: String) -> void:
	var normalized := lang.to_lower()
	if normalized not in SUPPORTED:
		return
	if current_language == normalized:
		return
	current_language = normalized
	TranslationServer.set_locale(current_language)
	save_settings()
	language_changed.emit(current_language)

func get_language() -> String:
	return current_language

func t(key: String) -> String:
	var table: Dictionary = Data.TRANSLATIONS.get(current_language, Data.TRANSLATIONS["fr"])
	if table.has(key):
		var message := str(table[key])
		return Bindings.with_hints(message) if "{" in message else message
	var fallback: Dictionary = Data.TRANSLATIONS["fr"]
	if fallback.has(key):
		return str(fallback[key])
	return key

func tf(key: String, args: Array) -> String:
	return t(key) % args

func enemy_name(raw_name: String) -> String:
	var key: String = ENEMY_NAME_KEYS.get(raw_name, "")
	if not key.is_empty():
		return t(key)
	return raw_name

func location_name(raw_name: String) -> String:
	var key: String = LOCATION_NAME_KEYS.get(raw_name, "")
	if not key.is_empty():
		return t(key)
	return raw_name

func load_settings() -> void:
	var config := ConfigFile.new()
	var err := config.load(CONFIG_PATH)
	if err == OK:
		var saved := str(config.get_value(SECTION, "locale", "fr")).to_lower()
		if saved in SUPPORTED:
			current_language = saved

func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value(SECTION, "locale", current_language)
	config.save(CONFIG_PATH)
