extends Node3D
## Replaces the three generic table book boxes with engraved leather volumes and allows direct interaction.
const BooksData = preload("res://scripts/cabin_books_data.gd")
const BookMesh = preload("res://scripts/cabin_book_mesh.gd")

const TABLE_CENTER := Vector3(-0.125, 0.66, -2.1875)
const BOOK_PLACEMENTS := {
	# Volume I lies clearly on the right half of the table, slightly angled toward Naël.
	"herbier": {"pos": Vector3(0.11, 0.66, -2.14), "rot_y": -0.24},
	# Volumes III & II form an antique staggered stack on the left half of the table.
	"chroniques": {"pos": Vector3(-0.33, 0.66, -2.23), "rot_y": 0.28},
	"decoctions": {"pos": Vector3(-0.31, 0.716, -2.20), "rot_y": 0.06},
}

var book_nodes: Dictionary = {}

func _ready() -> void:
	name = "CabinTableBooks"
	position = TABLE_CENTER
	add_to_group("cabin_table_books")
	_strip_legacy_books()
	_spawn_volumes()
	Localization.language_changed.connect(_on_language_changed)

func _exit_tree() -> void:
	if is_instance_valid(Localization) and Localization.language_changed.is_connected(_on_language_changed):
		Localization.language_changed.disconnect(_on_language_changed)

func _strip_legacy_books() -> void:
	var interior := get_parent().get_node_or_null("Architecture/Interior")
	if not interior:
		return
	for node in interior.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if not mi or not (mi.mesh is ArrayMesh):
			continue
		var src := mi.mesh as ArrayMesh
		var has_legacy_book := false
		for s in range(src.get_surface_count()):
			var mat := src.surface_get_material(s)
			if mat and mat.resource_name.begins_with("Livre"):
				has_legacy_book = true
				break
		if not has_legacy_book:
			continue
		var rebuilt := ArrayMesh.new()
		for s in range(src.get_surface_count()):
			var mat := src.surface_get_material(s)
			if mat and mat.resource_name.begins_with("Livre"):
				continue
			var arrays := src.surface_get_arrays(s)
			var blend_arrays := src.surface_get_blend_shape_arrays(s)
			rebuilt.add_surface_from_arrays(src.surface_get_primitive_type(s), arrays, blend_arrays)
			rebuilt.surface_set_material(rebuilt.get_surface_count() - 1, mat)
		mi.mesh = rebuilt

func _spawn_volumes() -> void:
	var lang: String = Localization.get_language()
	for book_id in BOOK_PLACEMENTS.keys():
		var placement: Dictionary = BOOK_PLACEMENTS[book_id]
		var volume := BookMesh.build_closed_book(book_id, lang)
		# Node itself sits at TABLE_CENTER; position each book cleanly in local space.
		volume.position = placement.pos - TABLE_CENTER
		volume.rotation.y = placement.rot_y
		add_child(volume)
		book_nodes[book_id] = volume

func _on_language_changed(lang: String) -> void:
	for book_id in book_nodes.keys():
		BookMesh.update_closed_book_language(book_nodes[book_id], lang)

func set_book_visible(book_id: String, value: bool) -> void:
	var node := book_nodes.get(book_id) as Node3D
	if is_instance_valid(node):
		node.visible = value
	_refresh_stack_heights()

func show_all_books() -> void:
	for node in book_nodes.values():
		if is_instance_valid(node):
			node.visible = true
	_refresh_stack_heights()

func _refresh_stack_heights() -> void:
	var bottom_node := book_nodes.get("chroniques") as Node3D
	var top_node := book_nodes.get("decoctions") as Node3D
	if is_instance_valid(top_node):
		var base_pos: Vector3 = BOOK_PLACEMENTS["decoctions"].pos - TABLE_CENTER
		if is_instance_valid(bottom_node) and not bottom_node.visible:
			top_node.position = Vector3(base_pos.x, 0.0, base_pos.z)
		else:
			top_node.position = base_pos
