extends RefCounted
## Grid map parsed from an ASCII layout. Traces the single enemy path from S to E.

const TILE := 2.0
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var width := 0
var height := 0
var cells := PackedStringArray()
var path_cells: Array[Vector2i] = []
var start := Vector2i(-1, -1)
var end := Vector2i(-1, -1)

func load_layout(rows: Array) -> bool:
	height = rows.size()
	width = String(rows[0]).length()
	cells = PackedStringArray()
	start = Vector2i(-1, -1)
	end = Vector2i(-1, -1)
	for y in height:
		var row: String = rows[y]
		if row.length() != width:
			push_error("Layout row %d has length %d, expected %d" % [y, row.length(), width])
			return false
		for x in width:
			var ch := row[x]
			cells.append(ch)
			if ch == "S":
				start = Vector2i(x, y)
			elif ch == "E":
				end = Vector2i(x, y)
	return _trace_path()

func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height

func char_at(c: Vector2i) -> String:
	if not in_bounds(c):
		return "#"
	return cells[c.y * width + c.x]

func is_path(c: Vector2i) -> bool:
	return char_at(c) in ["P", "S", "E"]

func is_buildable(c: Vector2i) -> bool:
	var ch := char_at(c)
	return ch == "." or ch == "H"

func is_high(c: Vector2i) -> bool:
	return char_at(c) == "H"

func ground_height(c: Vector2i) -> float:
	return 0.5 if is_high(c) else 0.0

func cell_to_world(c: Vector2i) -> Vector3:
	return Vector3((c.x - (width - 1) * 0.5) * TILE, 0.0, (c.y - (height - 1) * 0.5) * TILE)

func world_to_cell(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x / TILE + (width - 1) * 0.5), roundi(p.z / TILE + (height - 1) * 0.5))

func half_extents() -> Vector2:
	return Vector2(width * TILE * 0.5, height * TILE * 0.5)

## World-space waypoints. The first point sits just outside the spawn tile, the last just past the exit.
func waypoints() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	if path_cells.size() < 2:
		return pts
	var d0 := path_cells[0] - path_cells[1]
	var first_dir := Vector3(d0.x, 0, d0.y)
	pts.append(cell_to_world(path_cells[0]) + first_dir * TILE * 0.5)
	for c in path_cells:
		pts.append(cell_to_world(c))
	var n := path_cells.size()
	var d1 := path_cells[n - 1] - path_cells[n - 2]
	pts.append(cell_to_world(path_cells[n - 1]) + Vector3(d1.x, 0, d1.y) * TILE * 0.5)
	return pts

## Number of path tiles whose centers are within `radius` of a cell (used by the autoplay bot and hints).
func path_coverage(c: Vector2i, radius: float) -> int:
	var origin := cell_to_world(c)
	var count := 0
	for p in path_cells:
		if cell_to_world(p).distance_to(origin) <= radius:
			count += 1
	return count

func _trace_path() -> bool:
	path_cells.clear()
	if start.x < 0 or end.x < 0:
		push_error("Layout needs exactly one S and one E")
		return false
	var cur := start
	var visited := {cur: true}
	path_cells.append(cur)
	while cur != end:
		var nxt := Vector2i(-1, -1)
		for d in DIRS:
			var n: Vector2i = cur + d
			if not visited.has(n) and is_path(n):
				nxt = n
				break
		if nxt.x < 0:
			push_error("Path dead-ends at %s" % cur)
			return false
		visited[nxt] = true
		path_cells.append(nxt)
		cur = nxt
	return true
