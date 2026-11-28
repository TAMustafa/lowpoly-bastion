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
## Maze mode: cells walled off by towers (use set_blocked), the route as a set, and Godot's
## grid pathfinder holding the walkable terrain.
var blocked: Dictionary[Vector2i, bool] = {}
var _route: Dictionary[Vector2i, bool] = {}
var _astar: AStarGrid2D

func load_layout(rows: Array, maze_mode: bool = false) -> bool:
	maze = maze_mode
	blocked.clear()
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
		_build_astar()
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

## Maze mode: terrain grid for AStarGrid2D. Open ground and the gates are walkable; trees,
## rocks and water are solid. 4-way moves only, Manhattan heuristic (shortest tile route).
func _build_astar() -> void:
	_astar = AStarGrid2D.new()
	_astar.region = Rect2i(0, 0, width, height)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	_astar.update()
	for y in height:
		for x in width:
			var c := Vector2i(x, y)
			_astar.set_point_solid(c, not char_at(c) in [".", "H", "S", "E"])

## Maze mode: wall a cell off (tower built) or open it again (tower sold).
func set_blocked(c: Vector2i, on: bool) -> void:
	if on:
		blocked[c] = true
	else:
		blocked.erase(c)
	_astar.set_point_solid(c, on or not char_at(c) in [".", "H", "S", "E"])

func clear_blocked() -> void:
	for c in blocked.keys():
		set_blocked(c, false)

## Shortest route from `from` to the castle avoiding walls, optionally treating `extra_block`
## as walled too (placement test). The starting cell itself may be walled (an enemy standing
## where a tower was just built still finds a way out). Empty when the castle can't be reached.
func solve(from: Vector2i, extra_block: Vector2i = Vector2i(-99, -99)) -> Array[Vector2i]:
	if not in_bounds(from):
		return []
	var test_extra := in_bounds(extra_block) and not _astar.is_point_solid(extra_block)
	var from_solid := _astar.is_point_solid(from)
	if test_extra:
		_astar.set_point_solid(extra_block, true)
	_astar.set_point_solid(from, false)
	var path := _astar.get_id_path(from, end)
	_astar.set_point_solid(from, from_solid)
	if test_extra:
		_astar.set_point_solid(extra_block, false)
	return path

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
