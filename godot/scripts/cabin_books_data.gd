extends RefCounted
## Central definitions and persistence helpers for the three ancient leather-bound cabin volumes.

const BOOKS := [
	{
		"id": "herbier",
		"volume": "I",
		"leather_color": Color("1a3425"),
		"ribbon_color": Color("6e1f22"),
		"gold_color": Color("deba6c"),
	},
	{
		"id": "decoctions",
		"volume": "II",
		"leather_color": Color("563118"),
		"ribbon_color": Color("1d4a34"),
		"gold_color": Color("e6c06e"),
	},
	{
		"id": "chroniques",
		"volume": "III",
		"leather_color": Color("3a1815"),
		"ribbon_color": Color("b8903c"),
		"gold_color": Color("e0b968"),
	},
]

const TEXTURE_DIR := "res://assets/environment/world/books/"

static func get_book(book_id: String) -> Dictionary:
	for entry in BOOKS:
		if entry.id == book_id:
			return entry
	return {}

static func flag_key(book_id: String) -> String:
	# Prefix "story/" is persisted automatically by SaveManager.
	return "story/cabin_books/" + book_id

static func is_read(context: Node, book_id: String) -> bool:
	var inv := context.get_node_or_null("/root/Inventory")
	if not inv:
		return false
	return bool(inv.collected.get(flag_key(book_id), false))

static func mark_read_and_reward(context: Node, book_id: String) -> bool:
	if get_book(book_id).is_empty():
		return false
	var inv := context.get_node_or_null("/root/Inventory")
	if not inv:
		return false
	var key := flag_key(book_id)
	if bool(inv.collected.get(key, false)):
		return false
	inv.collected[key] = true
	var prog := context.get_node_or_null("/root/Progression")
	if prog:
		# Guaranteed +1 full level while preserving Naël's existing XP progress.
		prog.add_experience(prog.experience_required())
	return true

static func cover_texture_path(book_id: String, lang: String) -> String:
	var code := "en" if lang == "en" else "fr"
	return TEXTURE_DIR + "cover_" + book_id + "_" + code + ".png"

static func leather_texture_path(book_id: String) -> String:
	return TEXTURE_DIR + "leather_" + book_id + ".png"

static func load_cover_texture(book_id: String, lang: String) -> Texture2D:
	return load(cover_texture_path(book_id, lang)) as Texture2D

static func load_leather_texture(book_id: String) -> Texture2D:
	return load(leather_texture_path(book_id)) as Texture2D
