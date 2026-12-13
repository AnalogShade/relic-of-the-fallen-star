@tool
extends RefCounted
## Broad phase for short-range path queries. The final distance is still measured
## against the original segments, including both ends of each junction.
const CELL := 12.0
const REACH := 4.0
var _cells := {}

func add(a: Vector2, b: Vector2) -> void:
	var first := Vector2i(((a.min(b) - Vector2.ONE * REACH) / CELL).floor())
	var last := Vector2i(((a.max(b) + Vector2.ONE * REACH) / CELL).floor())
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			var key := Vector2i(x, z)
			if not _cells.has(key):
				_cells[key] = PackedVector2Array()
			_cells[key].append(a)
			_cells[key].append(b)

func local_distance(p: Vector2) -> float:
	var key := Vector2i((p / CELL).floor())
	if not _cells.has(key):
		return REACH
	var ends: PackedVector2Array = _cells[key]
	var best := REACH
	for i in range(0, ends.size(), 2):
		var nearest := Geometry2D.get_closest_point_to_segment(p, ends[i], ends[i + 1])
		best = minf(best, p.distance_to(nearest))
	return best
