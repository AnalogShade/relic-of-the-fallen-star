extends RefCounted
## One footprint for the baked water, contacts, hazards and movement.
const CENTER = Vector2(-251, -150)
const LEVEL = 10.10
const RADII = Vector2(13.9, 16.3)
const ISLANDS = [
	Vector3(-249, 3.55, -151), Vector3(-259, 2.82, -149), Vector3(-246, 2.95, -159), Vector3(-246, 3.25, -142)
]
# x, surface height, z, radius. Only damp depressions off the wagon route.
const POOLS = [
	Vector4(-193, 10.66, -113, 1.65),
	Vector4(-217, 10.19, -127, 1.6),
	Vector4(-222, 9.9, -139, 2.1),
	Vector4(-207, 10.51, -147, 1.8),
	Vector4(-234, 9.54, -140, 1.9),
	Vector4(-238, 9.68, -132, 1.8),
	Vector4(-231, 9.95, -167, 1.5)
]
const SLOPES = [
	Vector2(0.016, -0.031),
	Vector2(0.027, 0.013),
	Vector2(0.052, 0.005),
	Vector2(0.051, -0.002),
	Vector2(0.02, 0.018),
	Vector2(0.01, 0.03),
	Vector2(0.037, -0.046)
]


static func edge(a: float) -> float:
	return 1.0 + 0.055 * sin(5 * a) + 0.037 * cos(8 * a) + 0.018 * sin(13 * a)


static func inside(p: Vector2) -> bool:
	var q = (p - CENTER) / RADII
	return q.length_squared() < 1.25 and q.length() < edge(q.angle())


static func height(p: Vector2) -> float:
	if p.x > -185 or p.x < -269 or p.y > -109 or p.y < -170:
		return -INF
	if inside(p):
		return LEVEL
	for i in POOLS.size():
		var pool = POOLS[i]
		var d = p - Vector2(pool.x, pool.z)
		var q = d / Vector2(pool.w, 0.62 * pool.w)
		if q.length_squared() < 1.25 and q.length() < edge(q.angle()):
			return pool.y + d.dot(SLOPES[i])
	return -INF
