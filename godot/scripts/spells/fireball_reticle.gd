extends Control

const Art = preload("res://scripts/astral_ui.gd")
const INK := Color("081121df")
const CORAL := Color("ff805b")
var compact := false
var perspective_size := 1.0
var launch_screen := Vector2.ZERO
var impact_screen := Vector2.ZERO
var blocked := false
var distance_label: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if compact:
		set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		perspective_size = 0.52
		return
	distance_label = Label.new()
	distance_label.add_theme_font_override("font", Art.FONT)
	distance_label.add_theme_color_override("font_outline_color", INK)
	distance_label.add_theme_constant_override("outline_size", 5)
	distance_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	distance_label.add_theme_font_size_override("font_size", 15)
	distance_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	distance_label.add_theme_constant_override("shadow_offset_x", 1)
	distance_label.add_theme_constant_override("shadow_offset_y", 1)
	add_child(distance_label)

func set_world_target(camera: Camera3D, release: Vector3, target: Vector3, is_blocked: bool, path_offset := 0.0) -> void:
	var depth := maxf(0.1, -camera.to_local(target).z)
	# A projected world-space ring shrinks with depth; bounds keep it legible.
	perspective_size = clampf(sqrt(14.0 / depth), 0.45, 1.6)
	launch_screen = camera.unproject_position(release.move_toward(target, path_offset)) - position
	impact_screen = camera.unproject_position(target) - position
	blocked = is_blocked
	distance_label.text = (Localization.t("hud.reticle_obstacle") if blocked else "") + "%d m" % roundi(release.distance_to(target))
	distance_label.add_theme_color_override("font_color", CORAL if blocked else Art.GOLD)
	distance_label.reset_size()
	var area := get_viewport_rect().size
	var x := clampf(position.x - distance_label.size.x * 0.5, 6.0, area.x - distance_label.size.x - 6.0)
	var y := 34.0 * _scale()
	if position.y + y + distance_label.size.y > area.y - 6: y = -y - distance_label.size.y
	distance_label.position = Vector2(x - position.x, y)
	queue_redraw()

func _scale() -> float:
	return 0.52 if compact else clampf(perspective_size, 0.74, 1.15)

func _gem(center: Vector2, axis: Vector2, length: float, width: float, tint: Color) -> void:
	var side := axis.orthogonal() * width
	var tip := axis * length
	var points := PackedVector2Array([center-tip, center+side, center+tip, center-side, center-tip])
	draw_polyline(points, INK, 3.5, true)
	draw_colored_polygon(points.slice(0, 4), tint)
	draw_polyline(points, Art.GOLD, 1.0, true)

func _draw() -> void:
	var r := _scale()
	var accent := CORAL if blocked else Art.MINT
	var path := impact_screen - launch_screen
	if path.length() > 48.0:
		var count := mini(28, int(path.length() / 12.0))
		for i in range(1, count):
			var point := launch_screen + path * (float(i) / count)
			if point.length() < 32.0 * r or point.distance_to(impact_screen) < 14: continue
			draw_circle(point, 1.8, INK, true, -1, true)
			draw_circle(point, 1.15, Color(accent, 0.78), true, -1, true)
	if impact_screen.length() > 12.0:
		_gem(impact_screen, Vector2.UP, 6, 4, accent)
	# Four gilt crescents echo the compass and the socketed gems of the HUD.
	for i in 4:
		var angle := i * PI / 2.0
		var axis := Vector2.RIGHT.rotated(angle)
		var start := angle + 0.22
		var end := angle + PI / 2.0 - 0.22
		draw_arc(Vector2.ZERO, 16*r, start, end, 18, INK, 4.0, true)
		draw_arc(Vector2.ZERO, 16*r, start, end, 18, Art.GOLD, 1.6, true)
		if not compact:
			draw_arc(Vector2.ZERO, 20*r, start+0.22, end-0.22, 12, INK, 2.8, true)
			draw_arc(Vector2.ZERO, 20*r, start+0.22, end-0.22, 12, Art.GOLD, 1.0, true)
		_gem(axis * 20*r, axis, 9*r, 3.3*r, accent)
	draw_circle(Vector2.ZERO, 4.0*r, INK, true, -1, true)
	draw_circle(Vector2.ZERO, 2.3*r, accent, true, -1, true)
