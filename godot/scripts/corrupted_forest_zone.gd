@tool
extends RefCounted
## Unified organic perimeter for the Evil Forest (Forêt Maléfique).
## Matches the exact SDF + 2-octave noise in shaders/corrupted_ground.gdshaderinc
## so corrupted soil, tree placement, living-tree removal, rock darkening,
## and localized ankle-height mist share the exact same boundary.

static func _fract(x: float) -> float:
	return x - floor(x)

static func _hash2(p: Vector2) -> float:
	return _fract(sin(p.dot(Vector2(127.1, 311.7))) * 43758.5453)

static func _noise2(p: Vector2) -> float:
	var i := Vector2(floor(p.x), floor(p.y))
	var f := Vector2(p.x - i.x, p.y - i.y)
	f = Vector2(f.x * f.x * (3.0 - 2.0 * f.x), f.y * f.y * (3.0 - 2.0 * f.y))
	var a := _hash2(i)
	var b := _hash2(i + Vector2(1.0, 0.0))
	var c := _hash2(i + Vector2(0.0, 1.0))
	var d := _hash2(i + Vector2(1.0, 1.0))
	return lerpf(lerpf(a, b, f.x), lerpf(c, d, f.x), f.y)

static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## Signed distance to the organic Evil Forest boundary in world XZ.
## Negative = inside the forest, 0 = border, positive = outside.
static func signed_distance(p: Vector2) -> float:
	var warp := (_noise2(p * 0.032) - 0.5) * 18.0 + (_noise2(p * 0.085 + Vector2(13.7, 7.1)) - 0.5) * 7.5
	# East edge curves slightly northwest near the northern desert so the trail
	# exits smoothly from the corrupted woods into the sand dunes.
	var x_east := -138.0 - 46.0 * _smoothstep(-178.0, -242.0, p.y)
	var z_south := -92.0
	var corner_r := 24.0
	var q := Vector2(p.x - (x_east - corner_r), p.y - (z_south - corner_r))
	var outside := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length()
	var inside := minf(maxf(q.x, q.y), 0.0)
	var sd := outside + inside - corner_r
	return sd + warp

## Returns [0.0, 1.0] soil corruption strength (matches GLSL corrupt_mask).
static func corruption_mask(p: Vector2) -> float:
	var d := signed_distance(p)
	var m := 1.0 - _smoothstep(-10.0, 12.0, d)
	m *= _smoothstep(-288.0, -284.0, p.x)
	m *= _smoothstep(-298.0, -290.0, p.y)
	return m

## True if point is inside the dark forest core where dead trees/rocks belong.
static func is_in_forest(p: Vector2, margin: float = -1.5) -> bool:
	if p.x < -283.5 or p.y < -282.0:
		return false
	return signed_distance(p) <= margin

## True if point is inside the zone where ALL living green trees/vegetation must be purged.
static func should_purge_living(p: Vector2) -> bool:
	return signed_distance(p) <= 8.5

## True if point is inside the zone where light plains rocks should be converted to dark volcanic basalt.
static func should_darken_rock(p: Vector2) -> bool:
	return signed_distance(p) <= 1.5
