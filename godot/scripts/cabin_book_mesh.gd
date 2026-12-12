extends RefCounted
## Procedural 3D mesh builders for antique leather-bound closed and open volumes.
const BooksData = preload("res://scripts/cabin_books_data.gd")

const PAGES_EDGE_PATH := "res://assets/environment/world/books/pages_edge.png"
const OPEN_PAGES_PATH := "res://assets/environment/world/books/open_pages.png"

static func _leather_material(book_id: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = BooksData.load_leather_texture(book_id)
	mat.roughness = 0.78
	mat.metallic = 0.04
	return mat

static func _cover_material(book_id: String, lang: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = BooksData.load_cover_texture(book_id, lang)
	mat.roughness = 0.66
	mat.metallic = 0.14
	return mat

static func _gold_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("d8b25c")
	mat.roughness = 0.34
	mat.metallic = 0.72
	return mat

static func _pages_edge_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(PAGES_EDGE_PATH) as Texture2D
	mat.roughness = 0.92
	mat.metallic = 0.0
	return mat

static func _open_page_quad_mesh(width: float, height: float, u0: float, u1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width * 0.5
	var hh := height * 0.5
	var n := Vector3.UP
	# Quad lying in XZ plane, top normal +Y, text upright when viewed from +Z toward -Z.
	var p_tl := Vector3(-hw, 0.0, -hh)
	var p_tr := Vector3(hw, 0.0, -hh)
	var p_br := Vector3(hw, 0.0, hh)
	var p_bl := Vector3(-hw, 0.0, hh)
	st.set_normal(n); st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p_tl)
	st.set_normal(n); st.set_uv(Vector2(u1, 0.0)); st.add_vertex(p_tr)
	st.set_normal(n); st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p_br)
	st.set_normal(n); st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p_tl)
	st.set_normal(n); st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p_br)
	st.set_normal(n); st.set_uv(Vector2(u0, 1.0)); st.add_vertex(p_bl)
	return st.commit()

static func build_closed_book(book_id: String, lang: String) -> Node3D:
	## Origin sits cleanly at the center of the bottom face (Y = 0 rests flush on the tabletop).
	## Front cover title faces +Y, top of cover points toward -Z (readable from +Z side).
	var info := BooksData.get_book(book_id)
	var root := Node3D.new()
	root.name = "Book_" + book_id
	root.set_meta("book_id", book_id)

	var w := 0.255
	var d := 0.355
	var h := 0.056
	var board_t := 0.008

	var leather_mat := _leather_material(book_id)
	var cover_mat := _cover_material(book_id, lang)
	var gold_mat := _gold_material()
	var pages_mat := _pages_edge_material()

	# Bottom cover board
	var bottom := MeshInstance3D.new()
	var bottom_mesh := BoxMesh.new()
	bottom_mesh.size = Vector3(w, board_t, d)
	bottom.mesh = bottom_mesh
	bottom.position = Vector3(0.0, board_t * 0.5, 0.0)
	bottom.material_override = leather_mat
	root.add_child(bottom)

	# Recessed parchment page block
	var pages := MeshInstance3D.new()
	var pages_mesh := BoxMesh.new()
	pages_mesh.size = Vector3(w - 0.018, h - board_t * 2.0, d - 0.020)
	pages.mesh = pages_mesh
	pages.position = Vector3(0.005, h * 0.5, 0.0)
	pages.material_override = pages_mat
	root.add_child(pages)

	# Top cover board
	var top := MeshInstance3D.new()
	var top_mesh := BoxMesh.new()
	top_mesh.size = Vector3(w, board_t, d)
	top.mesh = top_mesh
	top.position = Vector3(0.0, h - board_t * 0.5, 0.0)
	top.material_override = leather_mat
	root.add_child(top)

	# Engraved leather front cover face (flush atop top board)
	var cover_face := MeshInstance3D.new()
	cover_face.name = "CoverFace"
	cover_face.mesh = _open_page_quad_mesh(w - 0.002, d - 0.002, 0.0, 1.0)
	cover_face.position = Vector3(0.0, h + 0.0007, 0.0)
	cover_face.material_override = cover_mat
	root.add_child(cover_face)

	# Rounded spine along -X edge
	var spine := MeshInstance3D.new()
	var spine_mesh := CylinderMesh.new()
	spine_mesh.top_radius = h * 0.5
	spine_mesh.bottom_radius = h * 0.5
	spine_mesh.height = d
	spine_mesh.radial_segments = 12
	spine.mesh = spine_mesh
	spine.rotation.x = PI * 0.5
	spine.scale = Vector3(0.42, 1.0, 1.0)
	spine.position = Vector3(-w * 0.5 + 0.002, h * 0.5, 0.0)
	spine.material_override = leather_mat
	root.add_child(spine)

	# Four raised medieval binding ribs (nerfs) with antique gold accent across the spine
	for z_ratio in [-0.32, -0.11, 0.11, 0.32]:
		var rib := MeshInstance3D.new()
		var rib_mesh := CylinderMesh.new()
		rib_mesh.top_radius = h * 0.53
		rib_mesh.bottom_radius = h * 0.53
		rib_mesh.height = 0.009
		rib_mesh.radial_segments = 10
		rib.mesh = rib_mesh
		rib.rotation.x = PI * 0.5
		rib.scale = Vector3(0.48, 1.0, 1.0)
		rib.position = Vector3(-w * 0.5 + 0.001, h * 0.5, d * z_ratio)
		rib.material_override = gold_mat
		root.add_child(rib)

	# Four antique brass corner clasps on the front cover
	var clasp_mesh := BoxMesh.new()
	clasp_mesh.size = Vector3(0.022, 0.003, 0.022)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var clasp := MeshInstance3D.new()
			clasp.mesh = clasp_mesh
			clasp.position = Vector3(sx * (w * 0.5 - 0.012), h + 0.0004, sz * (d * 0.5 - 0.012))
			clasp.material_override = gold_mat
			root.add_child(clasp)

	# Silk bookmark ribbon peeking out from the bottom page edge (+Z)
	var ribbon := MeshInstance3D.new()
	var ribbon_mesh := BoxMesh.new()
	ribbon_mesh.size = Vector3(0.016, 0.002, 0.042)
	ribbon.mesh = ribbon_mesh
	ribbon.position = Vector3(0.018, h * 0.48, d * 0.5 + 0.014)
	ribbon.rotation.y = 0.14
	var ribbon_mat := StandardMaterial3D.new()
	ribbon_mat.albedo_color = info.get("ribbon_color", Color("6e1f22"))
	ribbon_mat.roughness = 0.85
	ribbon.material_override = ribbon_mat
	root.add_child(ribbon)

	return root

static func update_closed_book_language(book_node: Node3D, lang: String) -> void:
	if not is_instance_valid(book_node) or not book_node.has_meta("book_id"):
		return
	var face := book_node.get_node_or_null("CoverFace") as MeshInstance3D
	if not face:
		return
	var book_id := str(book_node.get_meta("book_id"))
	face.material_override = _cover_material(book_id, lang)

static func build_open_book(book_id: String) -> Node3D:
	## Open leather-bound manuscript held by Naël while seated.
	## Origin sits at the center spine hinge; open pages face +Y and tilt toward the reader.
	var info := BooksData.get_book(book_id)
	var root := Node3D.new()
	root.name = "OpenBook_" + book_id

	var half_w := 0.175
	var page_d := 0.255
	var wing_angle := 0.36  # ~21 deg upward open V-spread

	var leather_mat := _leather_material(book_id)
	var gold_mat := _gold_material()
	var pages_edge_mat := _pages_edge_material()

	var open_tex := load(OPEN_PAGES_PATH) as Texture2D
	var page_mat := StandardMaterial3D.new()
	page_mat.albedo_texture = open_tex
	page_mat.roughness = 0.90
	page_mat.metallic = 0.0

	# Central spine hinge
	var spine := MeshInstance3D.new()
	var spine_mesh := BoxMesh.new()
	spine_mesh.size = Vector3(0.028, 0.012, page_d + 0.016)
	spine.mesh = spine_mesh
	spine.position = Vector3(0.0, -0.008, 0.0)
	spine.material_override = leather_mat
	root.add_child(spine)

	# Spine gold bands underneath
	for z_ratio in [-0.32, -0.11, 0.11, 0.32]:
		var band := MeshInstance3D.new()
		var band_mesh := BoxMesh.new()
		band_mesh.size = Vector3(0.031, 0.014, 0.007)
		band.mesh = band_mesh
		band.position = Vector3(0.0, -0.009, (page_d + 0.012) * z_ratio)
		band.material_override = gold_mat
		root.add_child(band)

	# Left (-1) and Right (+1) hinged halves
	for side in [-1.0, 1.0]:
		var wing := Node3D.new()
		wing.rotation.z = side * wing_angle
		root.add_child(wing)

		# Hard leather cover board
		var board := MeshInstance3D.new()
		var board_mesh := BoxMesh.new()
		board_mesh.size = Vector3(half_w + 0.012, 0.007, page_d + 0.016)
		board.mesh = board_mesh
		board.position = Vector3(side * (half_w * 0.5 + 0.008), -0.006, 0.0)
		board.material_override = leather_mat
		wing.add_child(board)

		# Stack of parchment sheets resting on board
		var block := MeshInstance3D.new()
		var block_mesh := BoxMesh.new()
		block_mesh.size = Vector3(half_w, 0.015, page_d)
		block.mesh = block_mesh
		block.position = Vector3(side * (half_w * 0.5 + 0.004), 0.005, 0.0)
		block.material_override = pages_edge_mat
		wing.add_child(block)

		# Top inked manuscript page surface
		var u0 := 0.0 if side < 0.0 else 0.5
		var u1 := 0.5 if side < 0.0 else 1.0
		var sheet := MeshInstance3D.new()
		sheet.mesh = _open_page_quad_mesh(half_w, page_d, u0, u1)
		sheet.position = Vector3(side * (half_w * 0.5 + 0.004), 0.0132, 0.0)
		sheet.material_override = page_mat
		wing.add_child(sheet)

	# Silk ribbon bookmark draped neatly over the center gutter
	var ribbon := MeshInstance3D.new()
	var ribbon_mesh := BoxMesh.new()
	ribbon_mesh.size = Vector3(0.010, 0.002, page_d + 0.045)
	ribbon.mesh = ribbon_mesh
	ribbon.position = Vector3(0.0, 0.011, 0.018)
	var ribbon_mat := StandardMaterial3D.new()
	ribbon_mat.albedo_color = info.get("ribbon_color", Color("6e1f22"))
	ribbon_mat.roughness = 0.85
	ribbon.material_override = ribbon_mat
	root.add_child(ribbon)

	return root
