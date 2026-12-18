extends RefCounted
## Shared UI art. Coordinates are pixels in the original 1254 × 1254 sheets.
const METAL = preload("res://assets/ui/astral/forge.png")
const ITEMS = preload("res://assets/ui/astral/butin.png")
const EXTRA_ICON_PATHS := {
	"galet": "res://assets/ui/items/galet.svg",
	"aloe": "res://assets/ui/astral/aloe.png",
	"potato": "res://assets/ui/astral/potato.png",
	"tomato": "res://assets/ui/astral/tomato.png",
	"wheat": "res://assets/ui/items/wheat.svg",
	"flour": "res://assets/ui/items/flour.svg",
}
const FONT = preload("res://assets/ui/title/Cinzel.ttf")
const DISPLAY = preload("res://assets/ui/title/CinzelDecorative-Bold.ttf")
const CREST := Rect2(30, 0, 1194, 357)
const COMPASS := Rect2(821, 755, 388, 394)
const CORNER := Rect2(38, 772, 372, 444)
const SLOT := Rect2(470, 815, 294, 286)
const REST := Rect2(18, 560, 1218, 158)
const LIT := Rect2(18, 361, 1218, 158)
const GOLD := Color("f1ce8f")
const MINT := Color("87f5e2")
const IDS := [
	"first_echo", "primordial_wave", "axe", "fishing_rod",
	"mushroom", "dream_fern", "blueberry", "raspberry",
	"golden_berry", "trout", "bread", "chicken",
	"hunter_stew", "sleep_dart", "bag", "coins"
]
static var icons := {}
static var plates := {}

static func sprite(region: Rect2, sheet: Texture2D = METAL) -> AtlasTexture:
	var tex := AtlasTexture.new()
	tex.atlas = sheet
	tex.region = region
	tex.filter_clip = true
	return tex

static func item(id: String) -> Texture2D:
	if id == "chicken_breast": id = "chicken"
	if not icons.has(id):
		var i := IDS.find(id)
		if i < 0:
			if EXTRA_ICON_PATHS.has(id):
				icons[id] = load(EXTRA_ICON_PATHS[id]) as Texture2D
				return icons[id]
			return null
		var x := [0, 315, 626, 945, 1254]
		var y := [0, 312, 625, 939, 1254]
		var col := i % 4
		var row := floori(i / 4.0)
		icons[id] = sprite(Rect2(x[col], y[row], x[col+1]-x[col], y[row+1]-y[row]), ITEMS)
	return icons[id]

static func picture(tex: Texture2D) -> TextureRect:
	var view := TextureRect.new()
	view.texture = tex
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return view

static func plate(region: Rect2, tint := Color.WHITE) -> StyleBoxTexture:
	var key := [region, tint]
	if not plates.has(key):
		var box := StyleBoxTexture.new()
		box.texture = METAL
		box.region_rect = region
		box.modulate_color = tint
		box.set_content_margin_all(0)
		plates[key] = box
	return plates[key]

static func button(btn: Button, size := 17, height := 44, width := 0) -> void:
	btn.custom_minimum_size = Vector2(width, height)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	btn.add_theme_font_override("font", FONT)
	btn.add_theme_font_size_override("font_size", size)
	btn.add_theme_constant_override("outline_size", 4)
	btn.add_theme_color_override("font_outline_color", Color("060911d0"))
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		btn.add_theme_color_override(state, Color("ffedc8") if state == "font_color" else Color("fffdec"))
	btn.add_theme_color_override("font_disabled_color", Color("aaa596"))
	btn.add_theme_stylebox_override("normal", plate(REST))
	btn.add_theme_stylebox_override("hover", plate(LIT))
	btn.add_theme_stylebox_override("focus", plate(LIT))
	btn.add_theme_stylebox_override("pressed", plate(LIT, Color("b5cabf")))
	btn.add_theme_stylebox_override("disabled", plate(REST, Color("858585")))

static func frame(panel: PanelContainer, padding := 32, vertical := 24) -> void:
	# Nine-slice keeps the thickness of the gilded rim independent of window size.
	var border := StyleBoxTexture.new()
	border.texture = METAL
	border.region_rect = SLOT
	border.set_texture_margin_all(64)
	border.set_content_margin_all(padding)
	border.content_margin_top = vertical
	border.content_margin_bottom = vertical
	panel.add_theme_stylebox_override("panel", border)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	panel.draw.connect(_corners.bind(panel))

static func _corners(panel: Control) -> void:
	for right in [false,true]:
		for bottom in [false,true]:
			var pos := Vector2(panel.size.x if right else 0.0, panel.size.y if bottom else 0.0)
			panel.draw_set_transform(pos, 0, Vector2(-1 if right else 1, -1 if bottom else 1))
			panel.draw_texture_rect_region(METAL, Rect2(-12, -12, 92, 104), CORNER)
	panel.draw_set_transform(Vector2.ZERO)

static func heading(lbl: Label) -> void:
	lbl.add_theme_font_override("font", FONT)
	lbl.add_theme_color_override("font_color", GOLD)
	lbl.add_theme_color_override("font_shadow_color", Color.BLACK)
	lbl.add_theme_constant_override("shadow_offset_y", 2)

static func hud_text(lbl: Label, size := 16, color := Color("ffedc8"), outline := 4) -> void:
	lbl.add_theme_font_override("font", FONT)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_constant_override("outline_size", outline)
	lbl.add_theme_color_override("font_outline_color", Color("060911e0"))
	lbl.add_theme_color_override("font_shadow_color", Color("000000cc"))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 2)

static func hud_banner(panel: PanelContainer, pad_x := 44, pad_y := 7, tint := Color.WHITE) -> void:
	var box := StyleBoxTexture.new()
	box.texture = METAL
	box.region_rect = REST
	box.modulate_color = tint
	box.content_margin_left = pad_x
	box.content_margin_right = pad_x
	box.content_margin_top = pad_y
	box.content_margin_bottom = pad_y
	panel.add_theme_stylebox_override("panel", box)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

static func bar_track() -> StyleBoxFlat:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("0b0f17ea")
	bg.border_color = Color("a98548cc")
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(3)
	return bg

static func bar_gradient_fill(left_col: Color, mid_col: Color, right_col: Color) -> StyleBoxTexture:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.58, 1.0])
	grad.colors = PackedColorArray([left_col, mid_col, right_col])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 256
	tex.height = 16
	tex.fill_from = Vector2(0.0, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var style := StyleBoxTexture.new()
	style.texture = tex
	style.set_content_margin_all(0)
	return style
