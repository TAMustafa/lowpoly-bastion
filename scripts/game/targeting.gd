extends RefCounted
## Target selection for towers. Works with any object exposing global_position, progress, hp, dead.

const MODES := ["first", "last", "strong", "weak", "close"]

static func next_mode(mode: String) -> String:
	var i := MODES.find(mode)
	return MODES[(i + 1) % MODES.size()]

static func pick(candidates: Array, origin: Vector3, radius: float, mode: String) -> Variant:
	var best: Variant = null
	var best_score := -INF
	var r2 := radius * radius
	for e in candidates:
		if not is_instance_valid(e) or e.dead:
			continue
		var p: Vector3 = e.global_position
		var d2 := Vector2(p.x - origin.x, p.z - origin.z).length_squared()
		if d2 > r2:
			continue
		var score: float
		match mode:
			"last":
				score = -e.progress
			"strong":
				score = e.hp
			"weak":
				score = -e.hp
			"close":
				score = -d2
			_:
				score = e.progress
		if score > best_score:
			best_score = score
			best = e
	return best
