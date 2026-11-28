extends RefCounted
## Grid map parsed from an ASCII layout. Traces the single enemy path from S to E.
## In maze mode (Labyrinth) there is no fixed road: enemies take the shortest route across open
## ground, towers are walls, and `solve()` recomputes the route (a placement may never fully block it).

const TILE := 2.0
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var width := 0
var height := 0
var cells := PackedStringArray()
var path_cells: Array[Vector2i] = []
var start := Vector2i(-1, -1)
var end := Vector2i(-1, -1)
var maze := false
## Maze mode: cells currently blocked by towers, and the route as a set for quick lookups.
var blocked := {}
var _route := {}

func load_layout(rows: Array, maze_mode: bool = false) -> bool:
	maze = maze_mode
	blocked = {}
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
	if maze:
		if start.x < 0 or end.x < 0:
			push_error("Layout needs exactly one S and one E")
			return false
		return reroute()
	return _trace_path()

func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height

func char_at(c: Vector2i) -> String:
	if not in_bounds(c):
		return "#"
	return cells[c.y * width + c.x]

func is_path(c: Vector2i) -> bool:
	if maze:
		return _route.has(c)
	return char_at(c) in ["P", "S", "E"]

## Maze mode: ground enemies can walk here (open tile, not walled off by a tower).
func is_walkable(c: Vector2i, extra_block: Vector2i = Vector2i(-99, -99)) -> bool:
	var ch := char_at(c)
	return ch in [".", "H", "S", "E", "P"] and not blocked.has(c) and c != extra_block

## Shortest route (4-way BFS) from `from` to the castle, avoiding blocked cells. The starting cell
## itself may be blocked (an enemy standing where a tower was just built still finds a way out).
## Empty when the castle can't be reached.
func solve(from: Vector2i, extra_block: Vector2i = Vector2i(-99, -99)) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var came := {from: from}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		if cur == end:
			var c := cur
			while c != from:
				out.push_front(c)
				c = came[c]
			out.push_front(from)
			return out
		# Prefer continuing straight, which makes tidier routes on open ground.
		var dirs := DIRS.duplicate()
		if came[cur] != cur:
			var keep: Vector2i = cur - came[cur]
			dirs.erase(keep)
			dirs.push_front(keep)
		for d in dirs:
			var n: Vector2i = cur + d
			if not came.has(n) and in_bounds(n) and is_walkable(n, extra_block):
				came[n] = cur
				queue.append(n)
	return out

## Would walling off `c` still leave the castle reachable from the spawn?
func can_block(c: Vector2i) -> bool:
	return c != start and c != end and not solve(start, c).is_empty()

## Recomputes the spawn→castle route after towers changed. Returns false if it's blocked.
func reroute() -> bool:
	var r := solve(start)
	if r.is_empty():
		return false
	path_cells = r
	_route.clear()
	for c in r:
		_route[c] = true
	return true

func is_buildable(c: Vector2i) -> bool:
	var ch := char_at(c)
	return ch == "." or ch == "H"

## World-space waypoints for a ground route given as cells (maze rerouting), starting at `from_pos`
## and ending just past the castle.
func route_waypoints(cells: Array[Vector2i], from_pos: Vector3) -> Array[Vector3]:
	var pts: Array[Vector3] = [from_pos]
	for i in range(1, cells.size()):
		pts.append(cell_to_world(cells[i]))
	if cells.size() >= 2:
		var d1 := cells[-1] - cells[-2]
		pts.append(cell_to_world(cells[-1]) + Vector3(d1.x, 0, d1.y) * TILE * 0.5)
	else:
		pts.append(cell_to_world(end))
	return pts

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
