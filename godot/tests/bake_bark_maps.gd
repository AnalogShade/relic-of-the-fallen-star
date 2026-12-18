extends SceneTree
## Convert the brushwork to tiled, OpenGL (+Y) relief and a separate dry/worn
## roughness channel. The four original paintings stay untouched.
const DIR := "res://assets/environment/bark/painted/"

func _initialize() -> void:
	for item in [["ancient",109.0,23.0],["grove",95.0,13.0],["palm",149.0,26.0],["fir",80.0,17.0]]:
		bake(DIR+item[0],item[1],item[2])
	quit()

# The painted edges are close in colour, but even a small step in height
# turns into a hard line in the normals. Join only the derived scalar fields.
func join_edges(field: Image) -> void:
	const BAND := 8
	var size := field.get_size()
	for axis: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
		var along := Vector2i(axis.y, axis.x)
		var length := size.x if axis.x else size.y
		var count := size.y if axis.x else size.x
		for i in BAND:
			var weight := 0.5 * (1.0 - smoothstep(0.0, BAND, i))
			for j in count:
				var a := axis*i + along*j
				var b := axis*(length-1-i) + along*j
				var ca := field.get_pixelv(a)
				var cb := field.get_pixelv(b)
				field.set_pixelv(a, ca.lerp(cb, weight))
				field.set_pixelv(b, cb.lerp(ca, weight))

# The filter kernel must sample the opposite edge at both scales. Clamp
# artefacts in the outer copies are discarded before taking derivatives.
func wrapped_band(height: Image, scale: int) -> PackedByteArray:
	var size := height.get_size()
	var low := size / scale
	var tiled := Image.create_empty(3*size.x,3*size.y,false,height.get_format())
	for row in 3:
		for column in 3:
			tiled.blit_rect(height,Rect2i(Vector2i.ZERO,size),Vector2i(column,row)*size)
	tiled.resize(low.x*3,low.y*3,Image.INTERPOLATE_LANCZOS)
	tiled.resize(size.x*3,size.y*3,Image.INTERPOLATE_CUBIC)
	return tiled.get_region(Rect2i(size,size)).get_data()

func bake(base: String, mid: float, spread: float) -> void:
	var source := Image.load_from_file(ProjectSettings.globalize_path(base+"_albedo.png"))
	var w := source.get_width()
	var h := source.get_height()
	var height := Image.create_empty(w,h,false,Image.FORMAT_L8)
	var rough := Image.create_empty(w,h,false,Image.FORMAT_L8)
	var normal := Image.create_empty(w,h,false,Image.FORMAT_RGB8)
	for y in h:
		for x in w:
			var c := source.get_pixel(x,y)
			var crest := smoothstep(-2.25,2.15,(c.get_luminance()*255.0-mid)/spread)
			height.set_pixel(x,y,Color(crest,0,0))
			var resin := smoothstep(0.48,0.65,c.r-c.b) if base.ends_with("fir") else 0.0
			rough.set_pixel(x,y,Color(0.96 - 0.23*crest - resin*0.28,0,0))
	join_edges(height)
	join_edges(rough)
	var a := height.get_data()
	var b := wrapped_band(height,5)
	var c := wrapped_band(height,14)
	var relief := PackedFloat32Array()
	relief.resize(w*h)
	for i in w*h:
		relief[i]=(a[i]*0.48+b[i]*2.4+c[i]*5.6)/255.0
	for y in h:
		for x in w:
			var dx := relief[y*w+(x+1)%w]-relief[y*w+(x+w-1)%w]
			var dy := relief[((y+1)%h)*w+x]-relief[((y+h-1)%h)*w+x]
			# set_pixel truncates RGB8. Round each signed component to the nearest byte.
			var n := Vector3(-dx,dy,1.0).normalized()*0.5 + Vector3.ONE*(0.5+0.5/255.0)
			normal.set_pixel(x,y,Color(n.x,n.y,n.z))
	assert(normal.save_png(base+"_normal.png")==OK)
	assert(rough.save_png(base+"_roughness.png")==OK)
	print("Baked ",base)

