extends CanvasLayer
## The same plaque points to the closest remaining brood, then shows the
## strength of the shard's hold. The Guardian's last HP never need to be lost.
const Art = preload("res://scripts/astral_ui.gd")
var label := Label.new()
var arrow := Polygon2D.new()
var bar := ProgressBar.new()

func _ready() -> void:
	layer = 14
	hide()
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Art.hud_banner(frame, 70, 7)
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	frame.offset_left = -260
	frame.offset_right = 260
	frame.offset_top = 4
	frame.offset_bottom = 62
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(box)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Art.hud_text(label, 15)
	box.add_child(label)
	bar.show_percentage = false
	bar.custom_minimum_size.y = 10
	bar.add_theme_stylebox_override("background", Art.bar_track())
	bar.add_theme_stylebox_override("fill", Art.bar_gradient_fill(Color("733aab"), Color("d974ff"), Color("ffbfed")))
	box.add_child(bar)
	arrow.polygon = PackedVector2Array([Vector2(0,-11), Vector2(7,8), Vector2(0,4), Vector2(-7,8)])
	arrow.color = Color("e9a6ff")
	arrow.position = Vector2(64, 29)
	frame.add_child(arrow)

func point_to_waypoint(target: Vector3, origin: Vector3, caption: String) -> void:
	show()
	bar.hide()
	var offset := target - origin
	label.text = caption
	arrow.show()
	var camera := get_viewport().get_camera_3d()
	if camera:
		var right := camera.global_basis.x
		right.y = 0.0
		arrow.rotation = atan2(offset.dot(right), offset.dot(Vector3.UP.cross(right)))

func point_to(target: Vector3, origin: Vector3, count: int) -> void:
	var distance := roundi(target.distance_to(origin))
	var caption: String
	if count < 3 and not Inventory.equipment.has("primordial_wave"):
		caption = Localization.tf("guardian.broods", [count, distance])
	elif count < 3:
		caption = Localization.tf("guardian.hunt", [count, distance])
	else:
		caption = Localization.tf("guardian.path", [distance])
	point_to_waypoint(target, origin, caption)

func show_grip(fraction: float) -> void:
	show()
	arrow.hide()
	bar.show()
	bar.value = fraction * 100.0
	label.text = Localization.t("guardian.grip")
