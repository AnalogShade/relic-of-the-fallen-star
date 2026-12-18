extends RefCounted
## Assemble a patch in local space. One surface per patch, plus a separate moving leaf.
var st := SurfaceTool.new()

func _init() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func install(parent: Node3D, material: Material, label: String) -> MeshInstance3D:
	st.generate_normals()
	st.index()
	var patch := MeshInstance3D.new()
	patch.mesh = st.commit()
	patch.name = label
	patch.material_override = material
	patch.visibility_range_end = 48.0
	patch.visibility_range_end_margin = 4.0
	parent.add_child(patch)
	return patch

func _strip(rows: Array, kind: float, tint: Color, repeat: Vector2, start: float, end: float) -> void:
	var width: int = rows[0].size() - 1
	var height := rows.size() - 1
	st.set_color(tint)
	for j in height:
		for i in width:
			for corner in [0, 1, 3, 0, 3, 2]:
				var x: int = i + corner % 2
				var y: int = j + (corner >> 1)
				var v := float(y) / height
				st.set_uv(Vector2(float(x) / width, v) * repeat)
				st.set_uv2(Vector2(lerpf(start, end, v), kind))
				st.add_vertex(rows[y][x])

# Fluted wood, with fine, wandering seams embedded in the upper ridges.
func wood(a: Vector3, b: Vector3, c: Vector3, d: Vector3, radius: float, tip: float, lit := false) -> void:
	var rows := []
	var seams := [[], [], []]
	const N := 24
	for j in N + 1:
		var t := float(j) / N
		var p := a.bezier_interpolate(b,c,d,t)
		var tangent := a.bezier_derivative(b,c,d,t).normalized()
		var side := tangent.cross(Vector3.UP if absf(tangent.y) < 0.95 else Vector3.FORWARD).normalized()
		var up := side.cross(tangent)
		var r := lerpf(radius, tip, t) * (1.0 + 0.08 * sin(17.0*t))
		var row := []
		for i in 13:
			var angle := TAU * i / 12.0
			var axis := up*cos(angle) + side*sin(angle)
			row.append(p + axis * r * (0.96 + 0.08*sin(5.0*angle + t*5.0)))
		rows.append(row)
		if not lit: continue
		for k in 3:
			var theta := (k-1)*0.70 + 0.24*sin(7.0*t) + 0.07*sin(16.0*t + k)
			var edge := []
			for sign_x in [-1.0,1.0]:
				var angle: float = theta + sign_x*(0.04 if k != 1 else 0.10)*sin(t*PI)
				var h := fposmod(angle/TAU,1.0)*12.0
				var base: Vector3 = row[int(h)].lerp(row[int(h)+1], h-floor(h))
				edge.append(base + (base-p).normalized()*0.005)
			seams[k].append(edge)
	_strip(rows, 0.0, Color(0.98,0.92,0.75), Vector2(1, a.distance_to(d)*0.55), 0, 1)
	if lit:
		for k in 3:
			_strip(seams[k], 2.0, Color(0.44,0.57,0.28), Vector2.ONE, k*0.065, 0.87+k*0.065)

func leaf(origin: Vector3, direction: Vector3, width: float, tint: Color, phase := 0.45) -> void:
	var rows := []
	var normal := direction.cross(Vector3.UP).normalized()
	for i in 9:
		var t := i / 8.0
		var bow := sin(t*PI)
		var span := width*(0.012+pow(maxf(bow,0.0),0.76))*(1.0-0.26*t)
		var center := origin + direction*t + Vector3.UP*(direction.length()*0.24*bow)
		var twist := normal.rotated(direction.normalized(),0.6*t-0.15)
		rows.append([center-twist*span,center+Vector3.UP*span*0.29,center+twist*span])
	_strip(rows,1.0,tint,Vector2.ONE,phase,phase+0.23)

func fern(origin: Vector3, size: float, pale := false) -> void:
	var tint := Color("ecf2c8") if pale else Color("89ac53")
	for i in 8:
		var angle := i*2.39996
		var stem := Vector3(cos(angle),0,sin(angle))
		var side := stem.cross(Vector3.UP)
		var reach := size * (0.48+0.12*sin(3.7*i))
		var prev := origin
		for j in range(1,10):
			var t := j/9.0
			var tip := origin + stem*t*t*reach + Vector3.UP*size*(t*(1.6+0.2*sin(angle))-1.26*t*t)
			leaf(prev,tip-prev,0.015*size,tint,0.2)
			prev = tip
			if j < 3: continue
			for s in [-1,1]:
				var blade: Vector3 = (stem*0.58 + side*s + Vector3.UP*(0.9-t))*size*(0.21-0.14*t)
				leaf(tip,blade,size*0.049*(1.32-t),tint*(0.66+t*0.5),0.55*t)
